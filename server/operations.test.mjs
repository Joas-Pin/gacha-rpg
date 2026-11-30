import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm,copyFile,mkdir } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { DatabaseSync } from 'node:sqlite';
import { openStore } from './store.mjs';
import { BoundedQueue,consumeLimit,createMetrics } from './operations.mjs';
import { makeServer } from './server.mjs';

const exec=promisify(execFile);
test('bounded workers reject queued timeout without running late',async()=>{
 const queue=new BoundedQueue({workers:1,capacity:2,waitMs:30});
 let release,ran=false;
 const active=queue.run(()=>new Promise(r=>release=r));
 const waiting=queue.run(()=>{ran=true;});
 await assert.rejects(queue.run(()=>{}),/busy/);
 await assert.rejects(waiting,/queue_timeout/);
 assert.equal(ran,false);
 release('done');
 assert.equal(await active,'done');
 await queue.idle();queue.close();
 await assert.rejects(queue.run(()=>{}),/busy/);
});
test('persistent rate windows survive restart and expire',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-limits-'));
 let db;
 try{
  const path=join(dir,'test.sqlite');
  db=openStore(path);
  const now=1700000000000;
  assert.equal(consumeLimit(db,'test','private-subject',2,now),true);
  assert.equal(consumeLimit(db,'test','private-subject',2,now),true);
  assert.equal(consumeLimit(db,'test','private-subject',2,now),false);
  assert.equal(consumeLimit(db,'test','other-subject',2,now),true);
  db.close();db=openStore(path);
  assert.equal(consumeLimit(db,'test','private-subject',2,now),false);
  assert.equal(consumeLimit(db,'test','private-subject',2,now+60000),true);
  assert.equal(consumeLimit(db,'test','private-subject',2,now-60000),true);
  assert.equal(consumeLimit(db,'test','private-subject',2,now-60000),false);
  assert.ok(!JSON.stringify(db.prepare('SELECT * FROM rate_windows').all()).includes('private-subject'));
 }finally{db?.close();await rm(dir,{recursive:true,force:true});}
});
test('metric labels never contain unbounded URL, credential or query',()=>{
 const metrics=createMetrics();
 metrics.observe({url:'/v1/social?q=SECRET',method:'GET'},200,performance.now(),'x');
 metrics.observe({url:'/untrusted/SECRET',method:'GET'},404,performance.now(),'x');
 const wire=metrics.render({writes:{size:1}});
 assert.ok(wire.includes('route="/v1/social"'));
 assert.ok(wire.includes('route="other"'));
 assert.ok(!wire.includes('SECRET'));
});
test('schema 4 migration, concurrent idempotency, moderation, backup and isolated restore',{timeout:120000},async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-ops-'));
 const source=join(dir,'source'),restore=join(dir,'restore'),backup=join(dir,'backup.sqlite');
 let server,base,seq=0;
 async function start(dataDir){
  server=await makeServer({dataDir,metricsEnabled:true,hardened:true,readWorkers:2});
  await new Promise(r=>server.listen(0,'127.0.0.1',r));base='http://127.0.0.1:'+server.address().port;
 }
 async function stop(){await new Promise(r=>server.close(r));server=null;}
 async function call(path,body,token,key,headers={}){
  const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...headers,...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
  return {status:r.status,data:await r.json(),requestId:r.headers.get('x-request-id')};
 }
 const clients={};
 async function act(who,body,key='ops-action-key-'+String(++seq).padStart(4,'0')){
  const c=clients[who],r=await call('/v1/action',{...body,revision:c.revision},c.token,key);
  if(r.status===200)c.revision=r.data.revision;
  return r;
 }
 async function ok(who,body){const r=await act(who,body);assert.equal(r.status,200,JSON.stringify(r.data).slice(0,400));return r.data;}
 async function view(who){return (await call('/v1/social',null,clients[who].token)).data.social;}
 try{
  await start(source);
  const first=await call('/v1/account/register',{username:'ops_test_a',password:'ops-test-password-123'});
  assert.equal(first.status,201);clients.a=first.data;
  const second=await call('/v1/account/register',{username:'ops_test_b',password:'ops-test-password-123'});
  assert.equal(second.status,201);clients.b=second.data;
  for(const [who,nickname] of [['a','Ops Alpha'],['b','Ops Beta']])await ok(who,{op:'social_join',nickname});
  const a=clients.a.player_id,b=clients.b.player_id;
  await ok('a',{op:'friend_request',target:b});await ok('b',{op:'friend_accept',target:a});
  await stop();
  // Simulate populated schema 4; only new v5 tables removed.
  const old=new DatabaseSync(join(source,'astral.sqlite'));
  try{old.exec('DROP TABLE receipt_tombstones; DROP TABLE social_reports; DROP TABLE social_blocks; DROP TABLE rate_windows; PRAGMA user_version=4;');}finally{old.close();}
  await start(source);
  const health=await call('/health');
  assert.equal(health.data.schema,6);assert.ok(health.requestId);
  assert.equal((await view('a')).friends[0].accepted,1);
  const revision=clients.a.revision,body={op:'upgrade',id:0,kind:'level',revision},key='concurrent-receipt-01';
  const [r1,r2]=await Promise.all([call('/v1/action',body,clients.a.token,key),call('/v1/action',body,clients.a.token,key)]);
  assert.equal(r1.status,200);assert.equal(r2.status,200);assert.deepEqual(r1.data,r2.data);
  clients.a.revision=r1.data.revision;
  assert.equal(r1.data.profile.heroes['0'].level,3);
  const rev=clients.a.revision;
  const [x,y]=await Promise.all([call('/v1/action',{op:'upgrade',id:0,kind:'level',revision:rev},clients.a.token,'concurrent-distinct-01'),call('/v1/action',{op:'upgrade',id:1,kind:'level',revision:rev},clients.a.token,'concurrent-distinct-02')]);
  assert.deepEqual([x.status,y.status].sort(),[200,409]);clients.a.revision=rev+1;
  const reads=await Promise.all(Array.from({length:4},()=>call('/v1/profile',null,clients.a.token)));
  for(const r of reads){assert.equal(r.status,200);assert.equal(r.data.revision,clients.a.revision);}
  for(const who of ['a','b'])await ok(who,{op:'defense_set',ids:[1,0,2,3]});
  await ok('a',{op:'social_block',target:b});
  const av=await view('a'),bv=await view('b');
  assert.equal(av.blocks[0].id,b);
  assert.equal(av.friends.length,0);
  assert.equal(bv.friends.length,0);
  assert.ok(!av.players.some(p=>p.id===b));
  assert.ok(!bv.rankings.some(p=>p.id===a));
  assert.equal((await act('b',{op:'friend_request',target:a})).data.error,'invalid_target');
  assert.equal((await act('b',{op:'arena_match',season:bv.season})).data.error,'no_opponent');
  assert.equal((await act('a',{op:'social_report',target:b,reason:'invalid'})).data.error,'invalid_report_reason');
  await ok('a',{op:'social_report',target:b,reason:'harassment'});
  assert.equal((await act('a',{op:'social_report',target:b,reason:'other'})).data.error,'report_exists');
  await ok('a',{op:'social_unblock',target:b});
  assert.ok((await view('a')).players.some(p=>p.id===b));
  const env={...process.env,DATA_DIR:source};
  const reports=JSON.parse((await exec(process.execPath,['server/moderation.mjs','list'],{env})).stdout);
  assert.equal(reports.length,1);
  assert.equal(reports[0].status,'pending');
  await exec(process.execPath,['server/moderation.mjs','resolve',reports[0].id,'reviewed'],{env});
  assert.deepEqual(JSON.parse((await exec(process.execPath,['server/moderation.mjs','list'],{env})).stdout),[]);
  const metricResponse=await fetch(base+'/metrics');
  assert.equal(metricResponse.status,200);
  const metrics=await metricResponse.text();
  assert.ok(metrics.includes('astral_engine_calls_total'));
  assert.ok(!metrics.includes(clients.a.token));
  assert.ok(!metrics.includes('ops_test_a'));
  // Online consistent backup including committed writes, without touching live DB.
  const info=JSON.parse((await exec(process.execPath,['server/backup.mjs','backup',backup],{env})).stdout);
  assert.equal(info.schema,6);assert.equal(info.players,2);
  await assert.rejects(exec(process.execPath,['server/backup.mjs','backup',backup],{env}));
  assert.equal(JSON.parse((await exec(process.execPath,['server/backup.mjs','verify',backup],{env})).stdout).ok,true);
  const expected=(await call('/v1/profile',null,clients.a.token)).data;
  await stop();await mkdir(restore);await copyFile(backup,join(restore,'astral.sqlite'));
  await start(restore);
  assert.deepEqual((await call('/v1/profile',null,clients.a.token)).data,expected);
  assert.deepEqual((await call('/v1/action',body,clients.a.token,key)).data,r1.data);
  assert.equal((await view('a')).blocks.length,0);
 }finally{if(server)await stop();await rm(dir,{recursive:true,force:true});}
});

