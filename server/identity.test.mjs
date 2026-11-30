import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { makeServer } from './server.mjs';
import { digest } from './store.mjs';

test('schema v1 migration, account linking, login, rotation and recovery',{timeout:120000},async()=>{
  const dataDir=await mkdtemp(join(tmpdir(),'astral-identity-'));
  let server,base;
  const path=join(dataDir,'astral.sqlite');
  const legacyToken='a'.repeat(64);
  async function start(){
    server=await makeServer({dataDir});
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
    base='http://127.0.0.1:'+server.address().port;
  }
  async function stop(){await new Promise(resolve=>server.close(resolve));server=null;}
  async function call(path,body,token,key){
    const r=await fetch(base+path,{method:body?'POST':'GET',headers:{...(body?{'content-type':'application/json'}:{}),...(token?{authorization:'Bearer '+token}:{}),...(key?{'idempotency-key':key}:{})},...(body?{body:JSON.stringify(body)}:{})});
    return {status:r.status,data:await r.json()};
  }
  try{
    await start();
    const guest=(await call('/v1/session',{})).data;
    const spent=(await call('/v1/action',{op:'summon',revision:0},guest.token,'migration-summon-01')).data;
    assert.equal(spent.profile.gems,400);
    await stop();
    // Reconstruct an exact schema v1 from populated v2 base tables.
    const db=new DatabaseSync(path);
    db.exec('DROP TABLE receipt_tombstones; DROP TABLE social_reports; DROP TABLE social_blocks; DROP TABLE rate_windows; DROP TABLE arena_matches; DROP TABLE arena_ratings; DROP TABLE guild_daily; DROP TABLE guild_requests; DROP TABLE guild_members; DROP TABLE guilds; DROP TABLE friends; DROP TABLE social_profiles; DROP TABLE live_players; DROP TABLE live_definitions; DROP TABLE live_catalog; DROP TABLE refresh_tokens; DROP TABLE accounts; DROP INDEX session_family; ALTER TABLE sessions DROP COLUMN family; PRAGMA user_version=1;');
    db.prepare('UPDATE sessions SET token_hash=? WHERE player_id=?').run(digest(legacyToken),guest.player_id);
    db.close();
    await start();
    assert.equal((await call('/health')).data.schema,6);
    const before=(await call('/v1/profile',null,legacyToken)).data;
    assert.equal(before.revision,1);
    assert.deepEqual(before.profile,spent.profile);
    const password='test-password-27';
    const linked=await call('/v1/account/link',{username:'Tester_27',password},legacyToken);
    assert.equal(linked.status,200);
    const a=linked.data;
    assert.equal(a.player_id,guest.player_id);
    assert.equal(a.username,'tester_27');
    assert.deepEqual(a.profile,spent.profile);
    assert.match(a.recovery_code,/^[a-f0-9]{64}$/);
    assert.equal((await call('/v1/profile',null,legacyToken)).status,401);
    const inspect=new DatabaseSync(path);
    const account=inspect.prepare('SELECT * FROM accounts WHERE player_id=?').get(a.player_id);
    assert.match(account.password_hash,/^scrypt-v1\$/);
    assert.equal(account.recovery_hash,digest(a.recovery_code));
    assert.notEqual(account.password_hash,password);
    inspect.close();
    assert.equal((await call('/v1/account/login',{username:'tester_27',password:'wrong-password-27'})).status,401);
    assert.equal((await call('/v1/account/register',{username:'tester_27',password})).status,409);
    assert.equal((await call('/v1/account/link',{username:'another_27',password},a.token)).status,409);
    const logged=(await call('/v1/account/login',{username:'TESTER_27',password})).data;
    assert.equal(logged.player_id,a.player_id);
    assert.deepEqual(logged.profile,spent.profile);
    const rotated=(await call('/v1/session/refresh',{refresh_token:logged.refresh_token})).data;
    assert.notEqual(rotated.token,logged.token);
    assert.equal((await call('/v1/profile',null,logged.token)).status,401);
    assert.equal((await call('/v1/session/refresh',{refresh_token:logged.refresh_token})).status,401);
    assert.equal((await call('/v1/profile',null,rotated.token)).status,401);
    assert.equal((await call('/v1/session/refresh',{refresh_token:rotated.refresh_token})).status,401);
    assert.equal((await call('/v1/profile',null,a.token)).status,200);
    const newPassword='recovered-password-27';
    const recovered=(await call('/v1/account/recover',{username:'tester_27',password:newPassword,recovery_code:a.recovery_code})).data;
    assert.equal(recovered.player_id,a.player_id);
    assert.deepEqual(recovered.profile,spent.profile);
    assert.notEqual(recovered.recovery_code,a.recovery_code);
    assert.equal((await call('/v1/profile',null,a.token)).status,401);
    assert.equal((await call('/v1/session/refresh',{refresh_token:a.refresh_token})).status,401);
    assert.equal((await call('/v1/account/recover',{username:'tester_27',password,recovery_code:a.recovery_code})).status,401);
    assert.equal((await call('/v1/account/login',{username:'tester_27',password})).status,401);
    await stop();await start();
    const final=(await call('/v1/account/login',{username:'tester_27',password:newPassword})).data;
    assert.deepEqual(final.profile,spent.profile);
    assert.equal(final.revision,1);
    assert.equal((await call('/v1/action',{op:'summon',revision:0},final.token,'migration-summon-01')).data.profile.gems,400);
    const replaced=(await call('/v1/account/recovery-code',{password:newPassword},final.token)).data;
    assert.match(replaced.recovery_code,/^[a-f0-9]{64}$/);
    assert.notEqual(replaced.recovery_code,recovered.recovery_code);
    assert.equal((await call('/v1/logout',{},final.token)).status,200);
    assert.equal((await call('/v1/session/refresh',{refresh_token:final.refresh_token})).status,401);
    const fresh=await call('/v1/account/register',{username:'new_player',password});
    assert.equal(fresh.status,201);
    assert.notEqual(fresh.data.player_id,a.player_id);
    assert.equal(fresh.data.profile.gems,500);
  }finally{if(server)await stop();await rm(dataDir,{recursive:true,force:true});}
});
