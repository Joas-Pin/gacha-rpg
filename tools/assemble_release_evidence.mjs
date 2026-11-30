// Assemble a manifest from actual private evidence files. Does not invent results.
import {readFileSync,realpathSync,writeFileSync} from 'node:fs';
import {resolve,dirname} from 'node:path';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const sha=bytes=>createHash('sha256').update(bytes).digest('hex');
const names={ci:'ci.json',benchmark:'benchmark.json',recovery:'recovery.json',review:'review.json',supply_chain:'supply-chain.json',build_chain:'build-chain.json'};
export function assemble(policy,commit,read){
 if(!/^[a-f0-9]{40}$/.test(commit))throw Error('invalid_commit');
 const artifacts={};
 for(const [key,path] of Object.entries(names)){
  if(key==='supply_chain'&&!policy.require_committed_lockfile)continue;
  if(key==='build_chain'&&!policy.require_immutable_build_inputs)continue;
  const bytes=read(path),value=JSON.parse(bytes.toString('utf8'));
  if(value.commit!==commit)throw Error('evidence_commit_mismatch:'+key);
  artifacts[key]={path,sha256:sha(bytes)};
 }
 return {commit,policy_version:policy.version,artifacts};
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 try{
  const dir=realpathSync(process.argv[2]||'release-evidence');
  const policy=JSON.parse(readFileSync(new URL('../infra/production-release-policy.json',import.meta.url),'utf8'));
  const commit=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim();
  const manifest=assemble(policy,commit,path=>{
   const file=realpathSync(resolve(dir,path));if(dirname(file)!==dir)throw Error('outside_evidence_directory');
   return readFileSync(file);
  });
  writeFileSync(resolve(dir,'evidence.json'),JSON.stringify(manifest,null,2)+'\n',{flag:'wx',mode:0o600});
  console.log('Manifest assembled; run release_gate.mjs separately.');
 }catch(err){console.error('evidence_assembly_failed:'+err.message);process.exitCode=1;}
}
