import {test} from 'node:test';
import assert from 'node:assert/strict';
import {selectCi} from './collect_ci_evidence.mjs';
const commit='a'.repeat(40);
const run=(name,id,changes={})=>({name,id,head_sha:commit,head_branch:'main',event:'push',status:'completed',conclusion:'success',created_at:'2026-01-01T00:00:00Z',...changes});
test('select only exact main commit and latest workflow attempt',()=>{
 const runs=[run('Game CI',1),run('Android debug APK',2),run('Live Service CI',3),run('Live Service CI',4,{head_sha:'b'.repeat(40)}),run('Game CI',5,{event:'pull_request'}),run('Android debug APK',6,{status:'in_progress'})];
 const result=selectCi(runs,commit);
 assert.equal(result.game,'success');assert.equal(result.live,'success');assert.equal(result.android,'pending');assert.equal(result.runs.android.id,6);
 assert.equal(selectCi([],commit).game,'pending');
});