test('API SLI includes admission and aborted requests but excludes probes and OPTIONS',()=>{
 const m=createMetrics();
 for(const [url,method,status] of [['/v1/profile','GET',200],['/v1/action','POST',409],['/v1/jobs/secret','GET',429],['/v1/action','POST',503],['/v1/profile','GET',499],['/health','GET',503],['/v1/profile','OPTIONS',204]])m.observe({url,method},status,performance.now()-100,'test');
 const wire=m.render({authority:{size:0}},{repository:{pool:{total:4,idle:1,waiting:0,max:4,discarded:2},circuits:{postgres:{state:0,rejected:0,opened:0},redis:{state:2,rejected:4,opened:1}}},trace:{queued:3,dropped:0,exported:4,failed:0}});
 assert.ok(wire.includes('astral_api_sli_requests_total{outcome="good"} 2'));
 assert.ok(wire.includes('astral_api_sli_requests_total{outcome="bad"} 3'));
 assert.ok(wire.includes('astral_api_request_duration_seconds_bucket{le="+Inf"} 5'));
 assert.ok(wire.includes('astral_api_aborted_total 1'));
 assert.ok(wire.includes('astral_pg_pool_connections{state="idle"} 1'));
 assert.ok(wire.includes('astral_dependency_circuit_state{dependency="redis"} 2'));
 assert.ok(!wire.includes('secret'));
});
