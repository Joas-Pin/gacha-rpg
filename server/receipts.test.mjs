import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { openStore,transaction,digest } from './store.mjs';
import { saveReceipt,findReceipt,FULL_RECEIPTS } from './receipts.mjs';
import { makeServer } from './server.mjs';
import { DatabaseSync } from 'node:sqlite';

test('receipt retention past old lifetime limit preserves every key',async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-receipt-'));
 let db;
 try{
  db=openStore(join(dir,'test.sqlite'));
  db.prepare("INSERT INTO players(id,profile) VALUES('fixture','test')").run();
  transaction(db,()=>{
   for(let i=0;i<2100;i++)saveReceipt(db,'fixture','key-'+i,digest(String(i)),{revision:i+1});
  });
  assert.equal(db.prepare('SELECT count(*) AS n FROM receipts').get().n,FULL_RECEIPTS);
  assert.equal(db.prepare('SELECT count(*) AS n FROM receipt_tombstones').get().n,2100-FULL_RECEIPTS);
  for(let i=0;i<2100;i++)assert.equal(findReceipt(db,'fixture','key-'+i).fingerprint,digest(String(i)));
  assert.equal(findReceipt(db,'fixture','key-0').compacted,true);
  assert.equal(JSON.parse(findReceipt(db,'fixture','key-2099').response).revision,2100);
 }finally{db?.close();await rm(dir,{recursive:true,force:true});}
});
test('schema 5 migration and compacted receipt HTTP semantics',{timeout:120000},async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-receipt-http-'));
 let server,base;
 async function start(){server=await makeServer({dataDir:dir});await new Promise(r=>server.listen(0,'127.0.0.1',r));base='http://127.0.0.1:'+server.address().port;}
 async function stop(){await new Promise(r=>server.close(r));server=null;}
 let token;
 async function call(path,body,key){const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});return {status:r.status,data:await r.json()};}
 try{
  await start();
  const created=await call('/v1/session',{});token=created.data.token;
  const key='old-receipt-key-0001',body={op:'summon',revision:0};
  const first=await call('/v1/action',body,key);assert.equal(first.status,200);
  await stop();
  let db=new DatabaseSync(join(dir,'astral.sqlite'));
  try{db.exec('DROP TABLE receipt_tombstones; PRAGMA user_version=5;');}finally{db.close();}
  await start();
  assert.equal((await call('/health')).data.schema,6);
  assert.deepEqual(await call('/v1/action',body,key),first);
  // Populate synthetic receipts through retention helper; no economy mutation.
  db=openStore(join(dir,'astral.sqlite'));
  try{transaction(db,()=>{for(let i=0;i<256;i++)saveReceipt(db,created.data.player_id,'fixture-'+i,digest(String(i)),{revision:1});});}finally{db.close();}
  assert.deepEqual(await call('/v1/action',body,key),{status:410,data:{ok:false,error:'receipt_compacted',committed:true,revision:1}});
  assert.equal((await call('/v1/action',{op:'summon',revision:1},key)).data.error,'idempotency_conflict');
  assert.equal((await call('/v1/profile')).data.profile.gems,400);
  assert.equal((await call('/v1/action',{op:'summon',revision:1},'fresh-receipt-key-01')).data.profile.gems,300);
 }finally{if(server)await stop();await rm(dir,{recursive:true,force:true});}
});
