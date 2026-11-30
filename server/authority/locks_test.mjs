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
 console.log('Native pool, shared/exclusive domain lock compatibility and release verified');
}finally{release?.();a.close();b.close();c.close();}
