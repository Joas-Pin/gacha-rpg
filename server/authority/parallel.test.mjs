import {test} from 'node:test';
import assert from 'node:assert/strict';
import {prepareBattle,usableBattle} from './parallel.mjs';
test('independent simulations overlap and stale snapshots never qualify for commit',async()=>{
 let active=0,peak=0;
 const rpc=async(profile,request)=>{active++;peak=Math.max(peak,active);assert.ok(request.seed>0);await new Promise(r=>setTimeout(r,30));active--;return {profile:profile+'!',result:{ok:true}};};
 const a={id:'a',revision:1,profile:'A'},b={id:'b',revision:2,profile:'B'},op={op:'battle',stage:1};
 const [x,y]=await Promise.all([prepareBattle(rpc,a,op),prepareBattle(rpc,b,op)]);
 assert.equal(peak,2);assert.ok(usableBattle(x,a,op,Date.now()));assert.ok(usableBattle(y,b,op,Date.now()));
 assert.ok(!usableBattle(x,{...a,revision:2},op,Date.now()));assert.ok(!usableBattle(x,{...a,profile:'changed'},op,Date.now()));
 assert.ok(!usableBattle(x,b,op,Date.now()));assert.ok(!usableBattle(x,a,{...op,stage:2},Date.now()));
 assert.ok(!usableBattle(x,a,op,Date.now()+86400000));
 await assert.rejects(prepareBattle(rpc,a,{op:'arena_match'}),/not_parallel_operation/);
});
test('simulation spanning UTC midnight must be recomputed',async()=>{
 let time=86399999;
 const row={id:'a',revision:1,profile:'A'},op={op:'challenge',mode:'tower',index:1};
 const x=await prepareBattle(async()=>{time++;return {result:{ok:true}};},row,op,()=>time);
 assert.equal(usableBattle(x,row,op,time),false);
});
