import { DatabaseSync } from 'node:sqlite';
import { resolve,join } from 'node:path';
import { existsSync } from 'node:fs';
const path=join(resolve(process.env.DATA_DIR||'server-data'),'astral.sqlite');
try{
 if(!existsSync(path))throw Error('database_missing');
 const [command,id,status]=process.argv.slice(2);
 const db=new DatabaseSync(path);
 try{
  db.exec('PRAGMA busy_timeout=5000');
  if(command==='list'){
   console.log(JSON.stringify(db.prepare("SELECT id,reporter,target,reason,created,status FROM social_reports WHERE status='pending' ORDER BY created LIMIT 100").all(),null,2));
  }else if(command==='resolve'&&['reviewed','dismissed'].includes(status)){
   if(db.prepare("UPDATE social_reports SET status=? WHERE id=? AND status='pending'").run(status,id).changes!==1)throw Error('report_not_pending');
   console.log(JSON.stringify({ok:true}));
  }else throw Error('Usage: node server/moderation.mjs list | resolve ID reviewed|dismissed');
 }finally{db.close();}
}catch(err){console.error(err.message);process.exitCode=1;}
