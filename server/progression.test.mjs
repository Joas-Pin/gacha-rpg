import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { makeServer } from './server.mjs';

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
  if(battle.data.result.outcome==='Vitória'){
   assert.equal(battle.data.profile.cleared,1);
   const equipped=await act({op:'equip',id:0,relic:0});
   assert.equal(equipped.status,200);
   assert.equal(equipped.data.profile.equipped['0'],0);
   const moved=await act({op:'equip',id:1,relic:0});
   assert.equal(moved.status,200);
   assert.equal(moved.data.profile.equipped['0'],undefined);
   assert.equal(moved.data.profile.equipped['1'],0);
  }
  const current=await call('/v1/profile');
  assert.equal(current.data.revision,rev);
  assert.ok(current.data.profile.daily_claimed.includes(1));
 }finally{await new Promise(resolve=>server.close(resolve));await rm(dataDir,{recursive:true,force:true});}
});
