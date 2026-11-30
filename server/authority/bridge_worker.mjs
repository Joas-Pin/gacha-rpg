import { workerData } from 'node:worker_threads';
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';
const {port,signal}=workerData;
const flag=new Int32Array(signal);
const child=spawn(process.env.ASTRAL_PYTHON||'python',[fileURLToPath(new URL('./bridge.py',import.meta.url))],{stdio:['pipe','pipe','inherit']});
const lines=createInterface({input:child.stdout,crlfDelay:Infinity});
let pending=false,dead=false;
function reply(message){
 if(!pending)return;
 pending=false;port.postMessage(message);Atomics.store(flag,0,1);Atomics.notify(flag,0);
}
function failed(){dead=true;reply({ok:false,error:'bridge_disconnected',fatal:true});}
child.on('error',failed);child.on('close',failed);child.stdin.on('error',failed);
lines.on('line',line=>{try{reply(JSON.parse(line));}catch{reply({ok:false,error:'bridge_invalid_response',fatal:true});}});
port.on('message',request=>{
 pending=true;
 if(dead){failed();return;}
 child.stdin.write(JSON.stringify(request)+'\n');
});
port.on('close',()=>{child.stdin.end();child.kill();});
