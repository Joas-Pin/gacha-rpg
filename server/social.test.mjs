import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { makeServer } from './server.mjs';
import { seasonOf,socialView } from './social.mjs';

test('season boundaries use UTC',()=>{
 assert.equal(seasonOf(Date.UTC(2026,11,31,23,59,59)),'2026-12');
 assert.equal(seasonOf(Date.UTC(2027,0,1)),'2027-01');
});

test('schema 3 migration, private social graph, guild permissions and ranked arena',{timeout:120000},async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-social-'));
 const path=join(dir,'astral.sqlite');
 let server,base,seq=0;
 const clients={};
 async function start(){
  server=await makeServer({dataDir:dir});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  base='http://127.0.0.1:'+server.address().port;
 }
 async function stop(){await new Promise(resolve=>server.close(resolve));server=null;}
 async function call(who,path,body,key){
  const c=clients[who];
  const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(c?{authorization:'Bearer '+c.token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
  return {status:r.status,data:await r.json()};
 }
 async function act(who,body,key='social-action-'+String(++seq).padStart(4,'0')){
  const r=await call(who,'/v1/action',{...body,revision:clients[who].revision},key);
  if(r.status===200)clients[who].revision=r.data.revision;
  return r;
 }
 async function view(who){const r=await call(who,'/v1/social');assert.equal(r.status,200);return r.data.social;}
 async function ok(who,body,key){
  const r=await act(who,body,key);
  assert.equal(r.status,200,JSON.stringify(r.data).slice(0,700));return r.data;
 }
 try{
  await start();
  assert.equal((await call(null,'/v1/social')).status,401);
  const guest=await call(null,'/v1/session',{});
  clients.g=guest.data;
  assert.equal((await act('g',{op:'social_join',nickname:'Guest Star'})).data.error,'account_required');
  for(const [who,name] of [['a','secret_login_a'],['b','secret_login_b'],['c','secret_login_c']]){
   const r=await call(null,'/v1/account/register',{username:name,password:'test-only-pass-123'});
   assert.equal(r.status,201,JSON.stringify(r.data));clients[who]=r.data;
  }
  const old=await ok('a',{op:'upgrade',id:0,kind:'level'},'legacy-schema3-001');
  await stop();
  let db=new DatabaseSync(path);
  try{db.exec('DROP TABLE receipt_tombstones; DROP TABLE social_reports; DROP TABLE social_blocks; DROP TABLE rate_windows; DROP TABLE arena_matches; DROP TABLE arena_ratings; DROP TABLE guild_daily; DROP TABLE guild_requests; DROP TABLE guild_members; DROP TABLE guilds; DROP TABLE friends; DROP TABLE social_profiles; PRAGMA user_version=3;');}finally{db.close();}
  await start();
  assert.equal((await call(null,'/health')).data.schema,6);
  assert.deepEqual(await call('a','/v1/action',{op:'upgrade',id:0,kind:'level',revision:0},'legacy-schema3-001'),{status:200,data:old});
  assert.equal((await view('a')).enabled,false);
  const before=(await call('a','/v1/profile')).data.profile;
  assert.equal((await act('a',{op:'social_join',nickname:'a'})).data.error,'invalid_nickname');
  for(const [who,nickname] of [['a','Solar Dawn'],['b','Lunar Dawn'],['c','Eclipse Star']])await ok(who,{op:'social_join',nickname});
  const a=clients.a.player_id,b=clients.b.player_id,c=clients.c.player_id;
  const state=await view('a');
  assert.equal(state.me.nickname,'Solar Dawn');
  assert.ok(state.players.some(p=>p.id===b));
  const search=(await call('a','/v1/social?q=Lunar')).data.social;
  assert.deepEqual(search.players.map(p=>p.id),[b]);
  const wire=JSON.stringify(state);
  for(const secret of ['secret_login','password','token','recovery_code','gold','gems'])assert.ok(!wire.includes(secret),'Leaked '+secret);
  assert.equal((await act('a',{op:'friend_request',target:a})).data.error,'invalid_target');
  await ok('a',{op:'friend_request',target:b});
  assert.equal((await act('a',{op:'friend_accept',target:b})).data.error,'invalid_friend_request');
  await ok('b',{op:'friend_accept',target:a});
  assert.equal((await view('a')).friends[0].accepted,1);
  await ok('a',{op:'guild_create',name:'Astral Alliance'});
  const guild=(await view('a')).guild.id;
  await ok('b',{op:'guild_apply',guild});
  assert.equal((await act('c',{op:'guild_accept',target:b})).status,403);
  await ok('a',{op:'guild_accept',target:b});
  assert.equal((await act('b',{op:'guild_role',target:a,role:'officer'})).status,403);
  await ok('a',{op:'guild_role',target:b,role:'officer'});
  await ok('c',{op:'guild_apply',guild});
  await ok('b',{op:'guild_accept',target:c});
  assert.equal((await act('b',{op:'guild_kick',target:a})).data.error,'invalid_guild_member');
  const gold=(await call('b','/v1/profile')).data.profile.gold;
  const rev=clients.b.revision;
  const donated=await ok('b',{op:'guild_contribute',gold:0},'guild-donate-test1');
  assert.equal(donated.profile.gold,gold-100);
  assert.deepEqual(await call('b','/v1/action',{op:'guild_contribute',revision:rev},'guild-donate-test1'),{status:200,data:donated});
  assert.equal((await act('b',{op:'guild_contribute'})).data.error,'contribution_used');
  assert.equal((await view('a')).guild.points,100);
  assert.equal((await act('a',{op:'guild_leave'})).data.error,'transfer_leadership_first');
  await ok('a',{op:'guild_transfer',target:b});
  await ok('a',{op:'guild_leave'});
  assert.equal((await act('a',{op:'defense_set',ids:[0,0,1,2]})).data.error,'invalid_formation');
  assert.equal((await act('b',{op:'defense_set',ids:[0,1,2,13]})).data.error,'invalid_formation');
  for(const who of ['a','b'])await ok(who,{op:'defense_set',ids:[1,0,2,3],stats:{atk:999999}});
  const season=(await view('a')).season;
  assert.equal((await act('a',{op:'arena_match',season:'2000-01'})).data.error,'season_conflict');
  const prior=clients.a.revision,key='arena-match-key-01';
  const fight=await ok('a',{op:'arena_match',season,target:c,won:true,seed:123},key);
  assert.equal(fight.result.mode,'arena');
  assert.equal(fight.result.opponent,'Lunar Dawn');
  assert.equal(fight.result.waves.length,1);
  const wave=fight.result.waves[0];
  assert.equal(wave.mode,'arena');
  assert.deepEqual(wave.units.map(u=>u.id),['kael','astra','lyra','rune','kael','astra','lyra','rune']);
  assert.equal(wave.frames.at(-1).outcome,fight.result.outcome);
  assert.equal(fight.profile.gold,before.gold);
  assert.equal(fight.profile.gems,before.gems);
  assert.deepEqual(await call('a','/v1/action',{op:'arena_match',season,revision:prior},key),{status:200,data:fight});
  const av=await view('a'),bv=await view('b');
  assert.equal(av.arena.rating+bv.arena.rating,2000);
  assert.equal(av.arena.used,1);
  assert.equal(bv.arena.used,0);
  assert.equal(av.arena.matches.length,1);
  assert.equal(bv.arena.matches.length,1);
  assert.equal((await act('a',{op:'arena_match',season})).data.error,'no_opponent');
  assert.equal((await act('b',{op:'arena_match',season})).data.error,'no_opponent');
  db=new DatabaseSync(path);
  try{
   const nextMonth=new Date(season+'-01T00:00:00Z');nextMonth.setUTCMonth(nextMonth.getUTCMonth()+1);
   const fresh=socialView(db,a,nextMonth.getTime());
   assert.equal(fresh.arena.rating,1000);
   assert.equal(fresh.arena.used,0);
   assert.equal(fresh.rankings.length,0);
  }finally{db.close();}
  await ok('a',{op:'social_hide'});
  assert.equal((await view('a')).enabled,false);
  const hidden=await view('b');
  assert.ok(!hidden.players.some(p=>p.id===a));
  assert.ok(!hidden.rankings.some(p=>p.id===a));
  assert.equal(hidden.friends.length,0);
  await stop();await start();
  assert.equal((await view('b')).guild.points,100);
  assert.equal((await view('a')).enabled,false);
  assert.equal((await view('b')).arena.rating,bv.arena.rating);
 }finally{if(server)await stop();await rm(dir,{recursive:true,force:true});}
});
