import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {readFileSync,writeFileSync} from 'node:fs';
const url='http://127.0.0.1:8792';
const [mode,file,expectedId]=process.argv.slice(2);
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const replicas=new Set();
let nextAt=0;
async function request(path,{body,token,key,immediate=false}={}){
 if(!immediate){const slot=Math.max(Date.now(),nextAt);nextAt=slot+550;await sleep(Math.max(0,slot-Date.now()));}
 const r=await fetch(url+path,{method:body!==undefined?'POST':'GET',headers:{...(body!==undefined?{'content-type':'application/json'}:{}),...(token?{authorization:'Bearer '+token}:{}),...(key?{'idempotency-key':key}:{})},...(body!==undefined?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(35000)});
 const replica=r.headers.get('x-astral-replica');if(replica)replicas.add(replica);
 let data;try{data=await r.json();}catch{throw Error('non_json_response:'+r.status+':'+path.split('?')[0]);}
 return {status:r.status,data};
}
function success(r,status=200){assert.equal(r.status,status,'HTTP '+r.status+' '+(r.data?.error||''));assert.equal(r.data.ok,true);return r.data;}
async function login(which){return success(await request('/v1/account/login',{body:{username:'scale_fixture_'+which,password:'synthetic-ci-password-'+which}}));}
async function poll(id,token){
 for(let i=0;i<45;i++){
  const r=await request('/v1/jobs/'+id,{token});
  if(r.status!==202&&![429,503].includes(r.status))return r;
  await sleep(500);
 }
 throw Error('job_poll_deadline');
}
if(mode==='prepare'){
 const health=success(await request('/health'));
 assert.equal(health.backend,'postgres');assert.equal(health.async_actions,true);
 const a=await login('a'),b=await login('b');
 assert.equal(a.player_id,expectedId);assert.equal(a.async_actions,true);
 const social=success(await request('/v1/social',{token:a.token})).social;
 assert.equal(social.guild.name,'Scale Guild');
 assert.equal(social.guild.points,100);
 assert.equal(social.blocks[0].id,b.player_id);
 const query=success(await request('/v1/social?q=Scale',{token:a.token})).social;
 assert.ok(!query.players.some(p=>p.id===b.player_id));
 // Existing synchronous route remains compatible and idempotent.
 const syncKey=randomUUID(),syncBody={op:'upgrade',id:0,kind:'level',revision:a.revision};
 const sync=success(await request('/v1/action',{body:syncBody,token:a.token,key:syncKey}));
 const replay=success(await request('/v1/action',{body:syncBody,token:a.token,key:syncKey}));
 assert.deepEqual(sync,replay);assert.equal(sync.revision,a.revision+1);
 const before=sync.profile;
 const key=randomUUID(),body={op:'battle',stage:1,revision:sync.revision};
 const both=await Promise.all([request('/v1/jobs',{body,token:a.token,key,immediate:true}),request('/v1/jobs',{body,token:a.token,key,immediate:true})]);
 assert.ok(both.every(r=>r.status===202&&r.data.job_id&&r.data.uncertain));
 assert.equal(both[0].data.job_id,both[1].data.job_id);
 const id=both[0].data.job_id;
 assert.equal((await request('/v1/jobs/'+id,{token:b.token})).status,404);
 assert.equal((await request('/v1/jobs/'+id)).status,401);
 assert.equal((await request('/v1/jobs',{body:{...body,stage:2},token:a.token,key})).data.error,'idempotency_conflict');
 assert.equal((await request('/v1/action',{body,token:a.token,key})).status,202);
 assert.equal(success(await request('/v1/profile',{token:a.token})).revision,sync.revision);
 assert.equal(replicas.size,2,'both gateway replicas must respond');
 // Local disposable fixture; tokens are stored only in a private temp file.
 writeFileSync(file,JSON.stringify({a:{token:a.token,id:a.player_id,revision:sync.revision},b:{token:b.token,id:b.player_id,revision:b.revision},id,key,body,before}),{mode:0o600});
 console.log('Migrated account, social state, two replicas and durable duplicate admission verified');
}else if(mode==='finish'){
 const f=JSON.parse(readFileSync(file,'utf8'));
 const a=f.a,b=f.b;
 const battle=success(await poll(f.id,a.token));
 assert.equal(battle.revision,a.revision+1);assert.ok(battle.result.waves.length);
 assert.deepEqual(success(await request('/v1/jobs',{body:f.body,token:a.token,key:f.key})),battle);
 assert.deepEqual(success(await request('/v1/action',{body:f.body,token:a.token,key:f.key})),battle);
 const current=success(await request('/v1/profile',{token:a.token}));
 assert.equal(current.revision,battle.revision);
 // Same expected revision, distinct command keys: exactly one mutation.
 const jobs=await Promise.all([0,1].map(id=>request('/v1/jobs',{body:{op:'upgrade',id,kind:'level',revision:b.revision},token:b.token,key:randomUUID(),immediate:true})));
 const outcomes=await Promise.all(jobs.map(r=>r.status===202?poll(r.data.job_id,b.token):r));
 assert.deepEqual(outcomes.map(r=>r.status).sort(),[200,409]);
 assert.equal(outcomes.find(r=>r.status===409).data.error,'revision_conflict');
 assert.equal(success(await request('/v1/profile',{token:b.token})).revision,b.revision+1);
 assert.equal(replicas.size,2);
 console.log('Expired lease recovery, duplicate receipt and competing revisions verified');
}else if(mode==='social'){
 const a=await login('a'),b=await login('b');
 const c=success(await request('/v1/account/register',{body:{username:'scale_fixture_c',password:'synthetic-ci-password-c'}}),201);
 async function act(who,inputs){
  const r=await request('/v1/action',{body:{...inputs,revision:who.revision},token:who.token,key:randomUUID()});
  const result=success(r);who.revision=result.revision;return result;
 }
 const duplicate=await request('/v1/action',{body:{op:'social_join',nickname:'scale alpha',revision:c.revision},token:c.token,key:randomUUID()});
 assert.equal(duplicate.status,409);assert.equal(duplicate.data.error,'nickname_taken');
 await act(c,{op:'social_join',nickname:'Scale Gamma'});
 const av=success(await request('/v1/social',{token:a.token})).social;
 await act(c,{op:'guild_apply',guild:av.guild.id});
 await act(a,{op:'guild_accept',target:c.player_id});
 await act(c,{op:'guild_contribute'});
 const cv=success(await request('/v1/social',{token:c.token})).social;
 assert.equal(cv.guild.points,200);
 assert.equal(cv.membership.role,'member');
 await act(c,{op:'defense_set',ids:[1,0,2,3]});
 const prior=success(await request('/v1/social',{token:c.token})).social;
 const key=randomUUID(),body={op:'arena_match',season:prior.season,revision:c.revision};
 const r=await request('/v1/jobs',{body,token:c.token,key});
 assert.equal(r.status,202);
 const battle=success(await poll(r.data.job_id,c.token));
 assert.equal(battle.result.mode,'arena');
 assert.ok(battle.result.waves.length);
 assert.deepEqual(success(await request('/v1/action',{body,token:c.token,key})),battle);
 const ratings=[];
 for(const player of [a,b,c])ratings.push(success(await request('/v1/social',{token:player.token})).social.arena.rating);
 assert.equal(ratings.reduce((sum,x)=>sum+x,0),3000);
 console.log('Case-insensitive nickname, guild transactions and cross-player arena rating conservation verified');
}else if(mode==='replicas'){
 for(let i=0;i<30&&replicas.size<2;i++){
  try{success(await request('/health'));}catch{}
  await sleep(500);
 }
 assert.equal(replicas.size,2,'recreated replica did not rejoin gateway');
 console.log('Both API replicas recovered without restarting gateway');
}else throw Error('usage: authority_http_test.mjs prepare|finish|social FILE [PLAYER_UUID]');
