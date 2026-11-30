import {randomUUID} from 'node:crypto';
export const TERMINAL=['done','failed'];
export const findCommand=(db,id,key)=>db.prepare('SELECT * FROM astral_authority.commands WHERE player_id=? AND key=?').get(id,key);
export const getCommand=(db,id,job)=>db.prepare('SELECT * FROM astral_authority.commands WHERE player_id=? AND id=?').get(id,job);
export function submitCommand(db,row,key,fingerprint,revision,operation,now){
 const existing=findCommand(db,row.id,key);
 if(existing){
  if(existing.fingerprint!==fingerprint)return {status:409,body:{ok:false,error:'idempotency_conflict'}};
  if(!TERMINAL.includes(existing.status))db.prepare('UPDATE astral_authority.commands SET session_hash=? WHERE id=?').run(row.tokenHash,existing.id);
  return {command:existing};
 }
 const n=db.prepare("SELECT count(*) AS n FROM astral_authority.commands WHERE status IN ('queued','running')").get().n;
 const personal=db.prepare("SELECT count(*) AS n FROM astral_authority.commands WHERE player_id=? AND status IN ('queued','running')").get(row.id).n;
 if(n>=1000||personal>=3)return {status:503,body:{ok:false,error:'queue_full'}};
 const id=randomUUID();
 db.prepare("INSERT INTO astral_authority.commands(id,player_id,key,fingerprint,revision,operation,session_hash,status,available,created) VALUES(?,?,?,?,?,?,?,'queued',?,?)").run(id,row.id,key,fingerprint,revision,JSON.stringify(operation),row.tokenHash,now,now);
 return {command:getCommand(db,row.id,id)};
}
export function claimCommand(db,now){
 // All authority state operations hold the common advisory lock.
 // Separate lease token also fences stale processes after restart.
 db.prepare("UPDATE astral_authority.commands SET status='failed',result_status=503,response=?,session_hash=NULL,lease_token=NULL,lease_until=NULL,finished=? WHERE status='running' AND lease_until<=? AND attempts>=3").run(JSON.stringify({ok:false,error:'job_attempts_exhausted'}),now,now);
 const job=db.prepare("SELECT * FROM astral_authority.commands WHERE attempts<3 AND ((status='queued' AND available<=?) OR (status='running' AND lease_until<=?)) ORDER BY created,id FOR UPDATE SKIP LOCKED LIMIT 1").get(now,now);
 if(!job)return null;
 const lease=randomUUID();
 db.prepare("UPDATE astral_authority.commands SET status='running',attempts=attempts+1,lease_token=?,lease_until=? WHERE id=?").run(lease,now+45000,job.id);
 return {...job,status:'running',attempts:job.attempts+1,lease_token:lease,lease_until:now+45000};
}
export function ownsLease(db,job,now){
 return !!db.prepare("SELECT 1 FROM astral_authority.commands WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").get(job.id,job.lease_token,now);
}
export function completeCommand(db,job,status,body,now){
 const committed=status===200||(status===410&&body.committed===true);
 // Successful results are retained via the existing receipt lifecycle,
 // avoiding a second unbounded copy of cinematic combat replays.
 const updated=db.prepare("UPDATE astral_authority.commands SET status=?,result_status=?,response=?,session_hash=NULL,lease_token=NULL,lease_until=NULL,finished=? WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").run(committed?'done':'failed',status,committed?null:JSON.stringify(body),now,job.id,job.lease_token,now);
 if(updated.changes!==1)throw Error('stale_command_lease');
}
export function retryCommand(db,job,now){
 if(job.attempts>=3){completeCommand(db,job,503,{ok:false,error:'job_attempts_exhausted'},now);return;}
 db.prepare("UPDATE astral_authority.commands SET status='queued',lease_token=NULL,lease_until=NULL,available=? WHERE id=? AND status='running' AND lease_token=? AND lease_until>?").run(now+2000,job.id,job.lease_token,now);
}
export function appendOutbox(db,row,operation,revision,now){
 db.prepare('INSERT INTO astral_authority.outbox(id,player_id,revision,op,created) VALUES(?,?,?,?,?)').run(randomUUID(),row.id,revision,operation.op,now);
}
