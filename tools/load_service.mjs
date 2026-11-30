// Synthetic non-mutating load against an explicitly provided loopback staging URL.
const base=process.env.ASTRAL_LOAD_URL||'http://127.0.0.1:8790';
if(!/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+$/.test(base))throw Error('loopback_only');
const n=Number(process.env.ASTRAL_LOAD_REQUESTS||40),workers=Number(process.env.ASTRAL_LOAD_CONCURRENCY||4);
if(!Number.isInteger(n)||n<1||n>1000||!Number.isInteger(workers)||workers<1||workers>16)throw Error('invalid_load_parameters');
let next=0;const times=[],counts={};
await Promise.all(Array.from({length:workers},async()=>{
 while(next++<n){
  const start=performance.now();
  try{
   const r=await fetch(base+'/v1/catalog',{signal:AbortSignal.timeout(10000)});
   await r.arrayBuffer();counts[r.status]=(counts[r.status]||0)+1;
  }catch{counts.network=(counts.network||0)+1;}
  times.push(performance.now()-start);
 }
}));
times.sort((a,b)=>a-b);
console.log(JSON.stringify({requests:times.length,concurrency:workers,status:counts,p50_ms:Math.round(times[Math.floor((times.length-1)*0.5)]),p95_ms:Math.round(times[Math.floor((times.length-1)*0.95)]),max_ms:Math.round(times.at(-1))},null,2));
if(counts.network||Object.keys(counts).some(code=>Number(code)>=500)||!counts[200])process.exitCode=1;
