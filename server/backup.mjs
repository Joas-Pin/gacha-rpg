import { DatabaseSync } from 'node:sqlite';
import { resolve,join,dirname } from 'node:path';
import { existsSync,statSync,chmodSync,linkSync,unlinkSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
process.umask(0o077);
const check=path=>{
 const db=new DatabaseSync(path,{readOnly:true});
 try{
  const integrity=db.prepare('PRAGMA integrity_check').all();
  if(integrity.length!==1||integrity[0].integrity_check!=='ok'||db.prepare('PRAGMA foreign_key_check').all().length)throw Error('integrity_failed');
  const schema=db.prepare('PRAGMA user_version').get().user_version;
  if(schema<1||schema>6)throw Error('unsupported_schema');
  const players=db.prepare('SELECT count(*) AS n FROM players').get().n;
  return {ok:true,schema,players,bytes:statSync(path).size};
 }finally{db.close();}
};
try{
 const [command,file]=process.argv.slice(2);
 if(!file||!['backup','verify'].includes(command))throw Error('Usage: node server/backup.mjs backup FILE | verify FILE');
 const dest=resolve(file);
 if(command==='verify')console.log(JSON.stringify(check(dest)));
 else{
  const source=join(resolve(process.env.DATA_DIR||'server-data'),'astral.sqlite');
  if(!existsSync(source)||existsSync(dest))throw Error('source_missing_or_destination_exists');
  const temp=join(dirname(dest),'.astral-backup-'+randomUUID());
  try{
   const db=new DatabaseSync(source);
   try{db.exec('PRAGMA busy_timeout=5000');db.prepare('VACUUM INTO ?').run(temp);}finally{db.close();}
   chmodSync(temp,0o600);
   const info=check(temp);
   linkSync(temp,dest); // no overwrite, even if a second operator wins the race
   console.log(JSON.stringify(info));
  }finally{if(existsSync(temp))unlinkSync(temp);}
 }
}catch(err){console.error(err.message);process.exitCode=1;}
