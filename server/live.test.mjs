import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm,writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { makeServer } from './server.mjs';
import { STANDARD,active,utcDay,validateCatalog,publish,loadCatalog } from './live.mjs';

const iso=ms=>new Date(ms).toISOString().replace('.000Z','Z');
const stamp=Math.floor(Date.now()/1000)*1000;
const window={starts_at:iso(stamp-86400000),ends_at:iso(stamp+86400000)};
const future={starts_at:iso(stamp+86400000),ends_at:iso(stamp+2*86400000)};
const expired={starts_at:iso(stamp-2*86400000),ends_at:iso(stamp-86400000)};
const sample={version:1,banners:[STANDARD,{...STANDARD,id:'featured_test',label:'Destaque',featured:13,...window},{...STANDARD,id:'future_test',featured:10,...future}],events:[{id:'pull_event',label:'Invocações',...window,metric:'pulls',target:1,reward:{gold:40,gems:10}},{id:'trial_event',label:'Provação',...window,metric:'challenge_wins',stage:1,target:1,reward:{gold:50,gems:20}},{id:'closed_event',label:'Encerrado',...expired,metric:'pulls',target:1,reward:{gold:10,gems:0}}],login_reward:{gold:30,gems:20}};

test('catalog validates bounds and UTC inclusive/exclusive window',()=>{
 const clean=validateCatalog(sample);
 assert.equal(clean.banners[1].featured_share,0.5);
 assert.equal(active(clean.banners[1],Date.parse(window.starts_at)-1),false);
 assert.equal(active(clean.banners[1],Date.parse(window.starts_at)),true);
 assert.equal(active(clean.banners[1],Date.parse(window.ends_at)),false);
 assert.equal(utcDay(Date.UTC(2026,11,1)),utcDay(Date.UTC(2026,10,30,23,59,59))+1);
 for(const mutate of [
  x=>x.banners[1].featured=0,
  x=>x.banners[1].cost=0,
  x=>x.events[0].reward.gems=301,
  x=>x.events[0].starts_at='2026-02-30T00:00:00Z',
  x=>x.events.push(x.events[0]),
  x=>x.events[0].id='constructor',
  x=>x.events[0].id='standard'
 ]){
  const bad=structuredClone(sample);mutate(bad);assert.throws(()=>validateCatalog(bad));
 }
});

