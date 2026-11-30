// Requires gh authenticated with Actions read access. Never treats PR merge
// test runs or stale commits as release evidence.
import {execFileSync} from 'node:child_process';
import {resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
const names={game:'Game CI',android:'Android debug APK',live:'Live Service CI'};
export function selectCi(runs,commit){
 if(!/^[a-f0-9]{40}$/.test(commit))throw Error('invalid_commit');
 const report={commit,runs:{}};
 for(const [key,name] of Object.entries(names)){
  const latest=runs.filter(r=>r.name===name&&r.head_sha===commit&&r.head_branch==='main'&&['push','workflow_dispatch'].includes(r.event))
   .sort((a,b)=>Date.parse(b.created_at)-Date.parse(a.created_at)||b.id-a.id)[0];
  report[key]=latest?.status==='completed'?latest.conclusion:'pending';
  if(latest)report.runs[key]={id:latest.id,attempt:latest.run_attempt,url:latest.html_url};
 }
 return report;
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 try{
  const repo=process.argv[2];
  if(!/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(repo||''))throw Error('usage: collect_ci_evidence.mjs owner/repo');
  const commit=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim();
  const pages=JSON.parse(execFileSync('gh',['api','--paginate','--slurp','repos/'+repo+'/actions/runs?per_page=100&head_sha='+commit],{encoding:'utf8',maxBuffer:10*1024*1024}));
  const report=selectCi(pages.flatMap(p=>p.workflow_runs),commit);
  console.log(JSON.stringify(report,null,2));
  if(!Object.keys(names).every(k=>report[k]==='success'))process.exitCode=1;
 }catch(err){console.error('ci_evidence_unavailable');process.exitCode=1;}
}
