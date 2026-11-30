import {runFlow} from './flow.mjs';
// Full recent receipts plus permanent, compact key/fingerprint tombstones.
// Call inside the same transaction as the successful mutation.
export const FULL_RECEIPTS=256;
function* findReceiptSteps(db,id,key){
 const full=(yield db.prepare('SELECT fingerprint,response FROM receipts WHERE player_id=? AND key=?').get(id,key));
 if(full)return {...full,compacted:false};
 const old=(yield db.prepare('SELECT fingerprint FROM receipt_tombstones WHERE player_id=? AND key=?').get(id,key));
 return old?{...old,compacted:true}:null;
}
function* saveReceiptSteps(db,id,key,fingerprint,response){
 (yield db.prepare('INSERT INTO receipts(player_id,key,fingerprint,response) VALUES(?,?,?,?)').run(id,key,fingerprint,JSON.stringify(response)));
 const excess=(yield db.prepare('SELECT count(*) AS n FROM receipts WHERE player_id=?').get(id)).n-FULL_RECEIPTS;
 if(excess<=0)return;
 // SQLite rowid gives insertion order. No reuse or deletion of old keys.
 const old=(yield db.prepare('SELECT rowid,key,fingerprint FROM receipts WHERE player_id=? ORDER BY rowid LIMIT ?').all(id,excess));
 const insert=db.prepare('INSERT INTO receipt_tombstones VALUES(?,?,?)'),del=db.prepare('DELETE FROM receipts WHERE rowid=?');
 for(const r of old){yield insert.run(id,r.key,r.fingerprint);yield del.run(r.rowid);}
}

export function findReceipt(db,...args){return runFlow(db,findReceiptSteps(db,...args));}
export function saveReceipt(db,...args){return runFlow(db,saveReceiptSteps(db,...args));}
