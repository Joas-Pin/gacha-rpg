import { createServer } from 'node:http';
import { randomBytes, randomInt, createHash } from 'node:crypto';
import { mkdir, stat } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const exec = promisify(execFile);
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const MAX_BODY = 8192;
const MAX_QUEUE = 16;
const actions = new Set(['summon','upgrade','formation','battle']);

class HttpError extends Error {
  constructor(status, code) { super(code); this.status = status; }
}

async function readJson(req) {
  if (!String(req.headers['content-type'] || '').startsWith('application/json')) {
    throw new HttpError(415, 'json_required');
  }
  const chunks = [];
  let total = 0;
  for await (const chunk of req) {
    total += chunk.length;
    if (total > MAX_BODY) throw new HttpError(413, 'body_too_large');
    chunks.push(chunk);
  }
  try {
    const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (!body || typeof body !== 'object' || Array.isArray(body)) throw Error();
    return body;
  } catch { throw new HttpError(400, 'invalid_json'); }
}

export async function makeServer({ dataDir = process.env.DATA_DIR || resolve(root, 'server-data'), godot = process.env.GODOT_BIN || 'godot', allowedOrigin = process.env.ALLOWED_ORIGIN || '' } = {}) {
  dataDir = resolve(dataDir);
  await mkdir(dataDir, { recursive: true, mode: 0o700 });
  let queue = Promise.resolve();
  let pending = 0;
  const rate = new Map();
  const hashPath = token => resolve(dataDir, createHash('sha256').update(token).digest('hex') + '.cfg');

  async function rpc(path, request) {
    const encoded = Buffer.from(JSON.stringify(request)).toString('base64');
    const { stdout } = await exec(godot, ['--headless','--path',resolve(root,'game'),'--script','res://server/engine_rpc.gd','--',path,encoded], { timeout: 15000, maxBuffer: 2*1024*1024 });
    const line = stdout.split(/\r?\n/).findLast(s => s.startsWith('RPC_RESULT:'));
    if (!line) throw new Error('missing_rpc_result');
    return JSON.parse(line.slice(11));
  }
  function enqueue(fn) {
    if (pending >= MAX_QUEUE) throw new HttpError(503, 'busy');
    pending++;
    const run = queue.then(fn);
    queue = run.catch(() => {});
    return run.finally(() => pending--);
  }
  function respond(res, status, body) {
    res.writeHead(status, {'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff'});
    res.end(JSON.stringify(body));
  }

  const server = createServer(async (req,res) => {
    try {
      const origin = req.headers.origin;
      if (origin) {
        if (origin !== allowedOrigin) throw new HttpError(403,'origin_denied');
        res.setHeader('access-control-allow-origin', origin);
        res.setHeader('vary','Origin');
        res.setHeader('access-control-allow-headers','authorization,content-type');
        res.setHeader('access-control-allow-methods','GET,POST,OPTIONS');
      }
      if (req.method === 'OPTIONS') { res.writeHead(204); res.end(); return; }
      if (req.method === 'GET' && req.url === '/health') { respond(res,200,{ok:true}); return; }
      const ip = req.socket.remoteAddress || 'unknown';
      const now = Date.now();
      if (rate.size > 1024) {
        for (const [key,value] of rate) if (now-value.start > 60000) rate.delete(key);
      }
      if (!rate.has(ip) && rate.size >= 2048) throw new HttpError(429,'rate_limited');
      let entry = rate.get(ip);
      if (!entry || now-entry.start > 60000) { entry = {start:now,count:0}; rate.set(ip,entry); }
      if (++entry.count > 60) throw new HttpError(429,'rate_limited');

      if (req.method === 'POST' && req.url === '/v1/session') {
        const token = randomBytes(32).toString('hex');
        const result = await enqueue(() => rpc(hashPath(token), {op:'create'}));
        if (!result.ok) throw new HttpError(500,'session_failed');
        respond(res,201,{...result,token}); return;
      }
      const match = /^Bearer ([a-f0-9]{64})$/.exec(String(req.headers.authorization || ''));
      if (!match) throw new HttpError(401,'unauthorized');
      const path = hashPath(match[1]);
      let operation;
      if (req.method === 'GET' && req.url === '/v1/profile') operation = {op:'profile'};
      else if (req.method === 'POST' && req.url === '/v1/action') {
        const body = await readJson(req);
        if (!actions.has(body.op)) throw new HttpError(400,'unknown_action');
        // Never accept client balance, outcome, or seed. Only explicit input fields cross the boundary.
        operation = {op:body.op,id:body.id,kind:body.kind,ids:body.ids,stage:body.stage,seed:randomInt(1,2147483647)};
      } else throw new HttpError(404,'not_found');
      const result = await enqueue(async () => {
        try { if (!(await stat(path)).isFile()) throw Error(); }
        catch { throw new HttpError(401,'unauthorized'); }
        return rpc(path,operation);
      });
      respond(res, result.ok ? 200 : ['save_failed','profile_unavailable'].includes(result.error) ? 500 : 400, result);
    } catch (err) {
      if (!res.headersSent && !res.destroyed) respond(res, err instanceof HttpError ? err.status : 500, {ok:false,error:err instanceof HttpError ? err.message : 'internal_error'});
    }
  });
  server.requestTimeout = 20000;
  server.headersTimeout = 10000;
  return server;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const server = await makeServer();
  const host = process.env.HOST || '127.0.0.1';
  const port = Number(process.env.PORT || 8787);
  server.listen(port,host,() => console.log('Astral prototype API listening on '+host+':'+port));
}
