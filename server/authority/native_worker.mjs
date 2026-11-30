import {workerData} from 'node:worker_threads';
import {createRequire} from 'node:module';
const require=createRequire('/opt/astral-native/package.json');
const {Pool,types}=require('pg');
const {createClient}=require('redis');
types.setTypeParser(20,v=>{const n=Number(v);if(!Number.isSafeInteger(n))throw Error('integer_out_of_range');return n;});
const {port,signal}=workerData,flag=new Int32Array(signal);
const pool=new Pool({max:2,connectionTimeoutMillis:3000,idleTimeoutMillis:30000,statement_timeout:5000,lock_timeout:3000,options:'-c search_path=astral_data,public'});
let pinned=null,cache=null;
pool.on('error',()=>{}); // idle socket failure; pool removes it
const LIMIT=`
local t=redis.call('TIME')
local minute=math.floor(tonumber(t[1])/60)
local key=KEYS[1]..':'..minute
local n=tonumber(redis.call('GET',key) or '0')
if n>=tonumber(ARGV[1]) then return 0 end
redis.call('INCR',key)
redis.call('EXPIRE',key,120)
return 1
`;
async function redisClient(){
 if(cache?.isReady)return cache;
 if(cache?.isOpen)await cache.disconnect().catch(()=>{});
 cache=createClient({socket:{host:process.env.REDIS_HOST||'redis',port:6379,connectTimeout:2000,reconnectStrategy:false},password:process.env.REDIS_PASSWORD,disableOfflineQueue:true});
 cache.on('error',()=>{});
 await cache.connect();return cache;
}
async function query(sql,args=[]){
 const result=await (pinned||pool).query(sql,args);
 return {rows:result.rows,changes:Math.max(0,result.rowCount||0)};
}
let initialized=false;
async function handle(req){
 if(!initialized){
  if((await query('SELECT current_database() AS name')).rows[0].name!=='astral_authority')throw Error('authority_database_required');
  if(!(await query('SELECT 1 FROM astral_authority.control WHERE singleton=1')).rows.length)throw Error('authority_not_activated');
  if(!(await query('SELECT 1 FROM astral_authority.ops_version WHERE singleton=1 AND version=2')).rows.length)throw Error('authority_upgrade_required');
  initialized=true;
 }
 switch(req.kind){
 case 'pin':
  if(pinned)throw Error('already_pinned');
  pinned=await pool.connect();
  // If a locked connection drops, fail closed: never reconnect mid-operation.
  pinned.on('error',pinnedFailure);
  return true;
 case 'unpin':
  if(!pinned)throw Error('not_pinned');
  pinned.removeListener('error',pinnedFailure);pinned.release();pinned=null;return true;
 case 'query':return query(req.sql,req.args);
 case 'ping':return await (await redisClient()).ping()==='PONG';
 case 'limit':return Number(await (await redisClient()).eval(LIMIT,{keys:['astral:api:'+req.scope+':'+req.subject],arguments:[String(req.limit)]}))===1;
 case 'close':
  if(pinned){pinned.removeListener('error',pinnedFailure);pinned.release(true);pinned=null;}
  if(cache?.isOpen)await cache.disconnect().catch(()=>{});
  await pool.end();return true;
 default:throw Error('invalid_operation');
 }
}
function pinnedFailure(){process.exit(1);}
let busy=false;
port.on('message',async req=>{
 if(busy)process.exit(1);
 busy=true;
 let result;
 try{result={ok:true,value:await handle(req)};}
 catch(err){result={ok:false,sqlstate:/^[0-9A-Z]{5}$/.test(err.code||'')?err.code:null};if(!initialized)result.fatal=true;}
 busy=false;port.postMessage(result);Atomics.store(flag,0,1);Atomics.notify(flag,0);
});
