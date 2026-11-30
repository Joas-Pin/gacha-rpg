import { createServer } from 'node:http';
import { randomBytes, randomInt, randomUUID } from 'node:crypto';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { resolve, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { digest, openStore, transaction, SESSION_TTL } from './store.mjs';

const exec = promisify(execFile);
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const MAX_BODY = 8192;
const MAX_QUEUE = 16;
const MAX_RECEIPTS = 2048;
const actions = new Set(['summon','upgrade','formation','battle']);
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
  if (!actions.has(body.op)) throw new HttpError(400,'unknown_action');
  // Explicit allowlist, stable property order; never trust outcomes, balances or seeds.
  switch(body.op) {
    case 'summon': return {op:'summon'};
    case 'upgrade': return {op:'upgrade',id:body.id,kind:body.kind};
    case 'formation': return {op:'formation',ids:body.ids};
    case 'battle': return {op:'battle',stage:body.stage};
  }
}
export async function makeServer({ dataDir = process.env.DATA_DIR || resolve(root,'server-data'), godot = process.env.GODOT_BIN || 'godot', allowedOrigin = process.env.ALLOWED_ORIGIN || '', gameDir = resolve(root,'game'), catalogPath = resolve(root,'server/catalog.json') } = {}) {
  dataDir = resolve(dataDir);
  await mkdir(dataDir,{recursive:true,mode:0o700});
  const catalog = JSON.parse(await readFile(catalogPath,'utf8'));
  if (!Number.isInteger(catalog.version) || !Array.isArray(catalog.banners) || !Array.isArray(catalog.events)) throw new Error('invalid_catalog');
  const db = openStore(join(dataDir,'astral.sqlite'));
  let queue = Promise.resolve(); let pending = 0;
  const rate = new Map();
  async function rpc(profile, request) {
    const dir = await mkdtemp(join(dataDir,'rpc-'));
    try {
      const path = join(dir,'profile.cfg');
      if (profile !== null) await writeFile(path,profile,{mode:0o600});
      const encoded = Buffer.from(JSON.stringify(request)).toString('base64');
      const {stdout,stderr} = await exec(godot,['--headless','--path',gameDir,'--script','res://server/engine_rpc.gd','--',path,encoded],{timeout:15000,maxBuffer:2*1024*1024});
      if (/SCRIPT ERROR|Parse Error|ERROR:/.test(stdout+'\n'+stderr)) throw new Error('engine_failed');
      const line = stdout.split(/\r?\n/).findLast(s=>s.startsWith('RPC_RESULT:'));
      if (!line) throw new Error('missing_rpc_result');
      const result = JSON.parse(line.slice(11));
      return {result,profile:result.ok && request.op !== 'profile' ? await readFile(path,'utf8') : profile};
    } finally { await rm(dir,{recursive:true,force:true}); }
  }
  function enqueue(fn) {
    if (pending >= MAX_QUEUE) throw new HttpError(503,'busy');
    pending++;
    const run = queue.then(fn);
    queue = run.catch(()=>{});
    return run.finally(()=>pending--);
  }
  function respond(res,status,body) {
    res.writeHead(status,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff'});
    res.end(JSON.stringify(body));
  }
  function authenticate(req) {
    const match = /^Bearer ([a-f0-9]{64})$/.exec(String(req.headers.authorization || ''));
    if (!match) throw new HttpError(401,'unauthorized');
    const tokenHash = digest(match[1]);
    const row = db.prepare('SELECT p.* FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=? AND s.expires>?').get(tokenHash,Date.now());
    if (!row) throw new HttpError(401,'unauthorized');
    return {...row,tokenHash};
  }
  const server = createServer(async(req,res)=>{
    try {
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
        db.prepare('SELECT 1').get();respond(res,200,{ok:true,api:1,schema:1});return;
      }
      const ip=req.socket.remoteAddress || 'unknown', now=Date.now();
      if(rate.size>1024) for(const [key,value] of rate) if(now-value.start>60000) rate.delete(key);
      if(!rate.has(ip) && rate.size>=2048) throw new HttpError(429,'rate_limited');
      let entry=rate.get(ip);
      if(!entry || now-entry.start>60000){entry={start:now,count:0};rate.set(ip,entry);}
      if(++entry.count>60) throw new HttpError(429,'rate_limited');
      if(req.method==='GET' && req.url==='/v1/catalog'){
        const events=catalog.events.filter(e=>Number.isFinite(Date.parse(e.starts_at)) && Number.isFinite(Date.parse(e.ends_at)) && Date.parse(e.starts_at)<=now && now<Date.parse(e.ends_at));
        respond(res,200,{ok:true,version:catalog.version,banners:catalog.banners,events});return;
      }
      if(req.method==='POST' && req.url==='/v1/session'){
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
      if(req.method==='POST' && req.url==='/v1/logout'){
        const row=authenticate(req);
        db.prepare('DELETE FROM sessions WHERE token_hash=?').run(row.tokenHash);
        respond(res,200,{ok:true});return;
      }
      if(req.method==='GET' && req.url==='/v1/profile'){
        const data=await enqueue(async()=>{
          const row=authenticate(req);
          const next=await rpc(row.profile,{op:'profile'});
          if(!next.result.ok) throw new HttpError(500,'profile_unavailable');
          return {...next.result,revision:row.revision,player_id:row.id};
        });
        respond(res,200,data);return;
      }
      if(req.method!=='POST' || req.url!=='/v1/action') throw new HttpError(404,'not_found');
      authenticate(req);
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
        const next=await rpc(row.profile,{...operation,seed:randomInt(1,2147483647)});
        if(!next.result.ok) return {status:['save_failed','profile_unavailable'].includes(next.result.error)?500:400,body:next.result};
        const response={...next.result,revision:row.revision+1,player_id:row.id};
        transaction(db,()=>{
          const updated=db.prepare('UPDATE players SET profile=?,revision=revision+1 WHERE id=? AND revision=?').run(next.profile,row.id,row.revision);
          if(updated.changes!==1) throw new HttpError(409,'revision_conflict');
          db.prepare('INSERT INTO receipts(player_id,key,fingerprint,response) VALUES(?,?,?,?)').run(row.id,key,fingerprint,JSON.stringify(response));
        });
        return {status:200,body:response};
      });
      respond(res,data.status,data.body);
    }catch(err){
      if(!res.headersSent && !res.destroyed) respond(res,err instanceof HttpError?err.status:500,{ok:false,error:err instanceof HttpError?err.message:'internal_error'});
    }
  });
  server.requestTimeout=20000;
  server.headersTimeout=10000;
  server.on('close',()=>db.close());
  return server;
}
if(process.argv[1] && resolve(process.argv[1])===fileURLToPath(import.meta.url)){
  process.umask(0o077);
  const server=await makeServer();
  const host=process.env.HOST || '127.0.0.1',port=Number(process.env.PORT || 8787);
  server.listen(port,host,()=>console.log('Astral development API listening on '+host+':'+port));
}
