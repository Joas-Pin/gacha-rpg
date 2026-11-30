import {runFlow} from '../flow.mjs';
import {randomUUID} from 'node:crypto';
export const TERMINAL=['done','failed'];
function* findCommandSteps(db,id,key){return (yield db.prepare('SELECT * FROM astral_authority.commands WHERE player_id=? AND key=?').get(id,key));}
function* getCommandSteps(db,id,job){return (yield db.prepare('SELECT * FROM astral_authority.commands WHERE player_id=? AND id=?').get(id,job));}
function* submitCommandSteps(db,row,key,fingerprint,revision,operation,now){
 const existing=(yield* findCommandSteps(db,row.id,key));
 if(existing){
  if(existing.fingerprint!==fingerprint)return {status:409,body:{ok:false,error:'idempotency_conflict'}};
  if(!TERMINAL.includes(existing.status))(yield db.prepare('UPDATE astral_authority.commands SET session_hash=? WHERE id=?').run(row.tokenHash,existing.id));
  return {command:existing};
 }
 const n=(yield db.prepare("SELECT count(*) AS n FROM astral_authority.commands WHERE status IN ('queued','running')").get()).n;
 const personal=(yield db.prepare("SELECT count(*) AS n FROM astral_authority.commands WHERE player_id=? AND status IN ('queued','running')").get(row.id)).n;
 if(n>=1000||personal>=3)return {status:503,body:{ok:false,error:'queue_full'}};
 const id=randomUUID();
 (yield db.prepare("INSERT INTO astral_authority.commands(id,player_id,key,fingerprint,revision,operation,session_hash,status,available,created) VALUES(?,?,?,?,?,?,?,'queued',?,?)").run(id,row.id,key,fingerprint,revision,JSON.stringify(operation),row.tokenHash,now,now));
 return {command:(yield* getCommandSteps(db,row.id,id))};
}
function* claimCommandSteps(db,now){
 // All authority state operations hold the common advisory lock.
 // Separate lease token also fences stale processes after restart.
 (yield db.prepare("UPDATE astral_authority.commands SET status='failed',result_status=503,response=?,session_hash=NULL,lease_token=NULL,lease_until=NULL,finished=? WHERE status='running' AND lease_until<=? AND attempts>=3").run(JSON.stringify({ok:false,error:'job_attempts_exhausted'}),now,now));
 const job=(yield db.prepare("SELECT * FROM astral_authority.commands WHERE attempts<3 AND ((status='queued' AND available<=?) OR (status='running' AND lease_until<=?)) ORDER BY created,id FOR UPDATE SKIP LOCKED LIMIT 1").get(now,now));
 if(!job)return null;
 const lease=randomUUID();
 (yield db.prepare("UPDATE astral_authority.commands SET status='running',attempts=attempts+1,lease_token=?,lease_until=? WHERE id=?").run(lease,now+45000,job.id));
 return {...job,status:'running',attempts:job.attempts+1,lease_token:lease,lease_until:now+45000};
}
function* ownsLeaseSteps(db,job,now){
 return !!(yield db.prepare("SELECT 1 FROM astral_authority.commands WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").get(job.id,job.lease_token,now));
}
function* completeCommandSteps(db,job,status,body,now){
 const committed=status===200||(status===410&&body.committed===true);
 // Successful results are retained via the existing receipt lifecycle,
 // avoiding a second unbounded copy of cinematic combat replays.
 const updated=(yield db.prepare("UPDATE astral_authority.commands SET status=?,result_status=?,response=?,session_hash=NULL,lease_token=NULL,lease_until=NULL,finished=? WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").run(committed?'done':'failed',status,committed?null:JSON.stringify(body),now,job.id,job.lease_token,now));
 if(updated.changes!==1)throw Error('stale_command_lease');
}
function* retryCommandSteps(db,job,now){
 if(job.attempts>=3){(yield* completeCommandSteps(db,job,503,{ok:false,error:'job_attempts_exhausted'},now));return;}
 (yield db.prepare("UPDATE astral_authority.commands SET status='queued',lease_token=NULL,lease_until=NULL,available=? WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").run(now+2000,job.id,job.lease_token,now));
}
function* appendOutboxSteps(db,row,operation,revision,now){
 (yield db.prepare('INSERT INTO astral_authority.outbox(id,player_id,revision,op,created) VALUES(?,?,?,?,?)').run(randomUUID(),row.id,revision,operation.op,now));
}

export function findCommand(db,...args){return runFlow(db,findCommandSteps(db,...args));}
export function getCommand(db,...args){return runFlow(db,getCommandSteps(db,...args));}
export function submitCommand(db,...args){return runFlow(db,submitCommandSteps(db,...args));}
export function claimCommand(db,...args){return runFlow(db,claimCommandSteps(db,...args));}
export function ownsLease(db,...args){return runFlow(db,ownsLeaseSteps(db,...args));}
export function completeCommand(db,...args){return runFlow(db,completeCommandSteps(db,...args));}
export function retryCommand(db,...args){return runFlow(db,retryCommandSteps(db,...args));}
export function appendOutbox(db,...args){return runFlow(db,appendOutboxSteps(db,...args));}
