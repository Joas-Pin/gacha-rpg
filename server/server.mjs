import { createServer } from 'node:http';
import { isIP } from 'node:net';
import { randomBytes, randomInt, randomUUID } from 'node:crypto';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { digest, openStore, transaction, SESSION_TTL } from './store.mjs';
import { IdentityError, credentials, passwordHash, verifyPassword, recoveryCode, tokenFormat, revokePlayer, issue, rotate, logout } from './identity.mjs';

import { active,utcDay,publicCatalog,readLive,writeLive,eventState,countEvents,loadCatalog,publish } from './live.mjs';

import { SocialError,socialOp,socialInput,socialView,planSocial,updatePublic } from './social.mjs';

import { BoundedQueue,CapacityError,boundedInt,consumeLimit,createMetrics } from './operations.mjs';

const exec = promisify(execFile);
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const MAX_BODY = 8192;
const MAX_QUEUE = 16;
const MAX_RECEIPTS = 2048;
const actions = new Set(['summon','upgrade','formation','battle','equip','claim_daily','claim_achievement','summon_multi','challenge','banner_pull','event_claim','event_battle','login_claim']);
class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; }
}
async function readJson(req) {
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
export async function makeServer({ dataDir = process.env.DATA_DIR || resolve(root,'server-data'), godot = process.env.GODOT_BIN || 'godot', allowedOrigin = process.env.ALLOWED_ORIGIN || '', gameDir = resolve(root,'game'), catalogPath = resolve(root,'server/catalog.json'), hardened = process.env.ASTRAL_HARDENED==='1', metricsEnabled = process.env.ASTRAL_METRICS==='1', structuredLogs = process.env.ASTRAL_LOGS==='1', trustProxy = process.env.ASTRAL_TRUST_PROXY==='1', readWorkers = boundedInt(process.env.ASTRAL_READ_WORKERS,2,1,4) } = {}) {
  dataDir = resolve(dataDir);
  await mkdir(dataDir,{recursive:true,mode:0o700});
  const db = openStore(join(dataDir,'astral.sqlite'));
  try { if(!loadCatalog(db))publish(db,JSON.parse(await readFile(catalogPath,'utf8'))); }
  catch(err){db.close();throw err;}
  const writes=new BoundedQueue({workers:1,capacity:MAX_QUEUE,waitMs:8000});
  const reads=new BoundedQueue({workers:readWorkers,capacity:12,waitMs:4000});
  const engine=new BoundedQueue({workers:readWorkers+1,capacity:readWorkers+2,waitMs:4000});
  const metrics=createMetrics({log:structuredLogs});
  let stopping=false;
  const rate = new Map();
  const identityRate = new Map();
  async function rpc(profile, request) { return engine.run(async()=>{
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
  });}
  function enqueue(fn){return writes.run(fn);}
  function respond(res,status,body) {
    res.writeHead(status,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff'});
    res.end(JSON.stringify(body));
  }
  function authenticate(req) {
    const match = /^Bearer ([a-f0-9]{64})$/.exec(String(req.headers.authorization || ''));
    if (!match) throw new HttpError(401,'unauthorized');
    const tokenHash = digest(match[1]);
    const row = db.prepare('SELECT p.*,s.family FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=? AND s.expires>?').get(tokenHash,Date.now());
    if (!row) throw new HttpError(401,'unauthorized');
    return {...row,tokenHash};
  }
  const server = createServer({maxHeaderSize:8192},async(req,res)=>{
    const requestId=randomUUID(),start=performance.now();
    res.setHeader('x-request-id',requestId);
    res.setHeader('x-frame-options','DENY');
    res.setHeader('referrer-policy','no-referrer');
    res.setHeader('x-content-type-options','nosniff');
    res.on('finish',()=>metrics.observe(req,res.statusCode,start,requestId));
    try {
      if(String(req.url||'').length>512)throw new HttpError(414,'uri_too_long');
      if(req.method==='GET'&&req.url==='/metrics'){
        if(!metricsEnabled)throw new HttpError(404,'not_found');
        res.writeHead(200,{'content-type':'text/plain; version=0.0.4','cache-control':'no-store'});
        res.end(metrics.render({writes,reads,engine}));return;
      }
      if(req.method==='GET'&&req.url==='/ready'){
        db.prepare('SELECT 1').get();
        respond(res,stopping||writes.size>=MAX_QUEUE?503:200,{ok:!stopping&&writes.size<MAX_QUEUE});return;
      }
      if(stopping)throw new HttpError(503,'shutting_down');
      const origin = req.headers.origin;
      if (origin) {
        if (origin !== allowedOrigin) throw new HttpError(403,'origin_denied');
        res.setHeader('access-control-allow-origin',origin);
        res.setHeader('vary','Origin');
        res.setHeader('access-control-allow-headers','authorization,content-type,idempotency-key');
        res.setHeader('access-control-allow-methods','GET,POST,OPTIONS');
      }
      if(req.method==='OPTIONS'){res.writeHead(204);res.end();return;}
      if(req.method==='GET' && req.url==='/health'){
        const schema=db.prepare('PRAGMA user_version').get().user_version;
        if(schema!==5||!loadCatalog(db))throw new HttpError(503,'not_ready');
        respond(res,200,{ok:true,api:1,schema});return;
      }
      const forwarded=req.headers['x-astral-client-ip'];
      const ip=trustProxy&&typeof forwarded==='string'&&isIP(forwarded)?forwarded:(req.socket.remoteAddress||'unknown'),now=Date.now();
      if(hardened&&(!consumeLimit(db,'global','all',600,now)||!consumeLimit(db,'ip',ip,120,now)))throw new HttpError(429,'rate_limited');
      if(rate.size>1024) for(const [key,value] of rate) if(now-value.start>60000) rate.delete(key);
      if(!rate.has(ip) && rate.size>=2048) throw new HttpError(429,'rate_limited');
      let entry=rate.get(ip);
      if(!entry || now-entry.start>60000){entry={start:now,count:0};rate.set(ip,entry);}
      if(++entry.count>(hardened?120:60)) throw new HttpError(429,'rate_limited');
      if(req.method==='GET' && req.url==='/v1/catalog'){
        respond(res,200,{ok:true,...publicCatalog(loadCatalog(db),now)});return;
      }
      if(req.method==='GET' && req.url==='/v1/live'){
        const row=authenticate(req);
        respond(res,200,{ok:true,player_id:row.id,revision:row.revision,catalog:publicCatalog(loadCatalog(db),now),live:readLive(db,row.id)});return;
      }
      if(req.method==='GET' && (req.url==='/v1/social'||req.url.startsWith('/v1/social?'))){
        const data=await enqueue(()=>{
          const row=authenticate(req);
          const query=new URL(req.url,'http://localhost').searchParams.get('q')||'';
          return {ok:true,player_id:row.id,revision:row.revision,social:socialView(db,row.id,Date.now(),query)};
        });
        respond(res,200,data);return;
      }
      if(req.method==='POST' && req.url==='/v1/session'){
        if(hardened&&!consumeLimit(db,'guest_create',ip,6,now))throw new HttpError(429,'rate_limited');
        const token=randomBytes(32).toString('hex'), id=randomUUID(), expires=now+SESSION_TTL;
        const created=await enqueue(async()=>{
          const next=await rpc(null,{op:'create'});
          if(!next.result.ok) throw new HttpError(500,'session_failed');
          transaction(db,()=>{
            db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,next.profile);
            db.prepare('INSERT INTO sessions(token_hash,player_id,expires) VALUES(?,?,?)').run(digest(token),id,expires);
          });
          return next.result;
        });
        respond(res,201,{...created,token,player_id:id,expires_at:expires,revision:0});return;
      }
      if(req.method==='POST' && (req.url.startsWith('/v1/account/') || req.url==='/v1/session/refresh')){
        if(identityRate.size>1024)for(const [key,value] of identityRate)if(now-value.start>60000)identityRate.delete(key);
        if(!identityRate.has(ip)&&identityRate.size>=2048)throw new HttpError(429,'rate_limited');
        let limit=identityRate.get(ip);
        if(!limit||now-limit.start>60000){limit={start:now,count:0};identityRate.set(ip,limit);}
        if(++limit.count>20)throw new HttpError(429,'rate_limited');
        const body=await readJson(req);
        if(hardened){
          if(!consumeLimit(db,'identity_ip',ip,20,now))throw new HttpError(429,'rate_limited');
          if(req.url!=='/v1/session/refresh'&&typeof body.username==='string'&&!consumeLimit(db,'identity_name',body.username.trim().toLowerCase().slice(0,32),12,now))throw new HttpError(429,'rate_limited');
        }
        const data=await enqueue(async()=>{
          if(req.url==='/v1/session/refresh')return {ok:true,...rotate(db,body.refresh_token)};
          if(req.url==='/v1/account/recovery-code'){
            const row=authenticate(req);
            const account=db.prepare('SELECT * FROM accounts WHERE player_id=?').get(row.id);
            if(!account||typeof body.password!=='string'||Buffer.byteLength(body.password)>256||!await verifyPassword(body.password,account.password_hash))throw new HttpError(401,'invalid_credentials');
            const code=recoveryCode();
            db.prepare('UPDATE accounts SET recovery_hash=? WHERE player_id=?').run(digest(code),row.id);
            return {ok:true,recovery_code:code};
          }
          if(!['/v1/account/register','/v1/account/link','/v1/account/login','/v1/account/recover'].includes(req.url))throw new HttpError(404,'not_found');
          const {username,password}=credentials(body);
          const account=db.prepare('SELECT * FROM accounts WHERE username=?').get(username);
          if(req.url==='/v1/account/login'){
            if(!await verifyPassword(password,account?.password_hash)||!account)throw new HttpError(401,'invalid_credentials');
            const row=db.prepare('SELECT * FROM players WHERE id=?').get(account.player_id);
            const next=await rpc(row.profile,{op:'profile'});
            if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
            const tokens=transaction(db,()=>issue(db,row.id));
            return {...next.result,...tokens,username,revision:row.revision};
          }
          if(req.url==='/v1/account/recover'){
            if(!account||!tokenFormat(body.recovery_code)||digest(body.recovery_code)!==account.recovery_hash)throw new HttpError(401,'invalid_credentials');
            const hash=await passwordHash(password),code=recoveryCode();
            const row=db.prepare('SELECT * FROM players WHERE id=?').get(account.player_id);
            const next=await rpc(row.profile,{op:'profile'});
            if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
            const tokens=transaction(db,()=>{
              db.prepare('UPDATE accounts SET password_hash=?,recovery_hash=? WHERE player_id=?').run(hash,digest(code),row.id);
              revokePlayer(db,row.id);
              return issue(db,row.id);
            });
            return {...next.result,...tokens,username,revision:row.revision,recovery_code:code};
          }
          if(account)throw new HttpError(409,'username_unavailable');
          const linking=req.url==='/v1/account/link';
          const row=linking?authenticate(req):null;
          if(row&&db.prepare('SELECT 1 FROM accounts WHERE player_id=?').get(row.id))throw new HttpError(409,'already_linked');
          const hash=await passwordHash(password),code=recoveryCode(),id=row?.id||randomUUID();
          const next=await rpc(row?.profile??null,{op:linking?'profile':'create'});
          if(!next.result.ok)throw new HttpError(500,'profile_unavailable');
          const tokens=transaction(db,()=>{
            if(!linking)db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,next.profile);
            db.prepare('INSERT INTO accounts(player_id,username,password_hash,recovery_hash) VALUES(?,?,?,?)').run(id,username,hash,digest(code));
            if(linking)revokePlayer(db,id);
            return issue(db,id);
          });
          return {...next.result,...tokens,username,revision:row?.revision??0,recovery_code:code};
        });
        respond(res,req.url==='/v1/account/register'?201:200,data);return;
      }
      if(req.method==='POST' && req.url==='/v1/logout'){
        await enqueue(()=>logout(db,authenticate(req)));
        respond(res,200,{ok:true});return;
      }
      if(req.method==='GET' && req.url==='/v1/profile'){
        const data=await reads.run(async()=>{
          const row=authenticate(req);
          const next=await rpc(row.profile,{op:'profile'});
          if(!next.result.ok) throw new HttpError(500,'profile_unavailable');
          return {...next.result,revision:row.revision,player_id:row.id};
        });
        respond(res,200,data);return;
      }
      if(req.method!=='POST' || req.url!=='/v1/action') throw new HttpError(404,'not_found');
      const actor=authenticate(req);
      if(hardened&&!consumeLimit(db,'player_action',actor.id,30,now))throw new HttpError(429,'rate_limited');
      const body=await readJson(req);
      const operation=actionInput(body);
      const key=String(req.headers['idempotency-key'] || '');
      if(!/^[A-Za-z0-9_-]{16,96}$/.test(key)) throw new HttpError(400,'idempotency_key_required');
      if(!Number.isSafeInteger(body.revision) || body.revision<0) throw new HttpError(400,'revision_required');
      const fingerprint=digest(JSON.stringify([body.revision,operation]));
      const data=await enqueue(async()=>{
        const row=authenticate(req);
        const receipt=db.prepare('SELECT fingerprint,response FROM receipts WHERE player_id=? AND key=?').get(row.id,key);
        if(receipt){
          if(receipt.fingerprint!==fingerprint) throw new HttpError(409,'idempotency_conflict');
          return {status:200,body:JSON.parse(receipt.response)};
        }
        if(row.revision!==body.revision) return {status:409,body:{ok:false,error:'revision_conflict',revision:row.revision}};
        if(db.prepare('SELECT count(*) AS n FROM receipts WHERE player_id=?').get(row.id).n>=MAX_RECEIPTS) throw new HttpError(409,'receipt_limit');
        const acceptedAt=Date.now(),catalog=loadCatalog(db),live=readLive(db,row.id);
        const social=socialOp(operation.op)?planSocial(db,row.id,operation,acceptedAt):null;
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
        const next=await rpc(row.profile,request);
        if(!next.result.ok) return {status:['save_failed','profile_unavailable'].includes(next.result.error)?500:400,body:next.result};
        if(operation.op==='banner_pull')live.pity[operation.banner]=next.result.result.banner_pity;
        countEvents(catalog,live,operation,next.result.result||{},acceptedAt);
        const response={...next.result,revision:row.revision+1,player_id:row.id,live};
        transaction(db,()=>{
          const updated=db.prepare('UPDATE players SET profile=?,revision=revision+1 WHERE id=? AND revision=?').run(next.profile,row.id,row.revision);
          if(updated.changes!==1) throw new HttpError(409,'revision_conflict');
          writeLive(db,row.id,live);
          if(social){social.commit(next);response.result=social.getResult(next);}
          updatePublic(db,row.id,next.result.profile);
          db.prepare('INSERT INTO receipts(player_id,key,fingerprint,response) VALUES(?,?,?,?)').run(row.id,key,fingerprint,JSON.stringify(response));
        });
        return {status:200,body:response};
      });
      respond(res,data.status,data.body);
    }catch(err){
      if(!res.headersSent&&(err.status===429||err.status===503))res.setHeader('retry-after',err.status===429?'60':'2');
      if(structuredLogs&&!(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError))console.error(JSON.stringify({event:'internal_error',request_id:requestId,category:'unexpected'}));
      if(!res.headersSent && !res.destroyed) respond(res,(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError)?err.status:500,{ok:false,error:(err instanceof HttpError||err instanceof IdentityError||err instanceof SocialError||err instanceof CapacityError)?err.message:'internal_error'});
    }
  });
  server.requestTimeout=20000;
  server.headersTimeout=10000;
  server.maxRequestsPerSocket=100;
  server.keepAliveTimeout=5000;
  server.on('close',()=>{stopping=true;writes.close();reads.close();Promise.all([writes.idle(),reads.idle()]).then(()=>{engine.close();return engine.idle();}).then(()=>db.close()).catch(()=>{if(structuredLogs)console.error(JSON.stringify({event:'shutdown_error'}));});});
  server.beginShutdown=()=>{stopping=true;};
  return server;
}
if(process.argv[1] && resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  process.umask(0o077);
  const server=await makeServer();
  const host=process.env.HOST || '127.0.0.1',port=Number(process.env.PORT || 8787);
  server.listen(port,host,()=>console.log('Astral API listening on '+host+':'+port));
  for(const signal of ['SIGTERM','SIGINT'])process.once(signal,()=>{server.beginShutdown();server.close();server.closeIdleConnections();});
}
