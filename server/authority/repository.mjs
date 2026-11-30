import { AsyncLocalStorage } from 'node:async_hooks';
import { createRequire } from 'node:module';
import { digest } from '../store.mjs';
import { CapacityError,boundedInt } from '../operations.mjs';
import {CircuitBreaker} from '../resilience.mjs';
import {tracer} from '../telemetry.mjs';
const delay=ms=>new Promise(r=>setTimeout(r,ms));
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
// Lazy imports preserve the dependency-free local SQLite build.
export class PostgresRepository {
 isAsync=true;
 context=new AsyncLocalStorage();
 constructor({pool,createClient}){
  this.pool=pool;this.createClient=createClient;this.cache=null;this.connecting=null;
  this.pgCircuit=new CircuitBreaker();this.redisCircuit=new CircuitBreaker();
  this.discarded=0;
  this.pool.on('error',()=>{}); // pool discards idle broken sockets
 }
 static async open(){
  const require=createRequire('/opt/astral-native/package.json');
  const {Pool,types}=require('pg'),{createClient}=require('redis');
  types.setTypeParser(20,v=>{const n=Number(v);if(!Number.isSafeInteger(n))throw Error('integer_out_of_range');return n;});
  const db=new PostgresRepository({pool:new Pool({max:boundedInt(process.env.ASTRAL_PG_POOL,4,2,8),connectionTimeoutMillis:3000,idleTimeoutMillis:30000,statement_timeout:5000,lock_timeout:3000,options:'-c search_path=astral_data,public'}),createClient});
  try{
   if((await db.query('SELECT current_database() AS name')).rows[0].name!=='astral_authority')throw Error('authority_database_required');
   if(!(await db.query('SELECT 1 FROM astral_authority.control WHERE singleton=1')).rows.length)throw Error('authority_not_activated');
   if(!(await db.query('SELECT 1 FROM astral_authority.ops_version WHERE singleton=1 AND version=2')).rows.length)throw Error('authority_upgrade_required');
   return db;
  }catch(err){await db.close();throw err;}
 }
 async query(sql,args=[]){
  if(this.closed)throw Error('repository_closed');
  const scope=this.context.getStore();
  if(scope&&(!scope.active||scope.broken))throw Error('authority_session_lost');
  const result=await tracer.span('postgres.query',async()=>{
   if(scope)return scope.client.query(sql,args); // never gate or retry an active transaction
   try{return await this.pgCircuit.run(()=>this.pool.query(sql,args));}
   catch{throw new CapacityError('authority_database_unavailable');}
  });
  return {rows:result.rows,changes:Math.max(0,result.rowCount||0)};
 }
 queryAsync(sql,args=[]){return this.query(sql,args);}
 prepare(statement){
  let sql=statement==='PRAGMA user_version'?'SELECT 6 AS user_version':statement;
  sql=sql.replaceAll('rowid','receipt_order').replace('instr(lower(p.nickname),lower(?))','strpos(lower(p.nickname),lower(?::text))')
   .replace('WHERE nickname=? AND player_id<>?','WHERE lower(nickname)=lower(?::text) AND player_id<>?')
   .replace('FROM guilds WHERE name=?','FROM guilds WHERE lower(name)=lower(?::text)');
  sql=sql.replace('SELECT receipt_order,key,fingerprint','SELECT receipt_order AS rowid,key,fingerprint');
  let index=0;sql=sql.replace(/\?/g,()=>'$'+(++index));
  return {get:async(...args)=>(await this.query(sql,args)).rows[0],all:async(...args)=>(await this.query(sql,args)).rows,run:(...args)=>this.query(sql,args)};
 }
 exec(sql){
  if(!this.context.getStore()?.active)throw Error('transaction_requires_session');
  return this.query(sql==='BEGIN IMMEDIATE'?'BEGIN':sql);
 }
 invalidate(){const scope=this.context.getStore();if(scope)scope.broken=true;}
 async withSession(fn){
  if(this.closed||this.context.getStore())throw Error('invalid_authority_session');
  let client;
  try{client=await tracer.span('postgres.acquire',()=>this.pgCircuit.run(()=>this.pool.connect()));}catch{throw new CapacityError('authority_pool_unavailable');}
  const scope={client,active:true,broken:false};
  const failed=()=>{scope.broken=true;};
  client.on('error',failed);
  try{return await this.context.run(scope,fn);}
  finally{
   scope.active=false;
   // Never return a connection with an open transaction or advisory lock.
   // A broken or uncertain session is discarded rather than reconnected.
   if(!scope.broken){
    try{await client.query('ROLLBACK');await client.query('SELECT pg_advisory_unlock_all()');}
    catch{scope.broken=true;}
   }
   client.removeListener('error',failed);if(scope.broken)this.discarded++;client.release(scope.broken);
  }
 }
 async waitForLock(sql,args=[]){
  const scope=this.context.getStore();
  if(!scope?.active)throw Error('authority_session_required');
  while(!(await this.query(sql,args)).rows[0].locked){
   if(Date.now()>=scope.deadline)throw new CapacityError('authority_busy');
   await delay(75);
  }
 }
 async lockPlayer(player){
  const scope=this.context.getStore();
  if(!scope?.shared||scope.readOnly||scope.player!==undefined||typeof player!=='string')throw Error('invalid_player_lock');
  await this.waitForLock('SELECT pg_try_advisory_lock(87236,hashtext($1)) AS locked',[player]);
  scope.player=player;
 }
 async exclusive(fn,{player=null,readOnly=false,shared=false}={}){
  if(readOnly&&player!==null)throw Error('invalid_lock_mode');
  return this.withSession(async()=>{
   const scope=this.context.getStore();
   scope.deadline=Date.now()+8000;
   scope.shared=shared||player!==null||readOnly;scope.readOnly=readOnly;
   await this.waitForLock('SELECT '+(scope.shared?'pg_try_advisory_lock_shared':'pg_try_advisory_lock')+'(87234001) AS locked');
   if(player!==null)await this.lockPlayer(player);
   if(readOnly)await this.exec('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
   const value=await fn();
   if(readOnly)await this.exec('COMMIT');
   return value;
  });
 }
 async redisClient(){
  if(this.closed)throw Error('repository_closed');
  if(this.cache?.isReady)return this.cache;
  if(this.connecting)return this.connecting;
  this.connecting=(async()=>{
   if(this.cache?.isOpen)await this.cache.disconnect().catch(()=>{});
   const cache=this.createClient({socket:{host:process.env.REDIS_HOST||'redis',port:6379,connectTimeout:2000,reconnectStrategy:false},password:process.env.REDIS_PASSWORD,disableOfflineQueue:true});
   this.cache=cache;cache.on('error',()=>{});
   await cache.connect();return cache;
  })();
  try{return await this.connecting;}finally{this.connecting=null;}
 }
 async cacheCall(fn){
  return tracer.span('redis.command',()=>this.redisCircuit.run(async()=>{
  const cache=await this.redisClient();let timer;
  try{return await Promise.race([fn(cache),new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('redis_timeout')),2500);})]);}
  catch(err){if(cache.isOpen)await cache.disconnect().catch(()=>{});throw err;}
  finally{clearTimeout(timer);}
  }));
 }
 async limit(scope,subject,limit){
  try{return Number(await this.cacheCall(cache=>cache.eval(LIMIT,{keys:['astral:api:'+scope+':'+digest(String(subject))],arguments:[String(limit)]})))===1;}
  catch{throw new CapacityError('rate_service_unavailable');}
 }
 async pingCacheAsync(){try{return await this.cacheCall(cache=>cache.ping())==='PONG';}catch{return false;}}
 metrics(){
  return {pool:{total:this.pool.totalCount,idle:this.pool.idleCount,waiting:this.pool.waitingCount,max:this.pool.options.max,discarded:this.discarded},circuits:{postgres:this.pgCircuit.snapshot(),redis:this.redisCircuit.snapshot()}};
 }
 close(){
  if(this.closing)return this.closing;
  this.closed=true;
  this.closing=(async()=>{
   if(this.connecting)await this.connecting.catch(()=>{});
   if(this.cache?.isOpen)await this.cache.disconnect().catch(()=>{});
   await this.pool.end();
  })();return this.closing;
 }
}
