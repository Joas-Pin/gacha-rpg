// CI-only disposable beta. No invite, bearer or recovery code in logs.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {randomUUID} from 'node:crypto';
assert.equal(process.env.GITHUB_ACTIONS,'true');
const base='http://127.0.0.1:8794';
const compose=['compose','--profile','dashboard','-p','astral-ci-authority','-f','compose.authority.yaml','-f','compose.authority.observability.yaml','-f','compose.authority.beta.yaml'];
function command(args){return execFileSync('docker',[...compose,...args],{encoding:'utf8',stdio:['ignore','pipe','pipe'],timeout:120000});}
function admin(...args){return JSON.parse(command(['run','--no-deps','--rm','-T','tools','python','server/authority/beta_admin.py',...args]));}
let next=0;
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function req(path,body,token,version='40',key){
 const at=Math.max(Date.now(),next);next=at+650;await sleep(Math.max(0,at-Date.now()));
 const res=await fetch(base+path,{method:body===undefined?'GET':'POST',headers:{...(body===undefined?{}:{'content-type':'application/json'}),...(token?{authorization:'Bearer '+token}:{}),...(version===null?{}:{'x-astral-client-version':version}),...(key?{'idempotency-key':key}:{})},...(body===undefined?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(30000)});
 return {status:res.status,data:await res.json()};
}
function expect(result,status,error){assert.equal(result.status,status,'unexpected HTTP '+result.status+' '+(result.data.error||''));if(error)assert.equal(result.data.error,error);return result.data;}
const password='beta-ci-password-unique';
expect(await req('/v1/beta/status',undefined,undefined,null),200);
expect(await req('/v1/account/register',{username:'beta_closed',password}),503,'beta_maintenance');
admin('policy','maintenance','0');
expect(await req('/v1/catalog',undefined,undefined,'38'),426,'client_update_required');
expect(await req('/v1/catalog',undefined,undefined,null),426,'client_update_required');
expect(await req('/v1/session',{}),403,'beta_invite_required');
expect(await req('/v1/account/register',{username:'beta_closed',password}),403,'beta_invite_required');
const revoked=admin('invite','--hours','1');admin('revoke-invite',revoked.hash);
expect(await req('/v1/account/register',{username:'beta_closed',password,notice_version:1,invite:revoked.invite}),403,'beta_invite_invalid');
const expired=admin('invite','--hours','1');
assert.match(expired.hash,/^[a-f0-9]{64}$/);
command(['exec','-T','postgres','psql','-X','-v','ON_ERROR_STOP=1','-U','astral','-d','astral_authority','-c',"UPDATE astral_beta.invites SET expires=0 WHERE hash='"+expired.hash+"'"]);
expect(await req('/v1/account/register',{username:'beta_closed',password,notice_version:1,invite:expired.invite}),403,'beta_invite_invalid');
const invite=admin('invite','--hours','1').invite;
const result=await Promise.all(['beta_alpha','beta_bravo'].map(username=>req('/v1/account/register',{username,password,notice_version:1,invite})));
assert.deepEqual(result.map(r=>r.status).sort(),[201,403]);
const actor=result.find(r=>r.status===201).data;
assert.ok(actor.token&&actor.refresh_token&&actor.player_id);
expect(await req('/v1/profile',undefined,actor.token),200);
expect(await req('/v1/account/login',{username:'scale_fixture_a',password:'synthetic-ci-password-a'}),403,'beta_access_denied');
admin('policy','social','0');
expect(await req('/v1/social',undefined,actor.token),403,'feature_disabled');
expect(await req('/v1/action',{op:'social_join',nickname:'Beta Alpha',revision:actor.revision},actor.token,'40',randomUUID()),403,'feature_disabled');
admin('policy','social','1');
admin('policy','feedback','0');
expect(await req('/v1/beta/feedback',{category:'bug',rating:3},actor.token),403,'feature_disabled');
admin('policy','feedback','1');
expect(await req('/v1/beta/feedback',{category:'bug',rating:3},actor.token),200);
const privacy=expect(await req('/v1/beta/privacy',{kind:'access'},actor.token),200);
assert.equal(expect(await req('/v1/beta/privacy',{kind:'access'},actor.token),200).id,privacy.id);
const exported=admin('export-privacy',privacy.id);
assert.equal(exported.account[0].player_id,actor.player_id);
assert.equal(exported.account[0].username,actor.username);
assert.equal(exported.profile[0].revision,actor.revision);
assert.ok(!/password_hash|recovery_hash|token_hash|session_hash/.test(JSON.stringify(exported)));
admin('resolve-privacy',privacy.id,'resolved');
const key=randomUUID(),body={op:'battle',stage:1,revision:actor.revision};
const pending=expect(await req('/v1/jobs',body,actor.token,'40',key),202);
admin('policy','maintenance','1');
command(['up','-d','--wait','--scale','worker=2','worker']);
await sleep(1500);
assert.match(pending.job_id,/^[0-9a-f-]{36}$/);
assert.equal(command(['exec','-T','postgres','psql','-X','-v','ON_ERROR_STOP=1','-U','astral','-d','astral_authority','-Atc',"SELECT status||':'||attempts FROM astral_authority.commands WHERE id='"+pending.job_id+"'"]).trim(),'queued:0');
expect(await req('/v1/jobs/'+pending.job_id,undefined,actor.token),503,'beta_maintenance');
admin('policy','maintenance','0');
let battle;
for(let i=0;i<35;i++){
 const r=await req('/v1/jobs/'+pending.job_id,undefined,actor.token);
 if(r.status===200){battle=r.data;break;}
 assert.ok([202,429,503].includes(r.status));await sleep(500);
}
assert.equal(battle?.revision,actor.revision+1);
admin('policy','min_build','41');
expect(await req('/v1/profile',undefined,actor.token),426,'client_update_required');
admin('policy','min_build','40');
admin('suspend',actor.player_id);
expect(await req('/v1/profile',undefined,actor.token),401,'unauthorized');
expect(await req('/v1/session/refresh',{refresh_token:actor.refresh_token}),401,'unauthorized');
expect(await req('/v1/account/login',{username:actor.username,password}),403,'beta_access_denied');
admin('restore',actor.player_id);
const restored=expect(await req('/v1/account/login',{username:actor.username,password}),200);
const deletion=expect(await req('/v1/beta/privacy',{kind:'deletion'},restored.token),200);
assert.equal(admin('plan-deletion',deletion.id).eligible_pristine,false);
assert.throws(()=>admin('delete-pristine',deletion.id,'--confirm',deletion.id),/deletion_requires_manual_review/);
const cleanInvite=admin('invite','--hours','1').invite;
const clean=expect(await req('/v1/account/register',{username:'beta_pristine',password,invite:cleanInvite,notice_version:1}),201);
const erase=expect(await req('/v1/beta/privacy',{kind:'deletion'},clean.token),200);
assert.equal(admin('plan-deletion',erase.id).eligible_pristine,true);
assert.throws(()=>admin('delete-pristine',erase.id,'--confirm',erase.id),/suspend_first/);
admin('suspend',clean.player_id);
assert.throws(()=>admin('delete-pristine',erase.id,'--confirm',randomUUID()),/confirmation_mismatch/);
assert.equal(admin('delete-pristine',erase.id,'--confirm',erase.id).scope,'active_postgres_only');
expect(await req('/v1/account/login',{username:'beta_pristine',password}),401,'invalid_credentials');
expect(await req('/v1/account/register',{username:'beta_reuse',password,invite:cleanInvite,notice_version:1}),403,'beta_invite_invalid');
const dashboard=admin('dashboard');
assert.ok(dashboard.members.active>=1&&Array.isArray(dashboard.feedback));
// Identity limiter is intentionally shared across the gateway IP. Start the
// Godot registration in a fresh minute instead of weakening admission rules.
await sleep(60000-Date.now()%60000+1000);
const godotInvite=admin('invite','--hours','1').invite;
execFileSync('bash',['tools/run_godot_test.sh','res://tests/closed_beta_test.gd'],{env:{...process.env,ASTRAL_BETA_INVITE:godotInvite},stdio:['ignore','inherit','inherit'],timeout:120000});
admin('policy','maintenance','1');
console.log('Beta version policy, invite race, membership, flags, privacy, maintenance queue and suspension verified');
