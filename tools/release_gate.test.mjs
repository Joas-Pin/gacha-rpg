import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {evaluate} from './release_gate.mjs';
const policy={version:1,min_soak_seconds:300,min_completed:50,min_battles_per_s:.2,max_p95_ms:6000,max_rto_seconds:300,max_rpo_seconds:3600,manual:['audit']};
const commit='a'.repeat(40);
function fixture(){
 const files=new Map(),artifacts={};
 for(const [name,value] of Object.entries({ci:{commit,game:'success',android:'success',live:'success'},benchmark:{commit,backend:'postgres',target_duration_s:300,elapsed_s:310,completed:100,battles_per_s:.32,end_to_end:{p95_ms:5000},failures:[],replicas:['api-a','api-b'],status:{200:100,202:100}},recovery:{commit,verified:true,rto_seconds:180,rpo_seconds:300},review:{commit,audit:{approved:true,reviewer:'fixture only',reference:'synthetic test'}}})){
  const bytes=Buffer.from(JSON.stringify(value));files.set(name,bytes);artifacts[name]={path:name,sha256:createHash('sha256').update(bytes).digest('hex')};
 }
 return {files,evidence:{commit,policy_version:1,artifacts}};
}
test('gate requires exact evidence and commit, rejects missing/changed artifacts',()=>{
 const f=fixture(),read=p=>f.files.get(p);
 assert.equal(evaluate(policy,f.evidence,commit,read).ok,true);
 assert.equal(evaluate(policy,f.evidence,'b'.repeat(40),read).ok,false);
 f.files.delete('review');assert.equal(evaluate(policy,f.evidence,commit,read).ok,false);
 f.files.set('benchmark',Buffer.from('{}'));assert.equal(evaluate(policy,f.evidence,commit,read).ok,false);
 assert.equal(evaluate(policy,{},commit,read).ok,false);
});
test('attested thresholds still fail when evidence hashes match but results fail',()=>{
 const f=fixture(),bad=Buffer.from(JSON.stringify({commit,verified:true,rto_seconds:301,rpo_seconds:100}));
 f.files.set('recovery',bad);f.evidence.artifacts.recovery.sha256=createHash('sha256').update(bad).digest('hex');
 assert.ok(evaluate(policy,f.evidence,commit,p=>f.files.get(p)).failures.includes('recovery_thresholds_not_met'));
});
test('v2 blocks missing committed lock or mismatched audit evidence',()=>{
 const f=fixture(),p={...policy,version:2,require_committed_lockfile:true},lock='c'.repeat(64);
 f.evidence.policy_version=2;
 const value={commit,committed_lockfile:true,audit_exit:0,high:0,critical:0,lock_sha256:lock,audit_sha256:'d'.repeat(64),sbom_sha256:'e'.repeat(64)};
 const bytes=Buffer.from(JSON.stringify(value));f.files.set('supply',bytes);f.evidence.artifacts.supply_chain={path:'supply',sha256:createHash('sha256').update(bytes).digest('hex')};
 const read=p=>f.files.get(p);
 assert.ok(evaluate(p,f.evidence,commit,read).failures.includes('committed_lockfile_required'));
 assert.equal(evaluate(p,f.evidence,commit,read,'f'.repeat(64)).ok,false);
 assert.equal(evaluate(p,f.evidence,commit,read,lock).ok,true);
});
test('v3 rejects candidate-only build inputs and mismatched committed tree',()=>{
 const f=fixture(),p={...policy,version:3,require_immutable_build_inputs:true};
 f.evidence.policy_version=3;
 const files={'server/Dockerfile':'a'.repeat(64),'server/scale/requirements.lock':'b'.repeat(64)};
 function set(committed){const value={commit,committed,actions_pinned:true,images_digest_pinned:true,python_hash_locked:true,files};const bytes=Buffer.from(JSON.stringify(value));f.files.set('build',bytes);f.evidence.artifacts.build_chain={path:'build',sha256:createHash('sha256').update(bytes).digest('hex')};}
 const read=p=>f.files.get(p);set(false);
 assert.ok(evaluate(p,f.evidence,commit,read,null,files).failures.includes('immutable_build_inputs_required'));
 set(true);assert.equal(evaluate(p,f.evidence,commit,read,null,files).ok,true);
 assert.equal(evaluate(p,f.evidence,commit,read,null,{...files,'server/Dockerfile':'c'.repeat(64)}).ok,false);
 assert.equal(evaluate(p,f.evidence,commit,read,null,null).ok,false);
});
