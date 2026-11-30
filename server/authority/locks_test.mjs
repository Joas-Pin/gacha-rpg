import assert from 'node:assert/strict';
import {PostgresRepository} from './repository.mjs';
import {randomUUID} from 'node:crypto';
const a=new PostgresRepository(),b=new PostgresRepository(),c=new PostgresRepository();
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const player=randomUUID(),other=randomUUID();
let release,entered;
const gate=new Promise(r=>release=r),started=new Promise(r=>entered=r);
try{
 const held=a.exclusive(async()=>{entered();await gate;},{player});
 await started;
 let same=false,global=false;
 const competing=b.exclusive(()=>{same=true;},{player});
 await sleep(150);
 assert.equal(same,false);
 await c.exclusive(()=>assert.equal(same,false),{player:other});
 const exclusive=c.exclusive(()=>{global=true;});
 await sleep(150);assert.equal(global,false);
 release();await Promise.all([held,competing,exclusive]);
 assert.ok(same&&global);
 // Independent session lock does not leak after domain exception.
 await assert.rejects(a.exclusive(()=>{throw Error('fixture');},{player}),/fixture/);
 await b.exclusive(()=>{}, {player});
 // Inject a real PostgreSQL deadlock in an isolated advisory namespace.
 // Each connection rolls back immediately; neither touches game state.
 await a.callAsync({kind:'pin'});await b.callAsync({kind:'pin'});
 try{
  await a.queryAsync('BEGIN');await b.queryAsync('BEGIN');
  await a.queryAsync('SELECT pg_advisory_xact_lock(872360,1)');
  await b.queryAsync('SELECT pg_advisory_xact_lock(872360,2)');
  const collide=async(db,key)=>{
   try{await db.queryAsync('SELECT pg_advisory_xact_lock(872360,$1)',[key]);return 'ok';}
   catch(err){return err.code;}
   finally{await db.queryAsync('ROLLBACK');}
  };
  const outcome=await Promise.all([collide(a,2),collide(b,1)]);
  assert.deepEqual(outcome.sort(),['40P01','ok']);
 }finally{await a.callAsync({kind:'unpin'});await b.callAsync({kind:'unpin'});}
 await a.exclusive(()=>assert.equal(a.query('SELECT 1 AS n').rows[0].n,1));
 console.log('Native pool, scoped locks, real deadlock and recovery verified');
}finally{release?.();a.close();b.close();c.close();}
