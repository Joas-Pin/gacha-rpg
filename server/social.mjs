import {runFlow} from './flow.mjs';
import { randomInt,randomUUID } from 'node:crypto';
export class SocialError extends Error {
 constructor(code,status=400){super(code);this.status=status;}
}
const fail=(code,status)=>{throw new SocialError(code,status);};
export const SOCIAL_FIELDS={
 social_join:['nickname'],social_hide:[],friend_request:['target'],friend_accept:['target'],friend_remove:['target'],
 guild_create:['name'],guild_apply:['guild'],guild_cancel:[],guild_accept:['target'],guild_reject:['target'],guild_role:['target','role'],guild_transfer:['target'],guild_kick:['target'],guild_leave:[],guild_contribute:[],
 defense_set:['ids'],arena_match:['season'],social_block:['target'],social_unblock:['target'],social_report:['target','reason']
};
export const socialOp=op=>Object.hasOwn(SOCIAL_FIELDS,op);
export function socialInput(body){return {op:body.op,...Object.fromEntries(SOCIAL_FIELDS[body.op].map(k=>[k,body[k]]))};}
export const seasonOf=now=>new Date(now).toISOString().slice(0,7);
const dayOf=now=>Math.floor(now/86400000);
const validName=v=>typeof v==='string'&&/^[A-Za-z0-9][A-Za-z0-9 _-]{2,23}$/.test(v)&&v.trim()===v;
const validId=v=>typeof v==='string'&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(v);
const publicFields='p.player_id AS id,p.nickname,p.cleared,p.tower';
function* oneSteps(db,sql,...args){return (yield db.prepare(sql).get(...args));}
function* allSteps(db,sql,...args){return (yield db.prepare(sql).all(...args));}
function* runSteps(db,sql,...args){return (yield db.prepare(sql).run(...args));}
function* memberSteps(db,id){return (yield* oneSteps(db,'SELECT * FROM guild_members WHERE player_id=?',id));}
function* profileSteps(db,id){return (yield* oneSteps(db,'SELECT * FROM social_profiles WHERE player_id=? AND visible=1',id));}
function* ratingSteps(db,id,season){return (yield* oneSteps(db,'SELECT rating,wins,losses,draws FROM arena_ratings WHERE player_id=? AND season=?',id,season))??{rating:1000,wins:0,losses:0,draws:0};}
function* countSteps(db,sql,...args){return (yield* oneSteps(db,sql,...args)).n;}
function* targetProfileSteps(db,self,target){
 if(!validId(target)||target===self||!(yield* profileSteps(db,target)))fail('invalid_target');
 return target;
}
function* blockedSteps(db,a,b){return !!(yield* oneSteps(db,'SELECT 1 FROM social_blocks WHERE (blocker=? AND target=?) OR (blocker=? AND target=?)',a,b,b,a));}
const excludeBlocked='NOT EXISTS(SELECT 1 FROM social_blocks x WHERE (x.blocker=? AND x.target=p.player_id) OR (x.target=? AND x.blocker=p.player_id))';
function* relationSteps(db,a,b){return (yield* oneSteps(db,'SELECT * FROM friends WHERE (sender=? AND recipient=?) OR (sender=? AND recipient=?)',a,b,b,a));}
function* guildAuthoritySteps(db,id,leader=false){
 const m=(yield* memberSteps(db,id));
 if(!m||(leader?m.role!=='leader':m.role==='member'))fail('guild_forbidden',403);
 return m;
}
function* setRatingSteps(db,season,id,r,delta,outcome){
 (yield* runSteps(db,`INSERT INTO arena_ratings(season,player_id,rating,wins,losses,draws) VALUES(?,?,?,?,?,?)
 ON CONFLICT(season,player_id) DO UPDATE SET rating=excluded.rating,wins=excluded.wins,losses=excluded.losses,draws=excluded.draws`,
 season,id,r.rating+delta,r.wins+Number(outcome==='Vitória'),r.losses+Number(outcome==='Derrota'),r.draws+Number(outcome==='Empate')));
}
function* updatePublicSteps(db,id,snapshot){
 (yield* runSteps(db,'UPDATE social_profiles SET cleared=?,tower=? WHERE player_id=?',snapshot.cleared,snapshot.tower_best,id));
}
function* socialViewSteps(db,id,now,query=''){
 const season=seasonOf(now),day=dayOf(now);
 const me=(yield* profileSteps(db,id));
 if(!me)return {enabled:false,registered:!!(yield* oneSteps(db,'SELECT 1 FROM accounts WHERE player_id=?',id)),season};
 const membership=(yield* memberSteps(db,id));
 const guild=membership?(yield* oneSteps(db,'SELECT id,name,points FROM guilds WHERE id=?',membership.guild_id)):null;
 const members=membership?(yield* allSteps(db,`SELECT ${publicFields},m.role,m.contributed FROM guild_members m JOIN social_profiles p ON p.player_id=m.player_id WHERE m.guild_id=? ORDER BY CASE m.role WHEN 'leader' THEN 0 WHEN 'officer' THEN 1 ELSE 2 END,p.nickname LIMIT 30`,membership.guild_id)):[];
 const applicants=membership&&membership.role!=='member'?(yield* allSteps(db,`SELECT ${publicFields} FROM guild_requests r JOIN social_profiles p ON p.player_id=r.player_id WHERE r.guild_id=? ORDER BY p.nickname LIMIT 30`,membership.guild_id)):[];
 const friends=(yield* allSteps(db,`SELECT ${publicFields},f.accepted,CASE WHEN f.sender=? THEN 'outgoing' ELSE 'incoming' END AS direction FROM friends f JOIN social_profiles p ON p.player_id=CASE WHEN f.sender=? THEN f.recipient ELSE f.sender END WHERE (f.sender=? OR f.recipient=?) AND p.visible=1 ORDER BY f.accepted DESC,p.nickname LIMIT 100`,id,id,id,id));
 const q=typeof query==='string'&&/^[A-Za-z0-9 _-]{0,24}$/.test(query)?query:'';
 const players=(yield* allSteps(db,`SELECT ${publicFields} FROM social_profiles p WHERE p.visible=1 AND p.player_id<>? AND instr(lower(p.nickname),lower(?))>0 AND ${excludeBlocked} ORDER BY p.nickname LIMIT 20`,id,q,id,id));
 // Public lists never include account login names, balances, credentials or defense snapshots.
 const progression=(yield* allSteps(db,`SELECT ${publicFields} FROM social_profiles p WHERE p.visible=1 AND ${excludeBlocked} ORDER BY p.cleared DESC,p.tower DESC,p.nickname LIMIT 20`,id,id));
 const rankings=(yield* allSteps(db,`SELECT ${publicFields},r.rating,r.wins,r.losses,r.draws FROM arena_ratings r JOIN social_profiles p ON p.player_id=r.player_id WHERE r.season=? AND p.visible=1 AND ${excludeBlocked} ORDER BY r.rating DESC,r.wins DESC,p.nickname LIMIT 20`,season,id,id));
 const guilds=(yield* allSteps(db,'SELECT g.id,g.name,g.points,(SELECT (yield* countSteps(*)) FROM guild_members m WHERE m.guild_id=g.id) AS members FROM guilds g ORDER BY g.points DESC,g.name LIMIT 20'));
 const matches=(yield* allSteps(db,`SELECT m.id,CASE WHEN m.attacker=? THEN m.outcome WHEN m.outcome='Vitória' THEN 'Derrota' WHEN m.outcome='Derrota' THEN 'Vitória' ELSE 'Empate' END AS outcome,m.delta,m.created,CASE WHEN m.attacker=? THEN 'attack' ELSE 'defense' END AS side,CASE WHEN m.attacker=? THEN d.nickname ELSE a.nickname END AS opponent FROM arena_matches m JOIN social_profiles a ON a.player_id=m.attacker JOIN social_profiles d ON d.player_id=m.defender WHERE m.season=? AND (m.attacker=? OR m.defender=?) ORDER BY m.created DESC LIMIT 20`,id,id,id,season,id,id));
 const blocks=(yield* allSteps(db,'SELECT b.target AS id,p.nickname FROM social_blocks b JOIN social_profiles p ON p.player_id=b.target WHERE b.blocker=? ORDER BY p.nickname LIMIT 100',id));
 const arena=(yield* ratingSteps(db,id,season));
 return {enabled:true,registered:true,me:{id,nickname:me.nickname,cleared:me.cleared,tower:me.tower},season,day,friends,players,blocks,progression,rankings,guilds,guild,membership:membership?{role:membership.role,contributed:membership.contributed,last_day:(yield* oneSteps(db,'SELECT max(day) AS day FROM guild_daily WHERE player_id=?',id)).day??-1}:null,members,applicants,application:(yield* oneSteps(db,'SELECT guild_id FROM guild_requests WHERE player_id=?',id))?.guild_id??null,arena:{...arena,defense:me.defense?JSON.parse(me.defense).ids:[],used:(yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM arena_matches WHERE attacker=? AND day=?',id,day)),limit:5,matches}};
}
// Called inside the service's serialized queue. Read/validate first; commit is
// called only inside the same transaction as the profile revision and receipt.
function* planSocialSteps(db,id,op,now){
 const season=seasonOf(now),day=dayOf(now);
 let request={op:'profile'},commit=function*(){},result={};
 const me=(yield* profileSteps(db,id));
 if(op.op==='social_join'){
  if(!(yield* oneSteps(db,'SELECT 1 FROM accounts WHERE player_id=?',id)))fail('account_required',403);
  if(!validName(op.nickname))fail('invalid_nickname');
  if(me)fail('social_already_enabled');
  const existing=(yield* oneSteps(db,'SELECT nickname FROM social_profiles WHERE player_id=?',id));
  if(existing&&existing.nickname!==op.nickname)fail('nickname_reserved');
  if((yield* oneSteps(db,'SELECT 1 FROM social_profiles WHERE nickname=? AND player_id<>?',op.nickname,id)))fail('nickname_taken',409);
  commit=function*(){return (yield* runSteps(db,'INSERT INTO social_profiles(player_id,nickname) VALUES(?,?) ON CONFLICT(player_id) DO UPDATE SET visible=1',id,op.nickname));};
 }else{
  if(!me)fail('social_required',403);
  switch(op.op){
   case 'social_hide':
    if((yield* memberSteps(db,id)))fail('leave_guild_first');
    commit=function*(){
     (yield* runSteps(db,'DELETE FROM friends WHERE sender=? OR recipient=?',id,id));
     (yield* runSteps(db,'DELETE FROM guild_requests WHERE player_id=?',id));
     (yield* runSteps(db,'UPDATE social_profiles SET visible=0,defense=NULL WHERE player_id=?',id));
    };break;
   case 'social_block':{
    const target=(yield* targetProfileSteps(db,id,op.target));
    if((yield* oneSteps(db,'SELECT 1 FROM social_blocks WHERE blocker=? AND target=?',id,target)))fail('already_blocked');
    if((yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM social_blocks WHERE blocker=?',id))>=100)fail('block_limit');
    commit=function*(){(yield* runSteps(db,'INSERT INTO social_blocks VALUES(?,?)',id,target));(yield* runSteps(db,'DELETE FROM friends WHERE (sender=? AND recipient=?) OR (sender=? AND recipient=?)',id,target,target,id));};break;
   }
   case 'social_unblock':
    if(!validId(op.target)||!(yield* oneSteps(db,'SELECT 1 FROM social_blocks WHERE blocker=? AND target=?',id,op.target)))fail('not_blocked');
    commit=function*(){return (yield* runSteps(db,'DELETE FROM social_blocks WHERE blocker=? AND target=?',id,op.target));};break;
   case 'social_report':{
    const target=(yield* targetProfileSteps(db,id,op.target));
    if(!['nickname','harassment','cheating','other'].includes(op.reason))fail('invalid_report_reason');
    if((yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM social_reports WHERE reporter=? AND day=?',id,day))>=5)fail('report_limit');
    if((yield* oneSteps(db,'SELECT 1 FROM social_reports WHERE reporter=? AND target=? AND day=?',id,target,day)))fail('report_exists');
    commit=function*(){return (yield* runSteps(db,'INSERT INTO social_reports(id,reporter,target,reason,day,created) VALUES(?,?,?,?,?,?)',randomUUID(),id,target,op.reason,day,now));};break;
   }
   case 'friend_request':{
    const target=(yield* targetProfileSteps(db,id,op.target));
    if((yield* blockedSteps(db,id,target)))fail('invalid_target');
    if((yield* relationSteps(db,id,target)))fail('friend_exists',409);
    for(const player of [id,target])if((yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM friends WHERE sender=? OR recipient=?',player,player))>=100)fail('friend_limit');
    commit=function*(){return (yield* runSteps(db,'INSERT INTO friends(sender,recipient) VALUES(?,?)',id,target));};break;
   }
   case 'friend_accept':{
    const target=(yield* targetProfileSteps(db,id,op.target));
    if((yield* blockedSteps(db,id,target)))fail('invalid_target');
    const r=(yield* relationSteps(db,id,target));
    if(!r||r.sender!==target||r.recipient!==id||r.accepted)fail('invalid_friend_request');
    commit=function*(){return (yield* runSteps(db,'UPDATE friends SET accepted=1 WHERE sender=? AND recipient=?',target,id));};break;
   }
   case 'friend_remove':{
    const target=(yield* targetProfileSteps(db,id,op.target));
    if(!(yield* relationSteps(db,id,target)))fail('invalid_friend_request');
    commit=function*(){return (yield* runSteps(db,'DELETE FROM friends WHERE (sender=? AND recipient=?) OR (sender=? AND recipient=?)',id,target,target,id));};break;
   }
   case 'guild_create':{
    if((yield* memberSteps(db,id)))fail('already_in_guild');
    if(!validName(op.name))fail('invalid_guild_name');
    if((yield* oneSteps(db,'SELECT 1 FROM guilds WHERE name=?',op.name)))fail('guild_name_taken',409);
    const guild=randomUUID();
    commit=function*(){
     (yield* runSteps(db,'INSERT INTO guilds(id,name) VALUES(?,?)',guild,op.name));
     (yield* runSteps(db,'DELETE FROM guild_requests WHERE player_id=?',id));
     (yield* runSteps(db,"INSERT INTO guild_members(player_id,guild_id,role) VALUES(?,?,'leader')",id,guild));
    };break;
   }
   case 'guild_apply':{
    if((yield* memberSteps(db,id)))fail('already_in_guild');
    if(!validId(op.guild)||!(yield* oneSteps(db,'SELECT 1 FROM guilds WHERE id=?',op.guild)))fail('invalid_guild');
    if((yield* oneSteps(db,'SELECT 1 FROM guild_requests WHERE player_id=?',id)))fail('application_exists');
    if((yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM guild_requests WHERE guild_id=?',op.guild))>=30)fail('application_limit');
    commit=function*(){return (yield* runSteps(db,'INSERT INTO guild_requests VALUES(?,?)',id,op.guild));};break;
   }
   case 'guild_cancel':
    if(!(yield* oneSteps(db,'SELECT 1 FROM guild_requests WHERE player_id=?',id)))fail('invalid_application');
    commit=function*(){return (yield* runSteps(db,'DELETE FROM guild_requests WHERE player_id=?',id));};break;
   case 'guild_accept':case 'guild_reject':{
    const m=(yield* guildAuthoritySteps(db,id)),target=(yield* targetProfileSteps(db,id,op.target));
    if(!(yield* oneSteps(db,'SELECT 1 FROM guild_requests WHERE player_id=? AND guild_id=?',target,m.guild_id))||(yield* memberSteps(db,target)))fail('invalid_application');
    if(op.op==='guild_accept'&&(yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM guild_members WHERE guild_id=?',m.guild_id))>=30)fail('guild_full');
    commit=function*(){
     (yield* runSteps(db,'DELETE FROM guild_requests WHERE player_id=?',target));
     if(op.op==='guild_accept')(yield* runSteps(db,"INSERT INTO guild_members(player_id,guild_id,role) VALUES(?,?,'member')",target,m.guild_id));
    };break;
   }
   case 'guild_role':case 'guild_transfer':case 'guild_kick':{
    const m=(yield* guildAuthoritySteps(db,id,op.op!=='guild_kick')),target=(yield* targetProfileSteps(db,id,op.target)),t=(yield* memberSteps(db,target));
    if(!t||t.guild_id!==m.guild_id||t.role==='leader')fail('invalid_guild_member');
    if(op.op==='guild_kick'){
     if(m.role==='officer'&&t.role!=='member')fail('guild_forbidden',403);
     commit=function*(){return (yield* runSteps(db,'DELETE FROM guild_members WHERE player_id=?',target));};
    }else if(op.op==='guild_role'){
     if(!['member','officer'].includes(op.role)||op.role===t.role)fail('invalid_guild_role');
     commit=function*(){return (yield* runSteps(db,'UPDATE guild_members SET role=? WHERE player_id=?',op.role,target));};
    }else{
     commit=function*(){
      (yield* runSteps(db,"UPDATE guild_members SET role='member' WHERE player_id=?",id));
      (yield* runSteps(db,"UPDATE guild_members SET role='leader' WHERE player_id=?",target));
     };
    }break;
   }
   case 'guild_leave':{
    const m=(yield* memberSteps(db,id));
    if(!m)fail('guild_required');
    if(m.role==='leader'&&(yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM guild_members WHERE guild_id=?',m.guild_id))>1)fail('transfer_leadership_first');
    commit=function*(){
     (yield* runSteps(db,'DELETE FROM guild_members WHERE player_id=?',id));
     if(m.role==='leader'){
      (yield* runSteps(db,'DELETE FROM guild_requests WHERE guild_id=?',m.guild_id));
      (yield* runSteps(db,'DELETE FROM guilds WHERE id=?',m.guild_id));
     }
    };break;
   }
   case 'guild_contribute':{
    const m=(yield* memberSteps(db,id));
    if(!m)fail('guild_required');
    // Once per player per UTC day even after changing guilds.
    if((yield* oneSteps(db,'SELECT 1 FROM guild_daily WHERE player_id=? AND day=?',id,day)))fail('contribution_used');
    request={op:'guild_donate'};
    commit=function*(){
     (yield* runSteps(db,'INSERT INTO guild_daily VALUES(?,?)',id,day));
     (yield* runSteps(db,'UPDATE guild_members SET contributed=contributed+100,last_day=? WHERE player_id=?',day,id));
     (yield* runSteps(db,'UPDATE guilds SET points=points+100 WHERE id=?',m.guild_id));
    };break;
   }
   case 'defense_set':
    if(!Array.isArray(op.ids)||op.ids.length!==4||new Set(op.ids).size!==4||op.ids.some(x=>!Number.isInteger(x)||x<0||x>13))fail('invalid_formation');
    request={op:'defense_snapshot',ids:op.ids};
    commit=function*(next){return (yield* runSteps(db,'UPDATE social_profiles SET defense=? WHERE player_id=?',JSON.stringify({ids:next.result.result.ids,units:next.result.result.defense}),id));};
    break;
   case 'arena_match':{
    if(op.season!==season)fail('season_conflict',409);
    if(!me.defense)fail('defense_required');
    if((yield* countSteps(db,'SELECT (yield* countSteps(*)) AS n FROM arena_matches WHERE attacker=? AND day=?',id,day))>=5)fail('arena_daily_limit');
    const r=(yield* ratingSteps(db,id,season));
    const candidates=(yield* allSteps(db,`SELECT p.player_id,p.nickname,p.defense,COALESCE(r.rating,1000) AS rating FROM social_profiles p LEFT JOIN arena_ratings r ON r.player_id=p.player_id AND r.season=? WHERE p.visible=1 AND p.defense IS NOT NULL AND p.player_id<>? AND ${excludeBlocked} AND NOT EXISTS(SELECT 1 FROM arena_matches m WHERE m.day=? AND ((m.attacker=? AND m.defender=p.player_id) OR (m.defender=? AND m.attacker=p.player_id))) ORDER BY abs(COALESCE(r.rating,1000)-?),p.player_id LIMIT 5`,season,id,id,id,day,id,id,r.rating));
    if(!candidates.length)fail('no_opponent');
    const opponent=candidates[randomInt(candidates.length)],other=(yield* ratingSteps(db,opponent.player_id,season));
    request={op:'arena_battle',defense:JSON.parse(opponent.defense).units,seed:randomInt(1,2147483647)};
    commit=function*(next){
     const battle=next.result.result,outcome=battle.outcome;
     if(!['Vitória','Derrota','Empate'].includes(outcome))fail('invalid_battle',500);
     const score=outcome==='Vitória'?1:outcome==='Empate'?0.5:0;
     const expected=1/(1+10**((other.rating-r.rating)/400));
     let delta=Math.round(32*(score-expected));
     delta=Math.max(-r.rating,other.rating-3000,Math.min(3000-r.rating,other.rating,delta));
     const reverse=outcome==='Vitória'?'Derrota':outcome==='Derrota'?'Vitória':'Empate';
     (yield* setRatingSteps(db,season,id,r,delta,outcome));
     (yield* setRatingSteps(db,season,opponent.player_id,other,-delta,reverse));
     const match=randomUUID();
     (yield* runSteps(db,'INSERT INTO arena_matches VALUES(?,?,?,?,?,?,?,?)',match,season,day,id,opponent.player_id,outcome,delta,now));
     result={...battle,match_id:match,season,opponent:opponent.nickname,rating:r.rating+delta,delta,reward:'Arena • '+(delta>=0?'+':'')+delta+' pontos'};
     result.waves[0].reward=result.reward;
    };break;
   }
   default:fail('unknown_action');
  }
 }
 return {request,commit:next=>runFlow(db,commit(next)),getResult:next=>op.op==='arena_match'?result:op.op==='defense_set'?{defense:next.result.result.ids}:op.op==='guild_contribute'?next.result.result:{}};
}

export function updatePublic(db,...args){return runFlow(db,updatePublicSteps(db,...args));}
export function socialView(db,...args){return runFlow(db,socialViewSteps(db,...args));}
export function planSocial(db,...args){return runFlow(db,planSocialSteps(db,...args));}
