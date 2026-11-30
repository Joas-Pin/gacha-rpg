// CI only: perform a genuine durable claim, then die before computation.
import assert from 'node:assert/strict';
import {PostgresRepository} from './repository.mjs';
import {transactionFlow} from '../flow.mjs';
import {claimCommand} from './commands.mjs';
assert.equal(process.env.ASTRAL_CRASH_FIXTURE,'1');
const db=await PostgresRepository.open();
const job=await db.exclusive(()=>transactionFlow(db,function*(){return yield claimCommand(db,Date.now());}));
assert.ok(job&&job.attempts===1&&job.status==='running');
console.log('Claim committed; terminating fixture before engine execution');
process.kill(process.pid,'SIGKILL');
