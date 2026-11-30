// Fail-fast dependency admission. Never retries an operation or interrupts a transaction.
export class CircuitOpen extends Error {
 constructor(){super('dependency_circuit_open');this.status=503;}
}
export class CircuitBreaker {
 constructor({threshold=3,cooldownMs=3000,now=()=>performance.now()}={}){
  if(!Number.isInteger(threshold)||threshold<1||!Number.isFinite(cooldownMs)||cooldownMs<1)throw Error('invalid_circuit_config');
  this.threshold=threshold;this.cooldownMs=cooldownMs;this.now=now;
  this.state='closed';this.failures=0;this.until=0;this.epoch=0;this.rejected=0;this.opened=0;
 }
 async run(fn,{isFailure=()=>true}={}){
  const now=this.now();
  if(this.state==='half_open'||(this.state==='open'&&now<this.until)){this.rejected++;throw new CircuitOpen();}
  if(this.state==='open')this.state='half_open';
  const epoch=this.epoch,probe=this.state==='half_open';
  try{
   const result=await fn();
   if(epoch===this.epoch){this.failures=0;if(probe){this.state='closed';this.epoch++;}}
   return result;
  }catch(err){
   if(epoch===this.epoch){
    if(!isFailure(err)){if(probe){this.state='closed';this.failures=0;this.epoch++;}}
    else if(probe||++this.failures>=this.threshold){this.state='open';this.until=this.now()+this.cooldownMs;this.epoch++;this.opened++;}
   }
   throw err;
  }
 }
 snapshot(){return {state:{closed:0,half_open:1,open:2}[this.state],rejected:this.rejected,opened:this.opened};}
}
