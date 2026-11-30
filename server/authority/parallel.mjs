import {randomInt} from 'node:crypto';
const day=now=>Math.floor(now/86400000);
export async function prepareBattle(rpc,row,operation,clock=Date.now){
 if(!['battle','challenge'].includes(operation.op))throw Error('not_parallel_operation');
 const started=clock();
 const next=await rpc(row.profile,{...operation,seed:randomInt(1,2147483647)});
 return {id:row.id,revision:row.revision,profile:row.profile,operation:JSON.stringify(operation),day:day(started),finishedDay:day(clock()),next};
}
export function usableBattle(prepared,row,operation,now){
 return !!prepared&&['battle','challenge'].includes(operation.op)&&prepared.id===row.id&&prepared.revision===row.revision&&prepared.profile===row.profile&&prepared.operation===JSON.stringify(operation)&&prepared.day===day(now)&&prepared.finishedDay===prepared.day;
}
