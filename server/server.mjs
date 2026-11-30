import { createServer } from 'node:http';
import { isIP } from 'node:net';
import { randomBytes, randomInt, randomUUID } from 'node:crypto';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { digest, openStore, SESSION_TTL } from './store.mjs';
import { transactionFlow } from './flow.mjs';
import {tracer} from './telemetry.mjs';
import { IdentityError, credentials, passwordHash, verifyPassword, recoveryCode, tokenFormat, revokePlayer, issue, rotate, logout } from './identity.mjs';

import { active,utcDay,publicCatalog,readLive,writeLive,eventState,countEvents,loadCatalog,publish } from './live.mjs';

import { SocialError,socialOp,socialInput,socialView,planSocial,updatePublic } from './social.mjs';

import { BoundedQueue,CapacityError,boundedInt,consumeLimit,createMetrics } from './operations.mjs';

import { findReceipt,saveReceipt } from './receipts.mjs';

import { PostgresRepository } from './authority/repository.mjs';
import {betaPolicy,publicBeta,checkBuild,checkFeature,requireMember,inviteHash,validateInvite,redeemInvite,feedback,privacyRequest} from './authority/beta.mjs';
import { prepareBattle,usableBattle } from './authority/parallel.mjs';
import { submitCommand,findCommand,getCommand,claimCommand,ownsLease,completeCommand,retryCommand,appendOutbox,TERMINAL } from './authority/commands.mjs';
const parsedBody=Symbol('parsedBody');
const exec = promisify(execFile);
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const MAX_BODY = 8192;
const MAX_QUEUE = 16;
// Full receipt retention is handled transactionally in receipts.mjs.
const actions = new Set(['summon','upgrade','formation','battle','equip','claim_daily','claim_achievement','summon_multi','challenge','banner_pull','event_claim','event_battle','login_claim']);
class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; }
}
async function readJson(req) {
  if(req[parsedBody])return req[parsedBody];
  if (!String(req.headers['content-type'] || '').startsWith('application/json')) throw new HttpError(415,'json_required');
  const chunks = []; let total = 0;
  for await (const chunk of req) {
    total += chunk.length;
    if (total > MAX_BODY) throw new HttpError(413,'body_too_large');
    chunks.push(chunk);
  }
  try {
    const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (!body || typeof body !== 'object' || Array.isArray(body)) throw Error();
    return body;
  } catch { throw new HttpError(400,'invalid_json'); }
}
function actionInput(body) {
  if (typeof body.op==='string'&&socialOp(body.op))return socialInput(body);
  if (!actions.has(body.op)) throw new HttpError(400,'unknown_action');
  // Explicit allowlist, stable property order; never trust outcomes, balances or seeds.
  switch(body.op) {
    case 'summon': return {op:'summon'};
    case 'summon_multi': return {op:'summon_multi'};
    case 'banner_pull': return {op:'banner_pull',banner:body.banner,count:body.count,catalog_version:body.catalog_version};
    case 'event_claim': case 'event_battle': return {op:body.op,event:body.event,catalog_version:body.catalog_version};
    case 'login_claim': return {op:'login_claim',day:body.day,catalog_version:body.catalog_version};
    case 'challenge': return {op:'challenge',mode:body.mode,index:body.index};
    case 'upgrade': return {op:'upgrade',id:body.id,kind:body.kind};
    case 'formation': return {op:'formation',ids:body.ids};
    case 'battle': return {op:'battle',stage:body.stage};
    case 'equip': return {op:'equip',id:body.id,relic:body.relic};
    case 'claim_daily': return {op:'claim_daily',index:body.index,day:body.day};
    case 'claim_achievement': return {op:'claim_achievement',index:body.index};
  }
}
export async function makeServer({ dataDir = process.env.DATA_DIR || resolve(root,'server-data'), godot = process.env.GODOT_BIN || 'godot', allowedOrigin = process.env.ALLOWED_ORIGIN || '', gameDir = resolve(root,'game'), catalogPath = resolve(root,'server/catalog.json'), hardened = process.env.ASTRAL_HARDENED==='1', metricsEnabled = process.env.ASTRAL_METRICS==='1', structuredLogs = process.env.ASTRAL_LOGS==='1', trustProxy = process.env.ASTRAL_TRUST_PROXY==='1', readWorkers = boundedInt(process.env.ASTRAL_READ_WORKERS,2,1,4), distributed = process.env.ASTRAL_BACKEND==='postgres' } = {}) {
  const channel=process.env.ASTRAL_CHANNEL||'lab';
  if(!['lab','closed-beta'].includes(channel)||channel==='closed-beta'&&(!distributed||!hardened))throw Error('invalid_release_channel');
  const beta=channel==='closed-beta';
  dataDir = resolve(dataDir);
  await mkdir(dataDir,{recursive:true,mode:0o700});
  const db = distributed?await PostgresRepository.open():openStore(join(dataDir,'astral.sqlite'));
  const bootstrap=async()=>{if(distributed){
    const installed=(await db.queryAsync("SELECT to_regnamespace('astral_beta') IS NOT NULL AS installed")).rows[0].installed;
    if(installed!==beta)throw Error('beta_channel_database_mismatch');
    if(beta)await betaPolicy(db);
  }if(!(await loadCatalog(db)))(await publish(db,JSON.parse(await readFile(catalogPath,'utf8'))));};
  try { if(distributed)await db.exclusive(bootstrap);else await bootstrap(); }
  catch(err){await db.close();throw err;}
  const authorityGate=new BoundedQueue({workers:distributed?boundedInt(process.env.ASTRAL_PG_POOL,4,2,8):1,capacity:16,waitMs:8000});
  const limit=(scope,subject,max,now)=>distributed?db.limit(scope,subject,max):consumeLimit(db,scope,subject,max,now);
  const writes=new BoundedQueue({workers:distributed?2:1,capacity:MAX_QUEUE,waitMs:8000});
  const reads=new BoundedQueue({workers:readWorkers,capacity:12,waitMs:4000});
  const engine=new BoundedQueue({workers:readWorkers+1,capacity:readWorkers+2,waitMs:4000});
  const metrics=createMetrics({log:structuredLogs});
  let stopping=false;
  const rate = new Map();
  const identityRate = new Map();
  async function rpc(profile, request) { return engine.run(()=>tracer.span('engine.rpc',async()=>{
    const start=performance.now();let failed=true;
    const dir = await mkdtemp(join(dataDir,'rpc-'));
    try {
      const path = join(dir,'profile.cfg');
      if (profile !== null) await writeFile(path,profile,{mode:0o600});
      const encoded = Buffer.from(JSON.stringify(request)).toString('base64');
      const {stdout,stderr} = await exec(godot,['--headless','--path',gameDir,'--script','res://server/engine_rpc.gd','--',path,encoded],{timeout:15000,maxBuffer:6*1024*1024});
      if (/SCRIPT ERROR|Parse Error|ERROR:/.test(stdout+'\n'+stderr)) throw new Error('engine_failed');
      const line = stdout.split(/\r?\n/).findLast(s=>s.startsWith('RPC_RESULT:'));
      if (!line) throw new Error('missing_rpc_result');
      const result = JSON.parse(line.slice(11));
      const value={result,profile:result.ok && request.op !== 'profile' ? await readFile(path,'utf8') : profile};
      failed=false;return value;
    } finally { metrics.engine((performance.now()-start)/1000,failed);await rm(dir,{recursive:true,force:true}); }
  }));}
  function enqueue(fn){return writes.run(fn);}
  function respond(res,status,body) {
    res.writeHead(status,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff'});
    res.end(JSON.stringify(distributed&&body.ok&&body.profile?{...body,async_actions:true}:body));
  }
  async function authenticate(req) {
    const match = /^Bearer ([a-f0-9]{64})$/.exec(String(req.headers.authorization || ''));
    if (!match) throw new HttpError(401,'unauthorized');
    return (await authenticateHash(digest(match[1])));
  }
  async function authenticateHash(tokenHash) {
    if(typeof tokenHash!=='string')throw new HttpError(401,'unauthorized');
    const row = (await db.prepare('SELECT p.*,s.family FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=? AND s.expires>?').get(tokenHash,Date.now()));
    if (!row) throw new HttpError(401,'unauthorized');
    if(beta)await requireMember(db,row.id);
    return {...row,tokenHash};
  }
  async function receiptResponse(row,key,fingerprint){
    const receipt=(await findReceipt(db,row.id,key));
    if(!receipt)return null;
    if(receipt.fingerprint!==fingerprint)throw new HttpError(409,'idempotency_conflict');
    if(receipt.compacted)return {status:410,body:{ok:false,error:'receipt_compacted',committed:true,revision:row.revision}};
    return {status:200,body:JSON.parse(receipt.response)};
  }
  async function commandResponse(row,job){
    if(job.status==='done'){
      const result=(await receiptResponse(row,job.key,job.fingerprint));
      if(!result)throw Error('missing_command_receipt');
      return result;
    }
    if(job.status==='failed')return {status:job.result_status===503?409:job.result_status,body:JSON.parse(job.response)};
    return {status:202,body:{ok:false,error:'job_pending',job_id:job.id,job_status:job.status,uncertain:true}};
  }
  async function executeAction(row,operation,key,fingerprint,revision,job=null,prepared=null){
        const receipt=(await findReceipt(db,row.id,key));
        if(receipt){
          if(receipt.fingerprint!==fingerprint) throw new HttpError(409,'idempotency_conflict');
          if(receipt.compacted)return {status:410,body:{ok:false,error:'receipt_compacted',committed:true,revision:row.revision}};
          return {status:200,body:JSON.parse(receipt.response)};
        }
        if(beta)checkFeature(await betaPolicy(db),operation.op);
        if(row.revision!==revision) return {status:409,body:{ok:false,error:'revision_conflict',revision:row.revision}};
        const acceptedAt=Date.now(),catalog=(await loadCatalog(db)),live=(await readLive(db,row.id));
        const social=socialOp(operation.op)?(await planSocial(db,row.id,operation,acceptedAt)):null;
        let request=social?social.request:{...operation,seed:randomInt(1,2147483647)};
        if(['banner_pull','event_claim','event_battle','login_claim'].includes(operation.op)){
          if(operation.catalog_version!==catalog.version)throw new HttpError(409,'catalog_conflict');
          if(operation.op==='banner_pull'){
            const banner=catalog.banners.find(b=>b.id===operation.banner&&b.id!=='standard'&&active(b,acceptedAt));
            if(!banner||![1,10].includes(operation.count))throw new HttpError(400,'invalid_banner');
            request={op:'featured_pull',count:operation.count,featured:banner.featured,pity:Object.hasOwn(live.pity,banner.id)?live.pity[banner.id]:0};
          }else if(operation.op==='login_claim'){
            const day=utcDay(acceptedAt);
            if(operation.day!==day||live.login_day>=day)throw new HttpError(400,'invalid_login_claim');
            request={op:'live_reward',...catalog.login_reward};
            live.login_day=day;
          }else{
            const event=catalog.events.find(e=>e.id===operation.event&&active(e,acceptedAt));
            if(!event)throw new HttpError(400,'inactive_event');
            const progress=eventState(live,event.id);
            if(operation.op==='event_claim'){
              if(progress.claimed||progress.count<event.target)throw new HttpError(400,'invalid_event_claim');
              request={op:'live_reward',...event.reward};
              live.events[event.id]={...progress,claimed:true};
            }else{
              if(event.metric!=='challenge_wins'||progress.claimed||progress.count>=event.target)throw new HttpError(400,'invalid_event_challenge');
              request={op:'event_battle',stage:event.stage,seed:request.seed};
            }
          }
        }
        const next=usableBattle(prepared,row,operation,acceptedAt)?prepared.next:await rpc(row.profile,request);
        if(!next.result.ok) return {status:['save_failed','profile_unavailable'].includes(next.result.error)?500:400,body:next.result};
        if(operation.op==='banner_pull')live.pity[operation.banner]=next.result.result.banner_pity;
        countEvents(catalog,live,operation,next.result.result||{},acceptedAt);
        const response={...next.result,revision:row.revision+1,player_id:row.id,live};
        (await transactionFlow(db,function*(){
          const updated=(yield db.prepare('UPDATE players SET profile=?,revision=revision+1 WHERE id=? AND revision=?').run(next.profile,row.id,row.revision));
          if(updated.changes!==1) throw new HttpError(409,'revision_conflict');
          (yield writeLive(db,row.id,live));
          if(social){(yield social.commit(next));response.result=social.getResult(next);}
          (yield updatePublic(db,row.id,next.result.profile));
          (yield saveReceipt(db,row.id,key,fingerprint,response));
          if(distributed)(yield appendOutbox(db,row,operation,response.revision,Date.now()));
          if(job)(yield completeCommand(db,job,200,response,Date.now()));
        }));
        return {status:200,body:response};
  }
  async function processCommand(){
    if(!distributed||stopping)return false;
    const job=await authorityGate.run(()=>db.exclusive(async()=>{
      if(beta&&(await betaPolicy(db)).maintenance)return null;
      return transactionFlow(db,function*(){return (yield claimCommand(db,Date.now()));});
    }));
    if(!job)return false;
    const operation=JSON.parse(job.operation);
    let prepared=null;
    if(['battle','challenge'].includes(operation.op)){
      try{
        const snapshot=await authorityGate.run(()=>db.exclusive(async()=>{
          if(!(await ownsLease(db,job,Date.now())))return null;
          const current=(await getCommand(db,job.player_id,job.id));
          const row=(await authenticateHash(current.session_hash));
          if(row.id!==job.player_id||row.revision!==job.revision||(await findReceipt(db,row.id,job.key)))return null;
          return row;
        },{readOnly:true}));
        // No SQL or economic mutations while the simulation runs.
        if(snapshot){
          metrics.parallel(1);
          try{prepared=await prepareBattle(rpc,snapshot,operation);}finally{metrics.parallel(-1);}
        }
      }catch(err){
        if(!(err instanceof HttpError||err instanceof CapacityError)){
          await authorityGate.run(()=>db.exclusive(async()=>{if((await ownsLease(db,job,Date.now())))(await retryCommand(db,job,Date.now()));}));
          return true;
        }
      }
    }
    await authorityGate.run(()=>db.exclusive(async()=>{
      if(!(await ownsLease(db,job,Date.now())))return;
      if(beta&&(await betaPolicy(db)).maintenance){
        await db.prepare("UPDATE astral_authority.commands SET status='queued',attempts=attempts-1,lease_token=NULL,lease_until=NULL,available=? WHERE id=? AND lease_token=? AND status='running'").run(Date.now()+2000,job.id,job.lease_token);
        return;
      }
      // Reload session hash after a duplicate submission with a renewed token.
      const current=(await getCommand(db,job.player_id,job.id));
      let result;
      try{
        const row=(await authenticateHash(current.session_hash));
        if(row.id!==job.player_id)throw new HttpError(401,'unauthorized');
        result=await executeAction(row,operation,job.key,job.fingerprint,job.revision,job,prepared);
      }catch(err){
        if(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError){
          result={status:err.status===401?409:err.status,body:{ok:false,error:err.status===401?'job_session_revoked':err.message}};
        }else{
          if(structuredLogs)console.error(JSON.stringify({event:'command_execution_error',category:'unexpected',sqlstate:/^[0-9A-Z]{5}$/.test(err.code||'')?err.code:undefined}));
          (await retryCommand(db,job,Date.now()));return;
        }
      }
      // A new successful mutation completes its job inside the same transaction
      // as profile/live/social state, receipt and outbox. Replayed receipts and
      // deterministic rejections can complete here without reapplying anything.
      if(!(await ownsLease(db,job,Date.now())))return;
      if(result.status>=500)(await retryCommand(db,job,Date.now()));
      else (await completeCommand(db,job,result.status,result.body,Date.now()));
    },{player:['battle','challenge'].includes(operation.op)?job.player_id:null}));
    return true;
  }
  const handler=async(req,res)=>{
    const requestId=res.getHeader('x-request-id');
    if(distributed)res.setHeader('x-astral-replica',process.env.ASTRAL_REPLICA||'authority');
    res.setHeader('x-frame-options','DENY');
    res.setHeader('referrer-policy','no-referrer');
    res.setHeader('x-content-type-options','nosniff');
    try {
      if(String(req.url||'').length>512)throw new HttpError(414,'uri_too_long');
      if(req.method==='GET'&&req.url==='/metrics'){
        if(!metricsEnabled)throw new HttpError(404,'not_found');
        res.writeHead(200,{'content-type':'text/plain; version=0.0.4','cache-control':'no-store'});
        res.end(metrics.render(distributed?{writes,reads,engine,authority:authorityGate}:{writes,reads,engine},{repository:distributed?db.metrics():null,trace:tracer.snapshot()}));return;
      }
      if(req.method==='GET'&&req.url==='/ready'){
        (await db.prepare('SELECT 1').get());
        respond(res,stopping||writes.size>=MAX_QUEUE?503:200,{ok:!stopping&&writes.size<MAX_QUEUE});return;
      }
      if(stopping)throw new HttpError(503,'shutting_down');
      const origin = req.headers.origin;
      if (origin) {
        if (origin !== allowedOrigin) throw new HttpError(403,'origin_denied');
        res.setHeader('access-control-allow-origin',origin);
        res.setHeader('vary','Origin');
        res.setHeader('access-control-allow-headers','authorization,content-type,idempotency-key,x-astral-client-version');
        res.setHeader('access-control-allow-methods','GET,POST,OPTIONS');
      }
      if(req.method==='OPTIONS'){res.writeHead(204);res.end();return;}
      if(req.method==='GET' && req.url==='/health'){
        const schema=distributed?6:(await db.prepare('PRAGMA user_version').get()).user_version;
        const ready=distributed?(await db.queryAsync('SELECT 1 FROM live_catalog WHERE singleton=1')).rows.length>0:!!(await loadCatalog(db));
        if(schema!==6||!ready)throw new HttpError(503,'not_ready');
        if(distributed&&!await db.pingCacheAsync())throw new HttpError(503,'rate_service_unavailable');
        if(beta)await betaPolicy(db);
        respond(res,200,{ok:true,api:1,schema,...(distributed?{backend:'postgres',async_actions:true}:{}) ,...(beta?{channel:'closed-beta'}:{})});return;
      }
      const forwarded=req.headers['x-astral-client-ip'];
      const ip=trustProxy&&typeof forwarded==='string'&&isIP(forwarded)?forwarded:(req.socket.remoteAddress||'unknown'),now=Date.now();
      if(hardened&&(!(await limit('global','all',600,now))||!(await limit('ip',ip,120,now))))throw new HttpError(429,'rate_limited');
      if(rate.size>1024) for(const [key,value] of rate) if(now-value.start>60000) rate.delete(key);
      if(!rate.has(ip) && rate.size>=2048) throw new HttpError(429,'rate_limited');
      let entry=rate.get(ip);
      if(!entry || now-entry.start>60000){entry={start:now,count:0};rate.set(ip,entry);}
      if(++entry.count>(hardened?120:60)) throw new HttpError(429,'rate_limited');
      const policy=beta?await betaPolicy(db):null;
      if(beta&&req.method==='GET'&&req.url==='/v1/beta/status'){respond(res,200,publicBeta(policy));return;}
      if(beta){
        checkBuild(policy,req.headers['x-astral-client-version']);
        if(req.method==='POST'&&['/v1/session','/v1/account/link'].includes(req.url))throw new HttpError(403,'beta_invite_required');
        if(req.method==='GET'&&req.url.startsWith('/v1/social')&&!policy.social)throw new HttpError(403,'feature_disabled');
        if(req.method==='GET'&&req.url==='/v1/live'&&!policy.live)throw new HttpError(403,'feature_disabled');
        if(req.method==='POST'&&['/v1/beta/feedback','/v1/beta/privacy'].includes(req.url)){
          const row=await authenticate(req),body=await readJson(req);
          if(req.url.endsWith('/feedback')&&!policy.feedback)throw new HttpError(403,'feature_disabled');
          const data=req.url.endsWith('/feedback')?await feedback(db,row.id,body,now):await privacyRequest(db,row.id,body,now);
          respond(res,200,data);return;
        }
      }
      if(req.method==='GET' && req.url==='/v1/catalog'){
        respond(res,200,{ok:true,...publicCatalog((await loadCatalog(db)),now)});return;
      }
      if(req.method==='GET' && req.url==='/v1/live'){
        const row=(await authenticate(req));
        respond(res,200,{ok:true,player_id:row.id,revision:row.revision,catalog:publicCatalog((await loadCatalog(db)),now),live:(await readLive(db,row.id))});return;
      }
      if(req.method==='GET' && (req.url==='/v1/social'||req.url.startsWith('/v1/social?'))){
        const data=await (distributed?reads.run.bind(reads):enqueue)(async()=>{
          const row=(await authenticate(req));
          const query=new URL(req.url,'http://localhost').searchParams.get('q')||'';
          return {ok:true,player_id:row.id,revision:row.revision,social:(await socialView(db,row.id,Date.now(),query))};
        });
        respond(res,200,data);return;
      }
      if(req.method==='POST' && req.url==='/v1/session'){
        if(hardened&&!(await limit('guest_create',ip,6,now)))throw new HttpError(429,'rate_limited');
        const token=randomBytes(32).toString('hex'), id=randomUUID(), expires=now+SESSION_TTL;
        const created=await enqueue(async()=>{
          const next=await rpc(null,{op:'create'});
          if(!next.result.ok) throw new HttpError(500,'session_failed');
          (await transactionFlow(db,function*(){
            (yield db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,next.profile));
            (yield db.prepare('INSERT INTO sessions(token_hash,player_id,expires) VALUES(?,?,?)').run(digest(token),id,expires));
          }));
          return next.result;
        });
        respond(res,201,{...created,token,player_id:id,expires_at:expires,revision:0});return;
      }
      if(req.method==='POST' && (req.url.startsWith('/v1/account/') || req.url==='/v1/session/refresh')){
        if(identityRate.size>1024)for(const [key,value] of identityRate)if(now-value.start>60000)identityRate.delete(key);
        if(!identityRate.has(ip)&&identityRate.size>=2048)throw new HttpError(429,'rate_limited');
        let localLimit=identityRate.get(ip);
        if(!localLimit||now-localLimit.start>60000){localLimit={start:now,count:0};identityRate.set(ip,localLimit);}
        if(++localLimit.count>20)throw new HttpError(429,'rate_limited');
        const body=await readJson(req);
        if(hardened){
          if(!(await limit('identity_ip',ip,20,now)))throw new HttpError(429,'rate_limited');
          if(req.url!=='/v1/session/refresh'&&typeof body.username==='string'&&!(await limit('identity_name',body.username.trim().toLowerCase().slice(0,32),12,now)))throw new HttpError(429,'rate_limited');
        }
        const data=await enqueue(async()=>{
          if(req.url==='/v1/session/refresh'){
            if(beta&&tokenFormat(body.refresh_token)){
              const candidate=await db.prepare('SELECT player_id FROM refresh_tokens WHERE token_hash=?').get(digest(body.refresh_token));
              if(candidate)await requireMember(db,candidate.player_id);
            }
            return {ok:true,...(await rotate(db,body.refresh_token))};
          }
          if(req.url==='/v1/account/recovery-code'){
            const row=(await authenticate(req));
            const account=(await db.prepare('SELECT * FROM accounts WHERE player_id=?').get(row.id));
            if(!account||typeof body.password!=='string'||Buffer.byteLength(body.password)>256||!await verifyPassword(body.password,account.password_hash))throw new HttpError(401,'invalid_credentials');
            const code=recoveryCode();
            (await db.prepare('UPDATE accounts SET recovery_hash=? WHERE player_id=?').run(digest(code),row.id));
            return {ok:true,recovery_code:code};
          }
          if(!['/v1/account/register','/v1/account/link','/v1/account/login','/v1/account/recover'].includes(req.url))throw new HttpError(404,'not_found');
          const {username,password}=credentials(body);
          const account=(await db.prepare('SELECT * FROM accounts WHERE username=?').get(username));
          if(req.url==='/v1/account/login'){
            if(!await verifyPassword(password,account?.password_hash)||!account)throw new HttpError(401,'invalid_credentials');
            if(beta)await requireMember(db,account.player_id);
            const row=(await db.prepare('SELECT * FROM players WHERE id=?').get(account.player_id));
            const next=await rpc(row.profile,{op:'profile'});
            if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
            const tokens=(await transactionFlow(db,function*(){return (yield issue(db,row.id));}));
            return {...next.result,...tokens,username,revision:row.revision};
          }
          if(req.url==='/v1/account/recover'){
            if(!account||!tokenFormat(body.recovery_code)||digest(body.recovery_code)!==account.recovery_hash)throw new HttpError(401,'invalid_credentials');
            if(beta)await requireMember(db,account.player_id);
            const hash=await passwordHash(password),code=recoveryCode();
            const row=(await db.prepare('SELECT * FROM players WHERE id=?').get(account.player_id));
            const next=await rpc(row.profile,{op:'profile'});
            if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
            const tokens=(await transactionFlow(db,function*(){
              (yield db.prepare('UPDATE accounts SET password_hash=?,recovery_hash=? WHERE player_id=?').run(hash,digest(code),row.id));
              (yield revokePlayer(db,row.id));
              return (yield issue(db,row.id));
            }));
            return {...next.result,...tokens,username,revision:row.revision,recovery_code:code};
          }
          const invitation=beta?inviteHash(body):null;
          if(beta)await validateInvite(db,invitation,Date.now());
          if(account)throw new HttpError(409,'username_unavailable');
          const linking=req.url==='/v1/account/link';
          const row=linking?(await authenticate(req)):null;
          if(row&&(await db.prepare('SELECT 1 FROM accounts WHERE player_id=?').get(row.id)))throw new HttpError(409,'already_linked');
          const hash=await passwordHash(password),code=recoveryCode(),id=row?.id||randomUUID();
          const next=await rpc(row?.profile??null,{op:linking?'profile':'create'});
          if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
          const tokens=(await transactionFlow(db,function*(){
            if(!linking)(yield db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,next.profile));
            (yield db.prepare('INSERT INTO accounts(player_id,username,password_hash,recovery_hash) VALUES(?,?,?,?)').run(id,username,hash,digest(code)));
            if(beta)(yield redeemInvite(db,invitation,id,Date.now()));
            if(linking)(yield revokePlayer(db,id));
            return (yield issue(db,id));
          }));
          return {...next.result,...tokens,username,revision:row?.revision??0,recovery_code:code};
        });
        respond(res,req.url==='/v1/account/register'?201:200,data);return;
      }
      if(req.method==='POST' && req.url==='/v1/logout'){
        await enqueue(async()=>(await logout(db,(await authenticate(req)))));
        respond(res,200,{ok:true});return;
      }
      if(req.method==='GET' && req.url==='/v1/profile'){
        const data=await reads.run(async()=>{
          const row=(await authenticate(req));
          const next=await rpc(row.profile,{op:'profile'});
          if(!next.result.ok) throw new HttpError(500,'profile_unavailable');
          return {...next.result,revision:row.revision,player_id:row.id};
        });
        respond(res,200,data);return;
      }
      if(distributed&&req.method==='GET'&&/^\/v1\/jobs\/[0-9a-f-]{36}$/.test(req.url)){
        const row=(await authenticate(req)),job=(await getCommand(db,row.id,req.url.slice(9)));
        if(!job)throw new HttpError(404,'job_not_found');
        const data=(await commandResponse(row,job));
        respond(res,data.status,data.body);return;
      }
      if(req.method!=='POST' || (req.url!=='/v1/action'&&!(distributed&&req.url==='/v1/jobs'))) throw new HttpError(404,'not_found');
      const actor=(await authenticate(req));
      if(hardened&&!(await limit('player_action',actor.id,30,now)))throw new HttpError(429,'rate_limited');
      const body=await readJson(req);
      const operation=actionInput(body);
      const key=String(req.headers['idempotency-key'] || '');
      if(!/^[A-Za-z0-9_-]{16,96}$/.test(key)) throw new HttpError(400,'idempotency_key_required');
      if(!Number.isSafeInteger(body.revision) || body.revision<0) throw new HttpError(400,'revision_required');
      const fingerprint=digest(JSON.stringify([body.revision,operation]));
      // Only single-player direct mutations use shared global + per-player
      // locking. Admission, identity and social remain exclusive globally.
      if(distributed&&req.url==='/v1/action'&&actions.has(operation.op))await db.lockPlayer(actor.id);
      const data=await enqueue(async()=>{
        const row=(await authenticate(req));
        if(distributed){
          const existing=(await findCommand(db,row.id,key));
          if(existing){
            if(existing.fingerprint!==fingerprint)throw new HttpError(409,'idempotency_conflict');
            if(req.url==='/v1/jobs'){
              const submitted=(await submitCommand(db,row,key,fingerprint,body.revision,operation,Date.now()));
              return submitted.command?(await commandResponse(row,submitted.command)):submitted;
            }
            return (await commandResponse(row,existing));
          }
          if(req.url==='/v1/jobs'){
            const receipt=(await receiptResponse(row,key,fingerprint));
            if(receipt)return receipt;
            if(beta)checkFeature(policy,operation.op);
            if(row.revision!==body.revision)return {status:409,body:{ok:false,error:'revision_conflict',revision:row.revision}};
            const submitted=(await submitCommand(db,row,key,fingerprint,body.revision,operation,Date.now()));
            return submitted.command?(await commandResponse(row,submitted.command)):submitted;
          }
        }
        return executeAction(row,operation,key,fingerprint,body.revision);
      });
      respond(res,data.status,data.body);
    }catch(err){
      if(distributed&&['40001','40P01','55P03'].includes(err.code))err=new CapacityError('transaction_retry');
      if(!res.headersSent&&(err.status===429||err.status===503))res.setHeader('retry-after',err.status===429?'60':'2');
      if(structuredLogs&&!(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError))console.error(JSON.stringify({event:'internal_error',request_id:requestId,category:'unexpected',sqlstate:/^[0-9A-Z]{5}$/.test(err.code||'')?err.code:undefined}));
      if(!res.headersSent && !res.destroyed) respond(res,(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError)?err.status:500,{ok:false,error:(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError)?err.message:'internal_error'});
    }
  };
  const dispatch=async(req,res)=>{
    if(process.env.ASTRAL_ROLE==='command-worker'&&!(req.method==='GET'&&req.url==='/metrics')){respond(res,404,{ok:false,error:'not_found'});return;}
    if(!distributed)return handler(req,res);
    try{
      // Parse bounded bodies before taking the cross-process lock.
      if(req.method==='POST'&&(req.url==='/v1/action'||req.url==='/v1/jobs'||req.url==='/v1/session/refresh'||req.url.startsWith('/v1/account/')||req.url.startsWith('/v1/beta/')))req[parsedBody]=await readJson(req);
      if(req.method==='GET'&&req.url==='/metrics')return handler(req,res);
      await authorityGate.run(()=>{
        if(req.method==='OPTIONS'||(req.method==='GET'&&['/health','/ready'].includes(req.url)))return handler(req,res);
        const playerScoped=req.method==='POST'&&req.url==='/v1/action'&&actions.has(req[parsedBody]?.op);
        return db.exclusive(()=>handler(req,res),{readOnly:req.method==='GET',shared:playerScoped});
      });
    }catch(err){
      if(!res.headersSent&&!res.destroyed){
        if(err.status===503)res.setHeader('retry-after','2');
        respond(res,err instanceof HttpError||err instanceof CapacityError?err.status:500,{ok:false,error:err instanceof HttpError||err instanceof CapacityError?err.message:'internal_error'});
      }
    }
  };
  const server=createServer({maxHeaderSize:8192},(req,res)=>{
    const requestId=randomUUID(),start=performance.now();let observed=false;
    res.setHeader('x-request-id',requestId);
    const observe=status=>{if(!observed){observed=true;metrics.observe(req,status,start,requestId);}};
    res.once('finish',()=>observe(res.statusCode));res.once('close',()=>observe(499));
    const execute=()=>dispatch(req,res);
    const pending=req.url==='/metrics'?execute():tracer.span('http.request',execute,{root:true,route:req.url,status:()=>res.writableFinished?res.statusCode:499});
    Promise.resolve(pending).catch(()=>{if(!res.headersSent&&!res.destroyed)respond(res,500,{ok:false,error:'internal_error'});else if(!res.writableEnded)res.destroy();});
  });
  server.processCommand=()=>tracer.span('command.process',processCommand,{root:true});
  server.closeAuthority=async()=>{stopping=true;authorityGate.close();await authorityGate.idle();await db.close();};
  server.requestTimeout=20000;
  server.headersTimeout=10000;
  server.maxRequestsPerSocket=100;
  server.keepAliveTimeout=5000;
  server.on('close',()=>{stopping=true;authorityGate.close();writes.close();reads.close();Promise.all([writes.idle(),reads.idle(),authorityGate.idle()]).then(()=>{engine.close();return engine.idle();}).then(()=>db.close()).catch(()=>{if(structuredLogs)console.error(JSON.stringify({event:'shutdown_error'}));});});
  server.beginShutdown=()=>{stopping=true;};
  return server;
}
if(process.argv[1] && resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  process.umask(0o077);
  const server=await makeServer();
  server.once('close',()=>{void tracer.close();});
  const host=process.env.HOST || '127.0.0.1',port=Number(process.env.PORT || 8787);
  if(process.env.ASTRAL_ROLE==='command-worker'){
    if(process.env.ASTRAL_BACKEND!=='postgres')throw Error('postgres_worker_required');
    let stop=false;
    server.listen(port,host);
    for(const signal of ['SIGTERM','SIGINT'])process.once(signal,()=>{stop=true;});
    while(!stop){
      try{if(!await server.processCommand())await new Promise(r=>setTimeout(r,300));}
      catch{await new Promise(r=>setTimeout(r,500));}
    }
    await new Promise(resolve=>server.close(resolve));
  }else{
    server.listen(port,host,()=>console.log('Astral API listening on '+host+':'+port));
    for(const signal of ['SIGTERM','SIGINT'])process.once(signal,()=>{server.beginShutdown();server.close();server.closeIdleConnections();});
  }
}
