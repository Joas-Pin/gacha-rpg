// Minimal OTLP/HTTP JSON trace exporter. No SDK or additional runtime dependency.
// Fixed internal collector, bounded memory, no external trace context or user payload.
import {AsyncLocalStorage} from 'node:async_hooks';
import {randomBytes} from 'node:crypto';
const hex=n=>randomBytes(n).toString('hex');
const timestamp=()=>String(BigInt(Date.now())*1000000n);
const names=new Set(['http.request','command.process','engine.rpc','postgres.query','postgres.acquire','redis.command']);
export function routeLabel(url){
 const path=String(url||'').split('?')[0];
 if(path.startsWith('/v1/jobs/'))return '/v1/jobs/:id';
 if(path.startsWith('/v1/account/'))return '/v1/account/*';
 return ['/health','/ready','/metrics','/v1/jobs','/v1/catalog','/v1/live','/v1/social','/v1/profile','/v1/action','/v1/session','/v1/session/refresh','/v1/logout','/v1/beta/status','/v1/beta/feedback','/v1/beta/privacy'].includes(path)?path:'other';
}
const attr=(key,value)=>({key,value:typeof value==='number'?{intValue:String(value)}:{stringValue:value}});
export function createTracer({enabled=false,sample=0.1,send=payload=>fetch('http://otel:4318/v1/traces',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(payload),signal:AbortSignal.timeout(2000)}),capacity=256,batch=32,service='astral-api',instance=hex(8)}={}){
 if(!Number.isFinite(sample)||sample<0||sample>1)throw Error('invalid_trace_sampling');
 const context=new AsyncLocalStorage(),queue=[];
 let active=null,closed=false,dropped=0,exported=0,failed=0;
 const resource={attributes:[attr('service.name',service),attr('service.instance.id',instance)]};
 function push(span){if(closed||queue.length>=capacity){dropped++;return;}queue.push(span);}
 async function flush(){
  if(active)return active;
  if(!queue.length)return;
  const spans=queue.splice(0,batch);
  active=Promise.resolve().then(async()=>{
   const res=await send({resourceSpans:[{resource,scopeSpans:[{scope:{name:'astral-runtime'},spans}]}]});
   if(!res?.ok)throw Error('export_rejected');
   // Consume response so the HTTP connection can be reused.
   if(res.arrayBuffer)await res.arrayBuffer();
   exported+=spans.length;
  }).catch(()=>{failed++;dropped+=spans.length;}).finally(()=>{active=null;});
  return active;
 }
 const timer=enabled?setInterval(()=>{void flush();},1000):null;timer?.unref();
 return {
  async span(name,fn,{root=false,route,status}={}){
   if(!enabled||closed)return fn();
   const parent=root?null:context.getStore();
   if(parent===false||(!parent&&Math.random()>=sample))return context.run(false,fn);
   const traceId=parent?.traceId||hex(16),spanId=hex(8);
   const span={traceId,spanId,...(parent?{parentSpanId:parent.spanId}:{}),name:names.has(name)?name:'operation',kind:name==='http.request'?2:1,startTimeUnixNano:timestamp(),attributes:[]};
   if(route!==undefined)span.attributes.push(attr('http.route',routeLabel(route)));
   let error=false;
   try{return await context.run({traceId,spanId},fn);}
   catch(err){error=true;throw err;}
   finally{
    const code=status?.();
    if(Number.isInteger(code)&&code>=100&&code<=599)span.attributes.push(attr('http.response.status_code',code));
    span.endTimeUnixNano=timestamp();span.status={code:error||code===499||code>=500?2:1};
    push(span);
   }
  },
  traceId(){return context.getStore()?.traceId;},
  snapshot(){return {queued:queue.length,dropped,exported,failed};},
  flush,
  async close(){if(closed)return;closed=true;clearInterval(timer);if(active)await active;await flush();dropped+=queue.length;queue.length=0;}
 };
}
// Single tracer shared by the API, engine and repository in each process.
export const tracer=createTracer({enabled:process.env.ASTRAL_OTLP_TRACES==='1',sample:Number(process.env.ASTRAL_TRACE_SAMPLE||0.1),service:process.env.ASTRAL_ROLE==='command-worker'?'astral-worker':'astral-api'});
