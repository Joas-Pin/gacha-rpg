import { Worker,MessageChannel,receiveMessageOnPort } from 'node:worker_threads';
import { digest } from '../store.mjs';
import { CapacityError } from '../operations.mjs';
const delay=ms=>new Promise(r=>setTimeout(r,ms));
// Compatibility adapter for the existing synchronous domain rules. The
// PostgreSQL socket is owned by a private child process, not shared across
// requests. Short SQL round trips block this replica's event loop; a bounded
// local gate and async try-lock polling prevent overlapping transactions.
// A full async repository is a subsequent performance optimization.
export class PostgresRepository {
 constructor(){
  const {port1,port2}=new MessageChannel();
  this.port=port1;this.signal=new SharedArrayBuffer(4);this.flag=new Int32Array(this.signal);
  this.worker=new Worker(new URL('./bridge_worker.mjs',import.meta.url),{workerData:{port:port2,signal:this.signal},transferList:[port2]});
  this.worker.on('error',()=>{process.exit(1);});
  this.worker.on('exit',()=>{if(!this.closed)process.exit(1);});
  this.query('SELECT 1');
 }
 call(request){
  if(this.closed)throw Error('repository_closed');
  Atomics.store(this.flag,0,0);this.port.postMessage(request);
  if(Atomics.wait(this.flag,0,0,12000)==='timed-out')process.exit(1);
  let message=receiveMessageOnPort(this.port);
  // Notification is sent after postMessage; tolerate brief delivery latency.
  for(let i=0;!message&&i<100;i++){Atomics.wait(this.flag,0,1,1);message=receiveMessageOnPort(this.port);}
  if(!message||message.message.fatal)process.exit(1);
  const result=message.message;
  if(!result.ok){const e=new Error('repository_failure');e.code=result.sqlstate;throw e;}
  return result.value;
 }
 query(sql,args=[]){return this.call({kind:'query',sql,args});}
 prepare(statement){
  let sql=statement==='PRAGMA user_version'?'SELECT 6 AS user_version':statement;
  // Explicit portability adaptations of the existing finite SQL vocabulary.
  sql=sql.replaceAll('rowid','receipt_order').replace('instr(lower(p.nickname),lower(?))','strpos(lower(p.nickname),lower(?::text))')
   .replace('WHERE nickname=? AND player_id<>?','WHERE lower(nickname)=lower(?::text) AND player_id<>?')
   .replace('FROM guilds WHERE name=?','FROM guilds WHERE lower(name)=lower(?::text)');
  // Preserve the old rowid result alias used by the receipt helper.
  sql=sql.replace('SELECT receipt_order,key,fingerprint','SELECT receipt_order AS rowid,key,fingerprint');
  sql=sql.replaceAll('?','%s');
  return {get:(...args)=>this.query(sql,args).rows[0],all:(...args)=>this.query(sql,args).rows,run:(...args)=>this.query(sql,args)};
 }
 exec(sql){return this.query(sql==='BEGIN IMMEDIATE'?'BEGIN':sql);}
 limit(scope,subject,limit){
  try{return this.call({kind:'limit',scope,subject:digest(String(subject)),limit});}
  catch{throw new CapacityError('rate_service_unavailable');}
 }
 pingCache(){try{return this.call({kind:'ping'});}catch{return false;}}
 async callAsync(request){
  if(this.closed)throw Error('repository_closed');
  Atomics.store(this.flag,0,0);this.port.postMessage(request);
  const deadline=Date.now()+12000;
  const wait=Atomics.waitAsync(this.flag,0,0,12000);
  if((wait.async?await wait.value:wait.value)==='timed-out')process.exit(1);
  let message;
  while(!(message=receiveMessageOnPort(this.port))){
   if(Date.now()>=deadline)process.exit(1);
   await delay(1);
  }
  if(message.message.fatal)process.exit(1);
  const result=message.message;
  if(!result.ok){const e=new Error('repository_failure');e.code=result.sqlstate;throw e;}
  return result.value;
 }
 async exclusive(fn){
  const deadline=Date.now()+8000;
  while(!(await this.callAsync({kind:'query',sql:'SELECT pg_try_advisory_lock(87234001) AS locked',args:[]})).rows[0].locked){
   if(Date.now()>=deadline)throw new CapacityError('authority_busy');
   await delay(75);
  }
  try{return await fn();}
  finally{
   try{if(!this.query('SELECT pg_advisory_unlock(87234001) AS unlocked').rows[0].unlocked)process.exit(1);}
   catch{process.exit(1);}
  }
 }
 close(){
  if(this.closed)return;
  try{this.call({kind:'close'});}
  finally{this.closed=true;this.port.close();void this.worker.terminate();}
 }
}
