import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { makeServer } from './server.mjs';
import { DatabaseSync } from 'node:sqlite';
import { digest } from './store.mjs';

test('authoritative API: persistence, revision, replay and isolation',{timeout:120000},async()=>{
  const dataDir=await mkdtemp(join(tmpdir(),'astral-test-'));
  let server,base,seq=0;
  async function start(){
    server=await makeServer({dataDir});
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
    base='http://127.0.0.1:'+server.address().port;
  }
  async function stop(){await new Promise(resolve=>server.close(resolve));server=null;}
  async function call(path,{token,body,method,key,origin}={}){
    const r=await fetch(base+path,{method:method||(body?'POST':'GET'),headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{}),...(key?{'idempotency-key':key}:{}),...(origin?{origin}:{})},...(body?{body:JSON.stringify(body)}:{})});
    return {status:r.status,data:await r.json()};
  }
  const action=(token,revision,body,key='test-action-key-'+(++seq))=>call('/v1/action',{token,body:{...body,revision},key});
  try{
    await start();
    assert.equal((await call('/health')).data.schema,4);
    assert.equal((await call('/v1/catalog')).data.banners[0].pity,30);
    assert.equal((await call('/v1/profile')).status,401);
    assert.equal((await call('/health',{origin:'https://untrusted.invalid'})).status,403);
    const one=await call('/v1/session',{method:'POST'});
    assert.equal(one.status,201);
    assert.match(one.data.token,/^[a-f0-9]{64}$/);
    const token=one.data.token;
    assert.equal(one.data.revision,0);
    assert.equal(one.data.profile.gems,500);
    assert.equal((await call('/v1/action',{token,body:{op:'summon',revision:0}})).status,400);
    const key='summon-first-key-0001';
    const [summon,replay]=await Promise.all([action(token,0,{op:'summon',gems:99999},key),action(token,0,{op:'summon'},key)]);
    assert.equal(summon.status,200);
    assert.equal(summon.data.profile.gems,400);
    assert.equal(summon.data.revision,1);
    assert.deepEqual(replay,summon);
    assert.equal((await action(token,1,{op:'summon'},key)).data.error,'idempotency_conflict');
    assert.equal((await action(token,0,{op:'summon'})).data.error,'revision_conflict');
    assert.equal((await action(token,1,{op:'reward',won:true})).status,400);
    assert.equal((await action(token,1,{op:'battle',stage:12})).status,400);
    assert.equal((await action(token,1,{op:'formation',ids:[0,0,1,2]})).status,400);
    const upgrade=await action(token,1,{op:'upgrade',id:0,kind:'level'});
    assert.equal(upgrade.status,200);
    assert.equal(upgrade.data.profile.heroes['0'].level,3);
    const battle=await action(token,2,{op:'battle',stage:1,outcome:'Vitória',seed:1});
    assert.equal(battle.status,200);
    assert.ok(battle.data.result.history.length>0);
    assert.ok(['Vitória','Derrota','Empate'].includes(battle.data.result.outcome));
    await stop();await start();
    const current=await call('/v1/profile',{token});
    assert.deepEqual(current.data.profile,battle.data.profile);
    assert.equal(current.data.revision,3);
    assert.deepEqual(await action(token,0,{op:'summon'},key),summon);
    const other=await call('/v1/session',{method:'POST'});
    assert.notEqual(other.data.player_id,one.data.player_id);
    assert.equal(other.data.profile.gems,500);
    assert.equal((await call('/v1/profile',{token:'a'.repeat(64)})).status,401);
    const db=new DatabaseSync(join(dataDir,'astral.sqlite'));
    try{
      assert.equal(db.prepare('SELECT token_hash FROM sessions WHERE player_id=?').get(one.data.player_id).token_hash,digest(token));
      db.prepare('UPDATE sessions SET expires=0 WHERE player_id=?').run(other.data.player_id);
    }finally{db.close();}
    assert.equal((await call('/v1/profile',{token:other.data.token})).status,401);
    assert.equal((await call('/v1/logout',{token,method:'POST'})).status,200);
    assert.equal((await call('/v1/profile',{token})).status,401);
  }finally{if(server)await stop();await rm(dataDir,{recursive:true,force:true});}
});
