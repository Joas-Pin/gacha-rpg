import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { makeServer } from './server.mjs';

test('authoritative prototype API', {timeout:120000}, async () => {
  const dataDir = await mkdtemp(join(tmpdir(),'astral-test-'));
  const server = await makeServer({dataDir});
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve));
  const base = 'http://127.0.0.1:'+server.address().port;
  async function call(path,{token,body,method}={}) {
    const r = await fetch(base+path,{method:method || (body?'POST':'GET'),headers:{...(token?{authorization:'Bearer '+token}:{}),...(body?{'content-type':'application/json'}:{})},...(body?{body:JSON.stringify(body)}:{})});
    return {status:r.status,data:await r.json()};
  }
  try {
    assert.equal((await call('/health')).status,200);
    assert.equal((await call('/v1/profile')).status,401);
    const one = await call('/v1/session',{method:'POST'});
    assert.equal(one.status,201);
    assert.match(one.data.token,/^[a-f0-9]{64}$/);
    const token = one.data.token;
    assert.equal(one.data.profile.gems,500);
    const summon = await call('/v1/action',{token,body:{op:'summon',gems:999999}});
    assert.equal(summon.status,200);
    assert.equal(summon.data.profile.gems,400);
    const forged = await call('/v1/action',{token,body:{op:'reward',stage:1,won:true}});
    assert.equal(forged.status,400);
    const locked = await call('/v1/action',{token,body:{op:'battle',stage:12}});
    assert.equal(locked.status,400);
    const duplicate = await call('/v1/action',{token,body:{op:'formation',ids:[0,0,1,2]}});
    assert.equal(duplicate.status,400);
    const upgraded = await call('/v1/action',{token,body:{op:'upgrade',id:0,kind:'level'}});
    assert.equal(upgraded.status,200);
    assert.equal(upgraded.data.profile.heroes['0'].level,3);
    const battle = await call('/v1/action',{token,body:{op:'battle',stage:1,outcome:'Vitória',seed:1}});
    assert.equal(battle.status,200);
    assert.ok(battle.data.result.history.length>0);
    assert.ok(['Vitória','Derrota','Empate'].includes(battle.data.result.outcome));
    const current = await call('/v1/profile',{token});
    assert.deepEqual(current.data.profile,battle.data.profile);
    const other = await call('/v1/session',{method:'POST'});
    assert.notEqual(other.data.token,token);
    assert.equal(other.data.profile.gems,500);
    assert.equal((await call('/v1/profile',{token:'a'.repeat(64)})).status,401);
  } finally {
    await new Promise(resolve=>server.close(resolve));
    await rm(dataDir,{recursive:true,force:true});
  }
});
