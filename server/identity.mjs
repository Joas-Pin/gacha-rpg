import {runFlow,transactionSteps} from './flow.mjs';
import { randomBytes, randomUUID, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { digest } from './store.mjs';
const derive=promisify(scrypt);
const params={N:32768,r:8,p:3,maxmem:64*1024*1024};
const ACCESS_TTL=15*60*1000, REFRESH_TTL=30*24*60*60*1000;
const DUMMY_SALT='0'.repeat(32);
export class IdentityError extends Error {
  constructor(status,code){super(code);this.status=status;}
}
export function credentials(body){
  const username=typeof body.username==='string'?body.username.trim().toLowerCase():'';
  const password=body.password;
  if(!/^[a-z0-9_]{3,32}$/.test(username)||typeof password!=='string'||password.length<12||Buffer.byteLength(password,'utf8')>256)
    throw new IdentityError(400,'invalid_credentials_format');
  return {username,password};
}
export async function passwordHash(password){
  const salt=randomBytes(16).toString('hex');
  return 'scrypt-v1$'+salt+'$'+(await derive(password,salt,64,params)).toString('hex');
}
export async function verifyPassword(password,stored){
  const parts=String(stored||'').split('$');
  const valid=parts.length===3&&parts[0]==='scrypt-v1'&&/^[a-f0-9]{32}$/.test(parts[1])&&/^[a-f0-9]{128}$/.test(parts[2]);
  const actual=await derive(password,valid?parts[1]:DUMMY_SALT,64,params);
  return timingSafeEqual(actual,Buffer.from(valid?parts[2]:'0'.repeat(128),'hex'))&&valid;
}
export const recoveryCode=()=>randomBytes(32).toString('hex');
export function tokenFormat(value){return typeof value==='string'&&/^[a-f0-9]{64}$/.test(value);}
function* revokePlayerSteps(db,id){
  (yield db.prepare('DELETE FROM sessions WHERE player_id=?').run(id));
  (yield db.prepare('DELETE FROM refresh_tokens WHERE player_id=?').run(id));
}
function* revokeFamilySteps(db,family){
  (yield db.prepare('DELETE FROM sessions WHERE family=?').run(family));
  (yield db.prepare('DELETE FROM refresh_tokens WHERE family=?').run(family));
}
function* issueSteps(db,id,family=randomUUID(),deadline=Date.now()+REFRESH_TTL){
  const token=randomBytes(32).toString('hex'),refresh_token=randomBytes(32).toString('hex'),expires_at=Math.min(Date.now()+ACCESS_TTL,deadline);
  (yield db.prepare('INSERT INTO sessions(token_hash,player_id,expires,family) VALUES(?,?,?,?)').run(digest(token),id,expires_at,family));
  (yield db.prepare('INSERT INTO refresh_tokens(token_hash,player_id,family,expires) VALUES(?,?,?,?)').run(digest(refresh_token),id,family,deadline));
  return {token,refresh_token,expires_at,refresh_expires_at:deadline,player_id:id};
}
function* rotateSteps(db,value){
  if(!tokenFormat(value))throw new IdentityError(401,'unauthorized');
  const outcome=(yield* transactionSteps(db,function*(){
    const row=(yield db.prepare('SELECT * FROM refresh_tokens WHERE token_hash=?').get(digest(value)));
    if(!row)return null;
    if(row.used||row.expires<=Date.now()){(yield* revokeFamilySteps(db,row.family));return null;}
    (yield db.prepare('UPDATE refresh_tokens SET used=1 WHERE token_hash=?').run(row.token_hash));
    (yield db.prepare('DELETE FROM sessions WHERE family=?').run(row.family));
    return (yield* issueSteps(db,row.player_id,row.family,row.expires));
  }));
  if(!outcome)throw new IdentityError(401,'unauthorized');
  return outcome;
}
function* logoutSteps(db,row){
  (yield* transactionSteps(db,function*(){
    if(row.family)(yield* revokeFamilySteps(db,row.family));
    else (yield db.prepare('DELETE FROM sessions WHERE token_hash=?').run(row.tokenHash));
  }));
}

export function revokePlayer(db,...args){return runFlow(db,revokePlayerSteps(db,...args));}
export function issue(db,...args){return runFlow(db,issueSteps(db,...args));}
export function rotate(db,...args){return runFlow(db,rotateSteps(db,...args));}
export function logout(db,...args){return runFlow(db,logoutSteps(db,...args));}
