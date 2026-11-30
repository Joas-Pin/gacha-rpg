// Evidence checker, never deploys. Manual attestations are not independent audits.
import {readFileSync,realpathSync} from 'node:fs';
import {resolve,relative,isAbsolute} from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

const sha=b=>createHash('sha256').update(b).digest('hex');
const number=x=>typeof x==='number'&&Number.isFinite(x)&&x>=0;
export function evaluate(policy,evidence,commit,readEvidence,committedLockSha=null,committedBuildFiles=null){
 const failures=[];
 const require=(test,code)=>{if(!test)failures.push(code);};
 require(evidence?.commit===commit,'commit_mismatch');
 require(evidence?.policy_version===policy.version,'policy_mismatch');
 const load=(name)=>{
  const item=evidence?.artifacts?.[name];
  try{
   if(!item||typeof item.path!=='string'||!/^[a-f0-9]{64}$/.test(item.sha256))throw Error();
   const bytes=readEvidence(item.path);
   if(sha(bytes)!==item.sha256)throw Error();
   return JSON.parse(bytes.toString('utf8'));
  }catch{failures.push('missing_or_invalid_evidence:'+name);return {};}
 };
 const ci=load('ci'),bench=load('benchmark'),recovery=load('recovery'),review=load('review');
 require(ci.commit===commit&&['game','android','live'].every(k=>ci[k]==='success'),'ci_not_approved');
 require(bench.commit===commit&&bench.backend==='postgres'&&number(bench.target_duration_s)&&bench.target_duration_s>=policy.min_soak_seconds&&number(bench.elapsed_s)&&bench.elapsed_s>=policy.min_soak_seconds&&number(bench.completed)&&bench.completed>=policy.min_completed&&number(bench.battles_per_s)&&bench.battles_per_s>=policy.min_battles_per_s&&number(bench.end_to_end?.p95_ms)&&bench.end_to_end.p95_ms<=policy.max_p95_ms&&Array.isArray(bench.failures)&&bench.failures.length===0&&Array.isArray(bench.replicas)&&['api-a','api-b'].every(k=>bench.replicas.includes(k)),'soak_thresholds_not_met');
 require(number(bench.status?.['200'])&&bench.status['200']>=bench.completed&&Object.entries(bench.status||{}).every(([code,n])=>number(n)&&((/^2\d\d$/.test(code)||code==='429')||n===0)),'unexpected_http_failures');
 require(recovery.commit===commit&&recovery.verified===true&&number(recovery.rto_seconds)&&recovery.rto_seconds<=policy.max_rto_seconds&&number(recovery.rpo_seconds)&&recovery.rpo_seconds<=policy.max_rpo_seconds,'recovery_thresholds_not_met');
 if(policy.require_committed_lockfile){
  const supply=load('supply_chain');
  require(typeof committedLockSha==='string'&&/^[a-f0-9]{64}$/.test(committedLockSha),'committed_lockfile_required');
  require(supply.commit===commit&&supply.committed_lockfile===true&&supply.lock_sha256===committedLockSha&&supply.audit_exit===0&&supply.high===0&&supply.critical===0&&/^[a-f0-9]{64}$/.test(supply.audit_sha256||'')&&/^[a-f0-9]{64}$/.test(supply.sbom_sha256||''),'supply_chain_not_approved');
 }
 if(policy.require_immutable_build_inputs){
  const build=load('build_chain');
  const expected=committedBuildFiles&&Object.keys(committedBuildFiles);
  require(build.commit===commit&&build.committed===true&&build.actions_pinned===true&&build.images_digest_pinned===true&&build.python_hash_locked===true,'immutable_build_inputs_required');
  require(!!expected?.length&&expected.includes('server/scale/requirements.lock')&&expected.includes('server/Dockerfile')&&expected.length===Object.keys(build.files||{}).length&&expected.every(path=>/^[a-f0-9]{64}$/.test(committedBuildFiles[path])&&build.files?.[path]===committedBuildFiles[path]),'build_input_hash_mismatch');
 }
 require(review.commit===commit,'review_commit_mismatch');
 for(const name of policy.manual)require(review[name]?.approved===true&&typeof review[name]?.reviewer==='string'&&review[name].reviewer.trim().length>0&&typeof review[name]?.reference==='string'&&review[name].reference.trim().length>0,'review_required:'+name);
 return {ok:failures.length===0,commit,failures,meaning:'Evidence checklist only; does not verify the truth of human attestations or authorize deployment.'};
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 try{
  const root=realpathSync(process.argv[2]||'.');
  const manifest=JSON.parse(readFileSync(resolve(root,'evidence.json'),'utf8'));
  const policy=JSON.parse(readFileSync(new URL('../infra/production-release-policy.json',import.meta.url),'utf8'));
  const commit=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim();
  let lockSha=null;
  if(policy.require_committed_lockfile){
   try{
    const lock=execFileSync('git',['show',commit+':server/native/package-lock.json'],{stdio:['ignore','pipe','ignore']});
    const parsed=JSON.parse(lock.toString('utf8'));
    if(parsed.lockfileVersion!==3||!parsed.packages||!parsed.packages['node_modules/pg']||!parsed.packages['node_modules/redis']||Object.entries(parsed.packages).some(([k,v])=>k&&(!v.integrity||!v.resolved)))throw Error('invalid_lock');
    lockSha=sha(lock);
   }catch{}
  }
  let buildFiles=null;
  if(policy.require_immutable_build_inputs){
   try{
    const tracked=execFileSync('git',['ls-tree','-r','--name-only',commit],{encoding:'utf8'}).trim().split('\n');
    const paths=tracked.filter(p=>p==='server/Dockerfile'||/^compose[^/]*\.yaml$/.test(p)||/^\.github\/workflows\/[^/]+\.ya?ml$/.test(p)||p==='server/scale/requirements.txt'||p==='server/scale/requirements.lock');
    const files={};
    for(const path of paths){
     const data=execFileSync('git',['show',commit+':'+path]);const text=data.toString('utf8');
     if(path==='server/Dockerfile'){
      for(const m of text.matchAll(/^FROM\s+(\S+)/gmi))if(/[:/@]/.test(m[1])&&!/@sha256:[a-f0-9]{64}$/.test(m[1]))throw Error('image_not_pinned');
     }else if(path.startsWith('compose')){
      for(const m of text.matchAll(/^\s*image:\s+(\S+)/gm))if(!/@sha256:[a-f0-9]{64}$/.test(m[1]))throw Error('image_not_pinned');
     }else if(path.startsWith('.github/workflows/')){
      for(const m of text.matchAll(/^\s*(?:-\s*)?uses:\s*(\S+)/gm))if(!m[1].startsWith('./')&&!/@[a-f0-9]{40}$/.test(m[1]))throw Error('action_not_pinned');
     }else if(path.endsWith('requirements.lock')){
      for(const line of text.split('\n').map(x=>x.trim()).filter(x=>x&&!x.startsWith('#')))if(!/^[A-Za-z0-9_.-]+==[A-Za-z0-9_.-]+(?: --hash=sha256:[a-f0-9]{64})+$/.test(line))throw Error('invalid_hash_lock');
     }
     files[path]=sha(data);
    }
    buildFiles=files;
   }catch{}
  }
  const report=evaluate(policy,manifest,commit,path=>{
   if(isAbsolute(path))throw Error('absolute_path');
   const file=realpathSync(resolve(root,path)),rel=relative(root,file);
   if(rel.startsWith('..')||isAbsolute(rel))throw Error('outside_evidence_directory');
   return readFileSync(file);
  },lockSha,buildFiles);
  console.log(JSON.stringify(report,null,2));
  if(!report.ok)process.exitCode=1;
 }catch{console.error('release_gate_blocked:missing_or_invalid_evidence');process.exitCode=1;}
}