test('schema 2 migration, dynamic publish, independent pity and atomic live claims',{timeout:120000},async()=>{
 const dir=await mkdtemp(join(tmpdir(),'astral-live-'));
 const catalogPath=join(dir,'catalog.json'),dbPath=join(dir,'astral.sqlite');
 await writeFile(catalogPath,JSON.stringify(sample));
 let server,base,token,rev=0,seq=0,version=1;
 async function start(){
  server=await makeServer({dataDir:dir,catalogPath});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  base='http://127.0.0.1:'+server.address().port;
 }
 async function stop(){await new Promise(resolve=>server.close(resolve));server=null;}
 async function call(path,body,key){
  const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
  return {status:r.status,data:await r.json()};
 }
 async function act(body,key='live-action-key-'+(++seq)){
  const result=await call('/v1/action',{...body,revision:rev},key);
  if(result.status===200)rev=result.data.revision;
  return result;
 }
 const liveAct=(body,key)=>act({...body,catalog_version:version},key);
 try{
  await start();
  assert.equal((await call('/v1/live')).status,401);
  const guest=await call('/v1/session',{});
  assert.equal(guest.status,201);
  token=guest.data.token;
  const old=await act({op:'summon'},'legacy-live-key-01');
  assert.equal(old.status,200);
  await stop();
  // Reconstruct populated schema 2; retain player, token and action receipt.
  let db=new DatabaseSync(dbPath);
  try{db.exec('DROP TABLE receipt_tombstones; DROP TABLE social_reports; DROP TABLE social_blocks; DROP TABLE rate_windows; DROP TABLE arena_matches; DROP TABLE arena_ratings; DROP TABLE guild_daily; DROP TABLE guild_requests; DROP TABLE guild_members; DROP TABLE guilds; DROP TABLE friends; DROP TABLE social_profiles; DROP TABLE live_players; DROP TABLE live_definitions; DROP TABLE live_catalog; PRAGMA user_version=2;');}finally{db.close();}
  await start();
  assert.equal((await call('/health')).data.schema,6);
  assert.deepEqual((await call('/v1/profile')).data.profile,old.data.profile);
  assert.deepEqual(await call('/v1/action',{op:'summon',revision:0},'legacy-live-key-01'),old);
  const initial=await call('/v1/live');
  assert.equal(initial.data.revision,1);
  assert.deepEqual(initial.data.live,{pity:{},events:{},login_day:-1});
  assert.deepEqual(initial.data.catalog.banners.map(b=>b.id),['standard','featured_test']);
  assert.deepEqual(initial.data.catalog.events.map(e=>e.id),['pull_event','trial_event']);
  const day=initial.data.catalog.day;
  assert.equal((await liveAct({op:'login_claim',day:day-1})).data.error,'invalid_login_claim');
  assert.equal((await liveAct({op:'event_claim',event:'pull_event'})).data.error,'invalid_event_claim');
  assert.equal((await liveAct({op:'event_claim',event:'closed_event'})).data.error,'inactive_event');
  assert.equal((await liveAct({op:'banner_pull',banner:'future_test',count:1})).data.error,'invalid_banner');
  assert.equal((await liveAct({op:'banner_pull',banner:'featured_test',count:2})).data.error,'invalid_banner');
  // Deterministic test-only pity and balance, never exposed via an API.
  db=new DatabaseSync(dbPath);
  try{
   const row=db.prepare('SELECT profile FROM players WHERE id=?').get(guest.data.player_id);
   const profile=row.profile.replace(/^gems[ \t]*=[ \t]*400[ \t]*$/m,'gems=1500');
   assert.notEqual(profile,row.profile);
   db.prepare('UPDATE players SET profile=? WHERE id=?').run(profile,guest.data.player_id);
   db.prepare('INSERT INTO live_players VALUES(?,?)').run(guest.data.player_id,JSON.stringify({pity:{featured_test:29},events:{},login_day:-1}));
  }finally{db.close();}
  const standardPity=old.data.profile.pity;
  const prior=rev;
  const pulled=await liveAct({op:'banner_pull',banner:'featured_test',count:10,gems:99999,featured:10},'featured-live-key-01');
  assert.equal(pulled.status,200,JSON.stringify(pulled.data));
  assert.equal(pulled.data.result.drops.length,10);
  assert.equal(pulled.data.result.drops[0].rarity,'SSR');
  assert.equal(pulled.data.profile.gems,500);
  assert.equal(pulled.data.profile.pity,standardPity);
  assert.equal(pulled.data.live.events.pull_event.count,1);
  assert.equal(pulled.data.revision,prior+1);
  assert.deepEqual(await call('/v1/action',{op:'banner_pull',banner:'featured_test',count:10,catalog_version:1,revision:prior},'featured-live-key-01'),pulled);
  const reward=await liveAct({op:'event_claim',event:'pull_event',gold:9999},'event-live-key-01');
  assert.equal(reward.status,200);
  assert.equal(reward.data.profile.gold,pulled.data.profile.gold+40);
  assert.equal(reward.data.profile.gems,510);
  assert.equal(reward.data.live.events.pull_event.claimed,true);
  assert.equal((await liveAct({op:'event_claim',event:'pull_event'})).data.error,'invalid_event_claim');
  const presence=await liveAct({op:'login_claim',day},'login-live-key-01');
  assert.equal(presence.status,200);
  assert.equal(presence.data.profile.gems,530);
  assert.equal(presence.data.live.login_day,day);
  assert.equal((await liveAct({op:'login_claim',day})).data.error,'invalid_login_claim');
  const trial=await liveAct({op:'event_battle',event:'trial_event',stage:12,won:true});
  assert.equal(trial.status,200,JSON.stringify(trial.data).slice(0,500));
  assert.equal(trial.data.result.stage,1);
  assert.equal(trial.data.profile.gold,presence.data.profile.gold);
  assert.equal(trial.data.profile.gems,presence.data.profile.gems);
  assert.equal(trial.data.profile.cleared,presence.data.profile.cleared);
  if(trial.data.result.outcome==='Vitória'){
   assert.equal(trial.data.live.events.trial_event.count,1);
   assert.equal((await liveAct({op:'event_claim',event:'trial_event'})).status,200);
  }else assert.equal((await liveAct({op:'event_claim',event:'trial_event'})).data.error,'invalid_event_claim');
  // Publish through the same DB from another connection, without restart.
  db=new DatabaseSync(dbPath);
  try{
   const bad=structuredClone(sample);bad.version=2;bad.events[0].reward.gold=99;
   assert.throws(()=>publish(db,bad),/definition_id_immutable/);
   assert.equal(loadCatalog(db).version,1);
   const next=structuredClone(sample);next.version=2;next.banners=[STANDARD];next.events=[];next.login_reward={gold:40,gems:25};
   publish(db,next);
   assert.throws(()=>publish(db,next),/catalog_version_must_increase/);
  }finally{db.close();}
  assert.equal((await call('/v1/catalog')).data.version,2);
  assert.equal((await liveAct({op:'login_claim',day})).data.error,'catalog_conflict');
  version=2;
  assert.equal((await liveAct({op:'login_claim',day})).data.error,'invalid_login_claim');
  assert.equal((await liveAct({op:'banner_pull',banner:'featured_test',count:1})).data.error,'invalid_banner');
  assert.deepEqual(await call('/v1/action',{op:'banner_pull',banner:'featured_test',count:10,catalog_version:1,revision:prior},'featured-live-key-01'),pulled);
  const persisted=await call('/v1/live');
  await stop();await start();
  const restored=await call('/v1/live');
  assert.equal(restored.data.catalog.version,2);
  assert.deepEqual(restored.data.live,persisted.data.live);
  assert.equal(restored.data.revision,persisted.data.revision);
  const other=await call('/v1/session',{});token=other.data.token;
  assert.deepEqual((await call('/v1/live')).data.live,{pity:{},events:{},login_day:-1});
 }finally{if(server)await stop();await rm(dir,{recursive:true,force:true});}
});
