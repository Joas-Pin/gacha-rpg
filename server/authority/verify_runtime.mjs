// CI-only assertions against synthetic authority. Never run on live accounts.
import assert from 'node:assert/strict';
import {PostgresRepository} from './repository.mjs';
import {transaction} from '../store.mjs';
import {completeCommand,ownsLease} from './commands.mjs';
const db=new PostgresRepository();
try{
 await db.exclusive(()=>{
  const job=db.prepare("SELECT * FROM astral_authority.commands WHERE attempts=2 AND status='done'").get();
  assert.ok(job,'recovered job expected');
  assert.equal(job.session_hash,null);
  const stale={...job,lease_token:'stale-ci-lease'};
  assert.equal(ownsLease(db,stale,Date.now()),false);
  assert.throws(()=>completeCommand(db,stale,200,{ok:true},Date.now()),/stale_command_lease/);
  const commands=db.prepare('SELECT status,count(*) AS n FROM astral_authority.commands GROUP BY status').all();
  assert.equal(commands.find(x=>x.status==='done')?.n,2);
  // A competing command may be rejected at admission, rather than queued.
  assert.ok((commands.find(x=>x.status==='failed')?.n??0)<=1);
  assert.equal(db.prepare('SELECT count(*) AS n FROM astral_authority.outbox').get().n,3);
  const player=db.prepare('SELECT id,revision FROM players WHERE id=?').get(job.player_id);
  assert.throws(()=>transaction(db,()=>{
   db.prepare('UPDATE players SET revision=revision+1 WHERE id=?').run(player.id);
   throw Error('rollback_fixture');
  }),/rollback_fixture/);
  assert.equal(db.prepare('SELECT revision FROM players WHERE id=?').get(player.id).revision,player.revision);
  assert.equal(db.limit('ci_authority','shared-limit-fixture',1),true);
 });
}finally{db.close();}
const second=new PostgresRepository();
try{assert.equal(second.limit('ci_authority','shared-limit-fixture',1),false);}
finally{second.close();}
console.log('Fencing, outbox exactly once, rollback and shared Redis counters verified');
