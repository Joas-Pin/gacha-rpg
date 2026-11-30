import {test} from 'node:test';
import assert from 'node:assert/strict';
import {checkBuild,checkFeature,inviteHash,publicBeta,redeemInvite,requireMember} from './beta.mjs';
import {digest} from '../store.mjs';
const policy={maintenance:0,min_build:39,social:1,arena:1,live:1,feedback:1};
test('closed beta fails closed on missing, invalid or outdated build, maintenance and disabled features',()=>{
 for(const value of [undefined,'38','39.0','39x','-39','9999999'])assert.throws(()=>checkBuild(policy,value),/client_update_required/);
 checkBuild(policy,'39');
 assert.throws(()=>checkBuild({...policy,maintenance:1},'39'),/beta_maintenance/);
 assert.throws(()=>checkFeature({...policy,arena:0},'arena_match'),/feature_disabled/);
 assert.throws(()=>checkFeature({...policy,social:0},'social_join'),/feature_disabled/);
 assert.throws(()=>checkFeature({...policy,live:0},'banner_pull'),/feature_disabled/);
 checkFeature({...policy,arena:0},'battle');
 assert.deepEqual(Object.keys(publicBeta(policy)).sort(),['channel','features','maintenance','min_build','notice_version','ok']);
});
test('invite acknowledgement is explicit and redeem is conditional',async()=>{
 const token='a'.repeat(64);
 assert.throws(()=>inviteHash({invite:token}),/beta_invite_required/);
 assert.throws(()=>inviteHash({invite:token,notice_version:0}),/beta_invite_required/);
 assert.equal(inviteHash({invite:token,notice_version:1}),digest(token));
 let insert=0;
 const db={prepare:sql=>({run:async()=>{if(sql.startsWith('UPDATE'))return {changes:0};insert++;}})};
 await assert.rejects(redeemInvite(db,digest(token),'player',1),/beta_invite_invalid/);
 assert.equal(insert,0);
 const inactive={prepare:()=>({get:async()=>({status:'suspended'})})};
 await assert.rejects(requireMember(inactive,'player'),/beta_access_denied/);
});
