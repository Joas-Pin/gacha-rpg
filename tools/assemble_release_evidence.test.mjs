import {test} from 'node:test';
import assert from 'node:assert/strict';
import {assemble} from './assemble_release_evidence.mjs';
const commit='a'.repeat(40),policy={version:3,require_committed_lockfile:true,require_immutable_build_inputs:true};
test('manifest requires exact commit on every artifact',()=>{
 const bytes=Buffer.from(JSON.stringify({commit}));
 const report=assemble(policy,commit,()=>bytes);
 assert.equal(Object.keys(report.artifacts).length,6);
 assert.equal(report.artifacts.build_chain.path,'build-chain.json');
 assert.throws(()=>assemble(policy,commit,p=>p==='review.json'?Buffer.from('{}'):bytes),/evidence_commit_mismatch:review/);
 assert.throws(()=>assemble(policy,commit,p=>{if(p==='build-chain.json')throw Error('missing');return bytes;}),/missing/);
});
