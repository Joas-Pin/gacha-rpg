import { readFile } from 'node:fs/promises';
import { resolve,join } from 'node:path';
import { openStore } from './store.mjs';
import { loadCatalog,publish,validateCatalog } from './live.mjs';
try{
 const [command,file]=process.argv.slice(2);
 if(command==='validate'&&file)console.log(JSON.stringify(validateCatalog(JSON.parse(await readFile(file,'utf8'))),null,2));
 else if(command==='show'||(command==='publish'&&file)){
  const db=openStore(join(resolve(process.env.DATA_DIR||'server-data'),'astral.sqlite'));
  try{console.log(JSON.stringify(command==='show'?loadCatalog(db):publish(db,JSON.parse(await readFile(file,'utf8'))),null,2));}finally{db.close();}
 }else throw new Error('Usage: node server/admin.mjs validate FILE | publish FILE | show');
}catch(err){console.error(err.message);process.exitCode=1;}
