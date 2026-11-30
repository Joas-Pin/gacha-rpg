// CI only: perform a genuine durable claim, then die before computation.
import assert from 'node:assert/strict';
import {PostgresRepository} from './repository.mjs';
import {transaction} from '../store.mjs';
import {claimCommand} from './commands.mjs';
assert.equal(process.env.ASTRAL_CRASH_FIXTURE,'1');
const db=new PostgresRepository();
const job=await db.exclusive(()=>transaction(db,()=>claimCommand(db,Date.now())));
assert.ok(job&&job.attempts===1&&job.status==='running');
console.log('Claim committed; terminating fixture before engine execution');
// SIGKILL simulates abrupt death, not graceful shutdown.
process.kill(process.pid,'SIGKILL');
