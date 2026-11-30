// CI-only synthetic players against the isolated loopback scale project.
const base=process.env.ASTRAL_FIXTURE_URL||'http://127.0.0.1:8791';
if(!/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+$/.test(base))throw Error('loopback_only');
import { randomUUID } from 'node:crypto';
const wait=ms=>new Promise(r=>setTimeout(r,ms));
async function post(path,body,token,key){
 await wait(550);
 const r=await fetch(base+path,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{}),...(key?{'idempotency-key':key}:{})},body:JSON.stringify(body),signal:AbortSignal.timeout(30000)});
 if(!r.ok)throw Error('fixture_http_'+r.status);
 const d=await r.json();if(!d.ok)throw Error('fixture_action_failed');return d;
}
const a=await post('/v1/account/register',{username:'scale_fixture_a',password:'synthetic-ci-password-a'});
const b=await post('/v1/account/register',{username:'scale_fixture_b',password:'synthetic-ci-password-b'});
async function act(c,body){const d=await post('/v1/action',{...body,revision:c.revision},c.token,randomUUID());c.revision=d.revision;return d;}
await act(a,{op:'social_join',nickname:'Scale Alpha'});
await act(b,{op:'social_join',nickname:'Scale Beta'});
await act(a,{op:'friend_request',target:b.player_id});
await act(b,{op:'friend_accept',target:a.player_id});
await act(a,{op:'guild_create',name:'Scale Guild'});
const guild=(await (await fetch(base+'/v1/social',{headers:{authorization:'Bearer '+a.token}})).json()).social.guild.id;
await act(b,{op:'guild_apply',guild});
await act(a,{op:'guild_accept',target:b.player_id});
await act(a,{op:'guild_contribute'});
await act(a,{op:'defense_set',ids:[1,0,2,3]});
await act(b,{op:'defense_set',ids:[1,0,2,3]});
const season=(await (await fetch(base+'/v1/social',{headers:{authorization:'Bearer '+a.token}})).json()).social.season;
await act(a,{op:'arena_match',season});
await act(a,{op:'social_report',target:b.player_id,reason:'other'});
await act(a,{op:'social_block',target:b.player_id});
console.log(a.player_id);
