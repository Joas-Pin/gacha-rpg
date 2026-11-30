import { AsyncResource } from 'node:async_hooks';
import {routeLabel} from './telemetry.mjs';
import { digest,transaction } from './store.mjs';
export class CapacityError extends Error {
 constructor(code,status=503){super(code);this.status=status;}
}
// Queue bound includes active tasks. Deadlines expire before execution, not
// during a mutation, so an expired waiting job can never commit later.
export class BoundedQueue {
 constructor({workers=1,capacity=16,waitMs=10000}={}){
  this.workers=workers;this.capacity=capacity;this.waitMs=waitMs;
  this.active=0;this.waiting=[];this.closed=false;
 }
 get size(){return this.active+this.waiting.length;}
 run(fn){
  if(this.closed||this.size>=this.capacity)return Promise.reject(new CapacityError('busy'));
  return new Promise((resolve,reject)=>{
   // Preserve the submitting request's pinned database session when draining.
   const job={fn:AsyncResource.bind(fn),resolve,reject,timer:null};
   job.timer=setTimeout(()=>{
    const i=this.waiting.indexOf(job);
    if(i>=0){this.waiting.splice(i,1);reject(new CapacityError('queue_timeout'));}
   },this.waitMs);
   this.waiting.push(job);this.drain();
  });
 }
 drain(){
  while(!this.closed&&this.active<this.workers&&this.waiting.length){
   const job=this.waiting.shift();clearTimeout(job.timer);this.active++;
   Promise.resolve().then(job.fn).then(job.resolve,job.reject).finally(()=>{this.active--;this.drain();});
  }
 }
 close(){
  this.closed=true;
  for(const job of this.waiting.splice(0)){clearTimeout(job.timer);job.reject(new CapacityError('shutting_down'));}
 }
 async idle(){while(this.active)await new Promise(r=>setTimeout(r,20));}
}
export function boundedInt(value,fallback,min,max){
 if(value===undefined||value==='')return fallback;
 const n=Number(value);if(!Number.isInteger(n)||n<min||n>max)throw Error('invalid_runtime_limit');return n;
}
// Persistent fixed UTC-minute limits. Hash subjects; never store raw IPs,
// account names or bearer tokens. Per-subject and global limits are separate.
export function consumeLimit(db,scope,subject,limit,now=Date.now()){
 const window=Math.floor(now/60000);
 const key=digest(String(subject));
 return transaction(db,()=>{
  db.prepare('DELETE FROM rate_windows WHERE window<?').run(window-2);
  const row=db.prepare('SELECT window,hits FROM rate_windows WHERE scope=? AND subject=?').get(scope,key);
  if(row&&row.window>=window&&row.hits>=limit)return false;
  // Hard cap on tracked subjects for bounded storage under address churn.
  if(!row&&db.prepare('SELECT count(*) AS n FROM rate_windows').get().n>=20000)return false;
  db.prepare('INSERT INTO rate_windows VALUES(?,?,?,1) ON CONFLICT(scope,subject) DO UPDATE SET hits=CASE WHEN window>=excluded.window THEN hits+1 ELSE 1 END,window=max(window,excluded.window)').run(scope,key,window);
  return true;
 });
}
export function createMetrics({log=false}={}){
 const counts=new Map();let duration=0,total=0,rpc=0,rpcFailed=0,rpcSeconds=0,parallelActive=0,parallelTotal=0;
 const buckets=[0.05,0.1,0.25,0.5,1,2,5,10,30],hist=buckets.map(()=>0);
 let apiTotal=0,apiSeconds=0,good=0,bad=0,aborted=0;
 return {
  observe(req,status,start,id){
   const path=routeLabel(req.url),method=['GET','POST','OPTIONS'].includes(req.method)?req.method:'OTHER';
   const seconds=(performance.now()-start)/1000;
   const labels='method="'+method+'",route="'+path+'",status="'+status+'"';
   counts.set(labels,(counts.get(labels)||0)+1);total++;duration+=seconds;
   if(path.startsWith('/v1/')&&method!=='OPTIONS'){
    apiTotal++;apiSeconds+=seconds;for(let i=0;i<buckets.length;i++)if(seconds<=buckets[i])hist[i]++;
    if(status===429||status===499||status>=500)bad++;else good++;
    if(status===499)aborted++;
   }
   if(log)console.log(JSON.stringify({event:'http',request_id:id,method,route:path,status,duration_ms:Math.round(seconds*1000)}));
  },
  parallel(delta){parallelActive+=delta;if(delta>0)parallelTotal++;},
  engine(seconds,failed){rpc++;rpcSeconds+=seconds;if(failed)rpcFailed++;},
  render(queues,{repository,trace}={}){
   const extra=[];
   if(repository){
    const {pool,circuits}=repository;
    extra.push('# TYPE astral_pg_pool_connections gauge','# TYPE astral_pg_pool_discarded_total counter','# TYPE astral_dependency_circuit_state gauge','# TYPE astral_dependency_circuit_rejected_total counter','# TYPE astral_dependency_circuit_opened_total counter');
    for(const key of ['total','idle','waiting','max'])extra.push('astral_pg_pool_connections{state="'+key+'"} '+pool[key]);
    extra.push('astral_pg_pool_discarded_total '+pool.discarded);
    for(const [name,c] of Object.entries(circuits))extra.push('astral_dependency_circuit_state{dependency="'+name+'"} '+c.state,'astral_dependency_circuit_rejected_total{dependency="'+name+'"} '+c.rejected,'astral_dependency_circuit_opened_total{dependency="'+name+'"} '+c.opened);
   }
   if(trace)extra.push('# TYPE astral_trace_queue_size gauge','# TYPE astral_trace_dropped_total counter','# TYPE astral_trace_exported_total counter','# TYPE astral_trace_export_errors_total counter','astral_trace_queue_size '+trace.queued,'astral_trace_dropped_total '+trace.dropped,'astral_trace_exported_total '+trace.exported,'astral_trace_export_errors_total '+trace.failed);
   return ['# TYPE astral_http_requests_total counter',...Array.from(counts,([labels,n])=>'astral_http_requests_total{'+labels+'} '+n),
    '# TYPE astral_api_request_duration_seconds histogram',...buckets.map((b,i)=>'astral_api_request_duration_seconds_bucket{le="'+b+'"} '+hist[i]),'astral_api_request_duration_seconds_bucket{le="+Inf"} '+apiTotal,'astral_api_request_duration_seconds_count '+apiTotal,'astral_api_request_duration_seconds_sum '+apiSeconds,
    '# TYPE astral_api_aborted_total counter','# TYPE astral_api_sli_requests_total counter','astral_api_sli_requests_total{outcome="good"} '+good,'astral_api_sli_requests_total{outcome="bad"} '+bad,'astral_api_aborted_total '+aborted,...extra,
    '# TYPE astral_http_duration_seconds summary','astral_http_duration_seconds_sum '+duration,'astral_http_duration_seconds_count '+total,
    '# TYPE astral_engine_calls_total counter','astral_engine_calls_total '+rpc,'astral_engine_failures_total '+rpcFailed,'astral_engine_duration_seconds_sum '+rpcSeconds,
    '# TYPE astral_queue_depth gauge',...Object.entries(queues).map(([name,q])=>'astral_queue_depth{queue="'+name+'"} '+q.size),
    '# TYPE astral_parallel_battles_active gauge','astral_parallel_battles_active '+parallelActive,
    '# TYPE astral_parallel_battles_total counter','astral_parallel_battles_total '+parallelTotal,
    '# TYPE astral_process_rss_bytes gauge','astral_process_rss_bytes '+process.memoryUsage().rss].join('\n')+'\n';
  }
 };
}
