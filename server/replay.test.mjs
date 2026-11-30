import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { makeServer } from './server.mjs';

function checkWaves(result,mode){
 assert.equal(result.mode,mode);
 const waves=result.waves;
 assert.ok(waves.length>=1 && waves.length<=(mode==='survival'?5:1));
 for(const [n,w] of waves.entries()){
  assert.equal(w.version,1);
  assert.equal(w.mode,mode);
  assert.equal(w.units.length,8);
  assert.ok(w.frames.length>=2 && w.frames.length<=401);
  assert.equal(w.frames[0].actor,-1);
  assert.equal(w.frames.at(-1).outcome,w.outcome);
  assert.ok(['Vitória','Derrota','Empate'].includes(w.outcome));
  for(const f of w.frames) {
   assert.equal(f.state.length,8);
   f.state.forEach((state,i)=>{
    assert.equal(state.length,7);
    assert.ok(Number.isInteger(state[0])&&state[0]>=0&&state[0]<=w.units[i].max_hp);
   });
  }
  if(mode==='survival'){
   assert.equal(w.index,n+1);
   if(n>0){
    assert.equal(waves[n-1].outcome,'Vitória');
    assert.deepEqual(w.frames[0].state.slice(0,4).map(s=>s[0]),waves[n-1].frames.at(-1).state.slice(0,4).map(s=>s[0]));
   }
  }
 }
 assert.equal(result.outcome,waves.at(-1).outcome);
 assert.deepEqual(result.history,waves.at(-1).frames.slice(1).map(f=>f.message));
}

test('premium cloud pulls, endgame and replay receipts',{timeout:120000},async()=>{
 const dataDir=await mkdtemp(join(tmpdir(),'astral-replay-'));
 const server=await makeServer({dataDir});
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 const base='http://127.0.0.1:'+server.address().port;
 let token,rev=0,seq=0;
 async function call(path,body,key){
  const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
  return {status:r.status,data:await r.json()};
 }
 async function act(body,key='premium-action-'+(++seq)){
  const result=await call('/v1/action',{...body,revision:rev},key);
  if(result.status===200)rev=result.data.revision;
  return result;
 }
 try{
  const guest=await call('/v1/session',{});
  assert.equal(guest.status,201);
  token=guest.data.token;
  assert.equal((await act({op:'summon_multi',count:1,gems:10000})).data.error,'insufficient_crystals');
  for(const mode of ['tower','survival','boss'])
   assert.equal((await act({op:'challenge',mode,index:1})).data.error,'locked_challenge');
  const campaign=await act({op:'battle',stage:1});
  assert.equal(campaign.status,200,JSON.stringify(campaign.data));
  checkWaves(campaign.data.result,'campaign');
  const fixture=await call('/v1/session',{});
  assert.equal(fixture.status,201);
  // Test-only fixture. Modify a fresh server-owned profile in the temporary
  // SQLite DB, never via a client API or production data.
  const db=new DatabaseSync(join(dataDir,'astral.sqlite'));
  try{
   const id=fixture.data.player_id;
   const {profile}=db.prepare('SELECT profile FROM players WHERE id=?').get(id);
   const ready=profile.replace(/^cleared\s*=\s*0$/m,'cleared=12').replace(/^gems\s*=\s*500$/m,'gems=1500').replace(/^pity\s*=\s*0$/m,'pity=29').replace(/"level":\s*2\b/g,'"level": 20').replace(/"gear":\s*0\b/g,'"gear": 5').replace(/"rank":\s*0\b/g,'"rank": 3');
   assert.notEqual(profile,ready);
   db.prepare('UPDATE players SET profile=? WHERE id=?').run(ready,id);
  }finally{db.close();}
  token=fixture.data.token;rev=0;
  const ready=await call('/v1/profile');
  assert.equal(ready.data.profile.cleared,12);
  assert.equal(ready.data.profile.gems,1500);
  assert.equal(ready.data.profile.pity,29);
  assert.equal(ready.data.profile.heroes['0'].level,20);
  const key='premium-ten-pull-0001';
  const multi=await act({op:'summon_multi'},key);
  assert.equal(multi.status,200,JSON.stringify(multi.data));
  assert.equal(multi.data.profile.gems,500);
  assert.equal(multi.data.result.drops.length,10);
  assert.equal(multi.data.result.drops[0].rarity,'SSR');
  assert.equal(multi.data.profile.daily_counts.pulls,10);
  assert.deepEqual(await call('/v1/action',{op:'summon_multi',revision:0},key),multi);
  assert.equal((await act({op:'summon_multi'})).data.error,'insufficient_crystals');
  assert.equal((await act({op:'challenge',mode:'survival',index:2})).data.error,'locked_challenge');
  assert.equal((await act({op:'challenge',mode:'tower',index:2})).data.error,'locked_challenge');
  for(const mode of ['tower','boss','survival']){
   const prior=rev,receipt='premium-mode-'+mode;
   const result=await act({op:'challenge',mode,index:1,carry:[99999,99999,99999,99999],seed:1},receipt);
   assert.equal(result.status,200,JSON.stringify(result.data).slice(0,1000));
   checkWaves(result.data.result,mode);
   assert.equal(result.data.revision,prior+1);
   assert.deepEqual(await call('/v1/action',{op:'challenge',mode,index:1,revision:prior},receipt),result);
   const persisted=await call('/v1/profile');
   assert.deepEqual(persisted.data.profile,result.data.profile);
   assert.equal(persisted.data.revision,rev);
  }
 }finally{await new Promise(resolve=>server.close(resolve));await rm(dataDir,{recursive:true,force:true});}
});
