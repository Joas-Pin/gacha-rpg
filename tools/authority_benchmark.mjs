// Loopback disposable test accounts only. No real player data or automatic rebase.
import {randomUUID} from 'node:crypto';
import {execFileSync} from 'node:child_process';
const commit=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim();
const base=process.env.ASTRAL_LOAD_URL||'http://127.0.0.1:8792';
if(!/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+$/.test(base))throw Error('loopback_only');
const players=Number(process.env.ASTRAL_LOAD_PLAYERS||2),battles=Number(process.env.ASTRAL_LOAD_BATTLES||3);
if(!Number.isInteger(players)||players<1||players>4||!Number.isInteger(battles)||battles<1||battles>5)throw Error('invalid_parameters');
const duration=Number(process.env.ASTRAL_LOAD_DURATION_SECONDS||0);
if(!Number.isInteger(duration)||duration<0||duration>1800||(duration>0&&duration<10))throw Error('invalid_duration');
let nextAt=0;const status={},latency=[],admission=[],replicas=new Set();
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function request(path,body,token,key){
 const slot=Math.max(Date.now(),nextAt);nextAt=slot+600;await sleep(Math.max(0,slot-Date.now()));
 const start=performance.now();
 try{
  const r=await fetch(base+path,{method:body===undefined?'GET':'POST',headers:{...(body===undefined?{}:{'content-type':'application/json'}),...(token?{authorization:'Bearer '+token}:{}),...(key?{'idempotency-key':key}:{})},...(body===undefined?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(30000)});
  const replica=r.headers.get('x-astral-replica');if(replica)replicas.add(replica);
  status[r.status]=(status[r.status]||0)+1;
  return {status:r.status,data:await r.json().catch(()=>({})),ms:performance.now()-start};
 }catch{status.network=(status.network||0)+1;return {status:0,data:{},ms:performance.now()-start};}
}
const health=await request('/health');
if(health.status!==200||health.data.backend!=='postgres')throw Error('authority_required');
const start=performance.now();
const outcomes=await Promise.allSettled(Array.from({length:players},async()=>{
 const guest=await request('/v1/session',{});
 if(guest.status!==201)throw Error('session_failed:'+guest.status);
 let revision=guest.data.revision;
 for(let i=0;duration?performance.now()-start<duration*1000:i<battles;i++){
  const key=randomUUID(),body={op:'battle',stage:1,revision},begin=performance.now();
  let job=null,done=false;
  for(let n=0;n<40;n++){
   const r=job?await request('/v1/jobs/'+job,undefined,guest.data.token):await request('/v1/jobs',body,guest.data.token,key);
   if(r.status===202&&r.data.job_id){if(!job)admission.push(r.ms);job=r.data.job_id;}
   else if(r.status===200&&r.data.revision===revision+1&&r.data.result?.waves?.length){latency.push(performance.now()-begin);revision++;done=true;break;}
   else if(![0,429,500,502,503,504].includes(r.status))throw Error('battle_failed:'+r.status+':'+(r.data.error||'invalid_response'));
   await sleep(800);
  }
  if(!done)throw Error('job_timeout');
 }
}));
const stats=xs=>{if(!xs.length)return null;xs.sort((a,b)=>a-b);return {count:xs.length,p50_ms:Math.round(xs[Math.floor((xs.length-1)*.5)]),p95_ms:Math.round(xs[Math.ceil(xs.length*.95)-1]),max_ms:Math.round(xs.at(-1))};};
const seconds=(performance.now()-start)/1000;
console.log(JSON.stringify({backend:'postgres',commit,players,battles_per_player:duration?null:battles,target_duration_s:duration||null,completed:latency.length,elapsed_s:Number(seconds.toFixed(2)),battles_per_s:Number((latency.length/seconds).toFixed(3)),status,replicas:[...replicas].sort(),admission:stats(admission),end_to_end:stats(latency),failures:outcomes.filter(x=>x.status==='rejected').map(x=>x.reason.message)},null,2));
if(outcomes.some(x=>x.status==='rejected')||(duration?latency.length<players:latency.length!==players*battles))process.exitCode=1;
