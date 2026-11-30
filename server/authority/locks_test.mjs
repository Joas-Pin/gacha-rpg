import assert from 'node:assert/strict';
import {PostgresRepository} from './repository.mjs';
import {BoundedQueue} from '../operations.mjs';
import {randomUUID} from 'node:crypto';
const a=await PostgresRepository.open(),b=await PostgresRepository.open();
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const player=randomUUID(),other=randomUUID();
let release,entered;
const gate=new Promise(r=>release=r),started=new Promise(r=>entered=r);
try{
 const held=a.exclusive(async()=>{entered();await gate;},{player});
 await started;
 let same=false,global=false;
 const competing=b.exclusive(()=>{same=true;},{player});
 await sleep(150);assert.equal(same,false);
 // Two sessions on the SAME repository must be independent.
 await a.exclusive(async()=>assert.equal(same,false),{player:other});
 await a.exclusive(async()=>{
  assert.equal(same,false);
  assert.equal((await a.query("SHOW transaction_read_only")).rows[0].transaction_read_only,'on');
 },{readOnly:true});
 const exclusive=b.exclusive(()=>{global=true;});
 await sleep(150);assert.equal(global,false);
 release();await Promise.all([held,competing,exclusive]);
 assert.ok(same&&global);
 await assert.rejects(a.exclusive(()=>{throw Error('fixture');},{player}),/fixture/);
 await b.exclusive(()=>{}, {player});
 // Actual deadlock, independent pool sessions, followed by rollback.
 await a.withSession(async()=>b.withSession(async()=>{
  await a.query('BEGIN');await b.query('BEGIN');
  await a.query('SELECT pg_advisory_xact_lock(872360,1)');
  await b.query('SELECT pg_advisory_xact_lock(872360,2)');
  const collide=async(db,key)=>{
   try{await db.query('SELECT pg_advisory_xact_lock(872360,$1)',[key]);return 'ok';}
   catch(err){return err.code;}
   finally{await db.query('ROLLBACK');}
  };
  assert.deepEqual((await Promise.all([collide(a,2),collide(b,1)])).sort(),['40P01','ok']);
 }));
 // The bounded queue must preserve each caller's session even when it drains
 // work on behalf of another request.
 const queue=new BoundedQueue({workers:1,capacity:4});
 let open,firstEntered;
 const pending=new Promise(r=>open=r),firstReady=new Promise(r=>firstEntered=r);
 const first=a.withSession(async()=>{
  const pid=(await a.query('SELECT pg_backend_pid() AS pid')).rows[0].pid;
  return queue.run(async()=>{firstEntered();await pending;assert.equal((await a.query('SELECT pg_backend_pid() AS pid')).rows[0].pid,pid);return pid;});
 });
 await firstReady;
 let secondQueued;
 const queued=new Promise(r=>secondQueued=r);
 const second=a.withSession(async()=>{
  const pid=(await a.query('SELECT pg_backend_pid() AS pid')).rows[0].pid;
  const result=queue.run(async()=>{assert.equal((await a.query('SELECT pg_backend_pid() AS pid')).rows[0].pid,pid);return pid;});
  secondQueued();return result;
 });
 await queued;open();
 const pids=await Promise.all([first,second]);assert.notEqual(...pids);
 queue.close();await queue.idle();
 await a.exclusive(async()=>assert.equal((await a.query('SELECT 1 AS n')).rows[0].n,1));
 console.log('Native asynchronous pool, concurrent scoped locks, snapshots, queue context and real deadlock verified');
}finally{release?.();await Promise.all([a.close(),b.close()]);}
