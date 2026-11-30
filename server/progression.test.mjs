import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { makeServer } from './server.mjs';
import { DatabaseSync } from 'node:sqlite';

test('cloud progression: authoritative missions, relics and replay',{timeout:120000},async()=>{
 const dataDir=await mkdtemp(join(tmpdir(),'astral-progression-'));
 const server=await makeServer({dataDir});
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 const base='http://127.0.0.1:'+server.address().port;
 let token,rev=0,seq=0;
 async function call(path,body,key){
  const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
  return {status:r.status,data:await r.json()};
 }
 async function act(body,key='progression-key-'+(++seq)){
  const result=await call('/v1/action',{...body,revision:rev},key);
  if(result.status===200)rev=result.data.revision;
  return result;
 }
 try{
  const guest=(await call('/v1/session',{})).data;token=guest.token;
  assert.equal((await act({op:'claim_daily',index:1,day:guest.profile.daily_day})).status,400);
  assert.equal((await act({op:'claim_achievement',index:0})).status,400);
  assert.equal((await act({op:'equip',id:0,relic:5})).status,400);
  assert.equal((await act({op:'equip',id:0,relic:'-1'})).status,400);
  assert.equal((await act({op:'equip',id:0,relic:-1})).status,200);
  const summon=await act({op:'summon'});
  assert.equal(summon.status,200);
  const day=summon.data.profile.daily_day;
  assert.equal((await act({op:'claim_daily',index:1,day:day-1})).status,400);
  const before=rev,key='daily-receipt-0001';
  const claimed=await act({op:'claim_daily',index:1,day,gold:999999},key);
  assert.equal(claimed.status,200);
  assert.equal(claimed.data.profile.gold,summon.data.profile.gold+30);
  assert.deepEqual(await call('/v1/action',{op:'claim_daily',index:1,day,revision:before},key),claimed);
  assert.equal((await act({op:'claim_daily',index:1,day})).status,400);
  const battle=await act({op:'battle',stage:1,won:true,seed:42});
  assert.equal(battle.status,200);
  assert.equal(battle.data.profile.records[0].result,battle.data.result.outcome);
  assert.equal(battle.data.profile.records[0].stage,1);
  assert.equal(battle.data.profile.cleared,battle.data.result.outcome==='Vitória'?1:0);
  // The first relic unlocks after clearing stage 2, not stage 1.
  const locked=await act({op:'equip',id:0,relic:0});
  assert.equal(locked.status,400,JSON.stringify(locked.data));
  assert.equal(locked.data.error,'invalid_relic');
  const current=await call('/v1/profile');
  assert.equal(current.data.revision,rev);
  assert.ok(current.data.profile.daily_claimed.includes(1));

  // A separate, server-created player in the temporary test DB supplies a
  // deterministic post-stage-2 fixture. Never expose fixture setup via HTTP.
  // This ensures the equip/transfer assertions run even if a battle is lost.
  const fixture=await call('/v1/session',{});
  assert.equal(fixture.status,201);
  const db=new DatabaseSync(join(dataDir,'astral.sqlite'));
  try {
   const id=fixture.data.player_id;
   const row=db.prepare('SELECT profile,revision FROM players WHERE id=?').get(id);
   assert.equal(row.revision,0);
   const unlockedProfile=row.profile.replace(/^cleared[ \t]*=[ \t]*0[ \t]*$/m,'cleared=2');
   assert.notEqual(unlockedProfile,row.profile,'Expected a fresh Godot profile');
   assert.equal(db.prepare('UPDATE players SET profile=? WHERE id=? AND revision=0').run(unlockedProfile,id).changes,1);
  }finally{db.close();}
  token=fixture.data.token;rev=0;
  const unlocked=await call('/v1/profile');
  assert.equal(unlocked.status,200,JSON.stringify(unlocked.data));
  assert.equal(unlocked.data.profile.cleared,2);
  assert.equal(unlocked.data.profile.stage,3);
  const stillLocked=await act({op:'equip',id:0,relic:1});
  assert.equal(stillLocked.status,400);
  assert.equal(stillLocked.data.error,'invalid_relic');
  const equipped=await act({op:'equip',id:0,relic:0});
  assert.equal(equipped.status,200,JSON.stringify(equipped.data));
  assert.equal(equipped.data.revision,1);
  assert.equal(equipped.data.profile.equipped['0'],0);
  const moved=await act({op:'equip',id:1,relic:0});
  assert.equal(moved.status,200,JSON.stringify(moved.data));
  assert.equal(moved.data.profile.equipped['0'],undefined);
  assert.equal(moved.data.profile.equipped['1'],0);
  const persisted=await call('/v1/profile');
  assert.deepEqual(persisted.data.profile.equipped,{'1':0});
  assert.equal(persisted.data.revision,2);
  const removed=await act({op:'equip',id:1,relic:-1});
  assert.equal(removed.status,200,JSON.stringify(removed.data));
  assert.deepEqual(removed.data.profile.equipped,{});
 }finally{await new Promise(resolve=>server.close(resolve));await rm(dataDir,{recursive:true,force:true});}
});
