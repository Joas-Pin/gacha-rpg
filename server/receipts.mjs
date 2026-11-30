// Full recent receipts plus permanent, compact key/fingerprint tombstones.
// Call inside the same transaction as the successful mutation.
export const FULL_RECEIPTS=256;
export function findReceipt(db,id,key){
 const full=db.prepare('SELECT fingerprint,response FROM receipts WHERE player_id=? AND key=?').get(id,key);
 if(full)return {...full,compacted:false};
 const old=db.prepare('SELECT fingerprint FROM receipt_tombstones WHERE player_id=? AND key=?').get(id,key);
 return old?{...old,compacted:true}:null;
}
export function saveReceipt(db,id,key,fingerprint,response){
 db.prepare('INSERT INTO receipts(player_id,key,fingerprint,response) VALUES(?,?,?,?)').run(id,key,fingerprint,JSON.stringify(response));
 const excess=db.prepare('SELECT count(*) AS n FROM receipts WHERE player_id=?').get(id).n-FULL_RECEIPTS;
 if(excess<=0)return;
 // SQLite rowid gives insertion order. No reuse or deletion of old keys.
 const old=db.prepare('SELECT rowid,key,fingerprint FROM receipts WHERE player_id=? ORDER BY rowid LIMIT ?').all(id,excess);
 const insert=db.prepare('INSERT INTO receipt_tombstones VALUES(?,?,?)'),del=db.prepare('DELETE FROM receipts WHERE rowid=?');
 for(const r of old){insert.run(id,r.key,r.fingerprint);del.run(r.rowid);}
}
