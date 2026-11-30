import { randomUUID } from 'node:crypto';
const url=process.env.ASTRAL_LOAD_URL||'http://127.0.0.1:8791';
if(!/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+$/.test(url))throw Error('loopback_only');
const players=Number(process.env.ASTRAL_LOAD_PLAYERS||2),battles=Number(process.env.ASTRAL_LOAD_BATTLES||4);
if(!Number.isInteger(players)||players<1||players>4||!Number.isInteger(battles)||battles<1||battles>10)throw Error('invalid_load_parameters');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const status={},accepted=[],rejected=[];
let completed=0,nextAt=0,failed=0;
async function request(path,body,token,key){
 // Respect the default 2/s gateway for normal testing. Concurrent players
 // still exercise independent revisions; no deliberate flood.
 const slot=Math.max(Date.now(),nextAt);nextAt=slot+550;
 await sleep(Math.max(0,slot-Date.now()));
 const start=performance.now();
 try{
  const r=await fetch(url+path,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{}),...(key?{'idempotency-key':key}:{})},body:JSON.stringify(body),signal:AbortSignal.timeout(30000)});
  const data=await r.json().catch(()=>({}));
  status[r.status]=(status[r.status]||0)+1;
  return {status:r.status,data,ms:performance.now()-start};
 }catch{status.network=(status.network||0)+1;return {status:0,data:{},ms:performance.now()-start};}
}
await Promise.all(Array.from({length:players},async()=>{
 const guest=await request('/v1/session',{});
 if(guest.status!==201){failed++;return;}
 let revision=guest.data.revision;
 for(let n=0;n<battles;n++){
  const key=randomUUID(),body={op:'battle',stage:1,revision};
  let ok=false;
  for(let attempt=0;attempt<3;attempt++){
   const r=await request('/v1/action',body,guest.data.token,key);
   if(r.status===200&&r.data.revision===revision+1&&r.data.result?.waves?.length){
    revision=r.data.revision;accepted.push(r.ms);completed++;ok=true;break;
   }
   rejected.push(r.ms);
   if(![0,429,503,500,502,504].includes(r.status))break;
   await sleep(1500*(attempt+1));
  }
  if(!ok){failed++;break;} // never auto-rebase or generate a new key
 }
}));
const stats=xs=>{
 if(!xs.length)return null;
 xs.sort((a,b)=>a-b);
 return {count:xs.length,p50_ms:Math.round(xs[Math.floor((xs.length-1)*.5)]),p95_ms:Math.round(xs[Math.floor((xs.length-1)*.95)]),max_ms:Math.round(xs.at(-1))};
};
console.log(JSON.stringify({players,battles_per_player:battles,completed,failed,status,successful_battles:stats(accepted),rejected_attempts:stats(rejected)},null,2));
if(failed||completed!==players*battles)process.exitCode=1;
