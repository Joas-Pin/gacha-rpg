import {test} from 'node:test';
import assert from 'node:assert/strict';
import {AsyncLocalStorage} from 'node:async_hooks';
import {openStore} from './store.mjs';
import {transactionFlow} from './flow.mjs';
import {issue,rotate,logout} from './identity.mjs';
import {publish,loadCatalog,writeLive,readLive} from './live.mjs';
import {findReceipt,saveReceipt} from './receipts.mjs';
import {planSocial,socialView} from './social.mjs';
import {BoundedQueue} from './operations.mjs';

function asyncAdapter(db){
 return {isAsync:true,exec:async sql=>db.exec(sql),prepare(sql){
  const stmt=db.prepare(sql);
  return {get:async(...a)=>stmt.get(...a),all:async(...a)=>stmt.all(...a),run:async(...a)=>stmt.run(...a)};
 },invalidate(){throw Error('unexpected_invalidation');}};
}
for(const asyncMode of [false,true]){
 test('shared domain flows preserve state and rollback: '+(asyncMode?'async':'sqlite'),async()=>{
  const sqlite=openStore(':memory:'),db=asyncMode?asyncAdapter(sqlite):sqlite;
  try{
   const id='00000000-0000-0000-0000-000000000001';
   const create=transactionFlow(db,function*(){
    yield db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,'fixture');
    yield db.prepare('INSERT INTO accounts(player_id,username,password_hash,recovery_hash) VALUES(?,?,?,?)').run(id,'fixture','hash','recovery');
    return yield issue(db,id);
   });
   assert.equal(typeof create?.then,asyncMode?'function':'undefined');
   const tokens=await create;
   const next=await rotate(db,tokens.refresh_token);
   assert.notEqual(next.token,tokens.token);
   await assert.rejects(async()=>rotate(db,tokens.refresh_token),/unauthorized/);
   assert.equal(sqlite.prepare('SELECT count(*) AS n FROM sessions').get().n,0);
   const catalog={version:1,banners:[{id:'standard',label:'Standard',cost:100,pity:30,rarity:{R:.7,SR:.25,SSR:.05}}],events:[],login_reward:{gold:1,gems:0}};
   await publish(db,catalog);
   assert.equal((await loadCatalog(db)).version,1);
   const social=await planSocial(db,id,{op:'social_join',nickname:'Fixture'},Date.now());
   await transactionFlow(db,function*(){yield social.commit({});yield writeLive(db,id,{pity:{},events:{},login_day:1});yield saveReceipt(db,id,'key','fingerprint',{ok:true});});
   assert.equal((await socialView(db,id,Date.now())).me.nickname,'Fixture');
   assert.equal((await findReceipt(db,id,'key')).fingerprint,'fingerprint');
   await assert.rejects(async()=>transactionFlow(db,function*(){
    yield writeLive(db,id,{pity:{},events:{},login_day:2});
    // Real SQL error propagated through a yielded rejected Promise in async mode.
    yield db.prepare('INSERT INTO players(id,profile) VALUES(?,?)').run(id,'duplicate');
   }),/UNIQUE|constraint/i);
   assert.equal((await readLive(db,id)).login_day,1);
  }finally{sqlite.close();}
 });
}
test('queue preserves asynchronous context of waiting callers',async()=>{
 const context=new AsyncLocalStorage(),queue=new BoundedQueue({workers:1,capacity:4});
 let release;const gate=new Promise(r=>release=r);
 const first=context.run('first',()=>queue.run(async()=>{await gate;return context.getStore();}));
 const second=context.run('second',()=>queue.run(()=>context.getStore()));
 release();assert.deepEqual(await Promise.all([first,second]),['first','second']);
 queue.close();await queue.idle();
});
