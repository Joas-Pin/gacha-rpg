import {randomUUID} from 'node:crypto';
import {digest} from '../store.mjs';
import {IdentityError} from '../identity.mjs';
import {socialOp} from '../social.mjs';
const fail=(status,code)=>{throw new IdentityError(status,code);};
export const NOTICE_VERSION=1;
export async function betaPolicy(db){
 const row=await db.prepare('SELECT * FROM astral_beta.policy WHERE singleton=1').get();
 if(!row)fail(503,'beta_policy_unavailable');
 return row;
}
export function publicBeta(policy){
 return {ok:true,channel:'closed-beta',maintenance:!!policy.maintenance,min_build:policy.min_build,notice_version:NOTICE_VERSION,features:{social:!!policy.social,arena:!!policy.arena,live:!!policy.live,feedback:!!policy.feedback}};
}
export function checkBuild(policy,value){
 if(typeof value!=='string'||!/^\d{1,6}$/.test(value)||Number(value)<policy.min_build)fail(426,'client_update_required');
 if(policy.maintenance)fail(503,'beta_maintenance');
}
export function checkFeature(policy,op){
 if((op==='arena_match'||op==='defense_set')&&!policy.arena)fail(403,'feature_disabled');
 if(socialOp(op)&&!policy.social)fail(403,'feature_disabled');
 if(['banner_pull','event_claim','event_battle','login_claim'].includes(op)&&!policy.live)fail(403,'feature_disabled');
}
export async function requireMember(db,id){
 const row=await db.prepare('SELECT status FROM astral_beta.members WHERE player_id=?').get(id);
 if(!row||row.status!=='active')fail(403,'beta_access_denied');
}
export function inviteHash(body){
 if(body.notice_version!==NOTICE_VERSION||typeof body.invite!=='string'||!/^[a-f0-9]{64}$/.test(body.invite))fail(403,'beta_invite_required');
 return digest(body.invite);
}
export async function validateInvite(db,hash,now){
 const row=await db.prepare('SELECT 1 FROM astral_beta.invites WHERE hash=? AND revoked=0 AND used_by IS NULL AND expires>?').get(hash,now);
 if(!row)fail(403,'beta_invite_invalid');
}
// Caller holds the global identity lock and account creation transaction.
export async function redeemInvite(db,hash,id,now){
 const result=await db.prepare('UPDATE astral_beta.invites SET used_by=? WHERE hash=? AND revoked=0 AND used_by IS NULL AND expires>?').run(id,hash,now);
 if(result.changes!==1)fail(403,'beta_invite_invalid');
 await db.prepare("INSERT INTO astral_beta.members VALUES(?,'active',?,?)").run(id,NOTICE_VERSION,now);
}
export async function feedback(db,id,body,now){
 if(!['bug','performance','balance','accessibility','other'].includes(body.category)||!Number.isInteger(body.rating)||body.rating<1||body.rating>5)fail(400,'invalid_feedback');
 const day=Math.floor(now/86400000);
 if((await db.prepare('SELECT count(*) AS n FROM astral_beta.feedback WHERE player_id=? AND day=?').get(id,day)).n>=5)fail(429,'feedback_limit');
 await db.prepare('INSERT INTO astral_beta.feedback VALUES(?,?,?,?,?,?)').run(randomUUID(),id,body.category,body.rating,day,now);
 return {ok:true};
}
export async function privacyRequest(db,id,body,now){
 if(!['access','correction','deletion'].includes(body.kind))fail(400,'invalid_privacy_request');
 const existing=await db.prepare("SELECT id,status FROM astral_beta.privacy_requests WHERE player_id=? AND kind=? AND status='pending'").get(id,body.kind);
 if(existing)return {ok:true,...existing};
 const request=randomUUID();
 await db.prepare('INSERT INTO astral_beta.privacy_requests(id,player_id,kind,created) VALUES(?,?,?,?)').run(request,id,body.kind,now);
 return {ok:true,id:request,status:'pending'};
}
