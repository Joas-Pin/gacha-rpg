import { DatabaseSync } from 'node:sqlite';
import { createHash } from 'node:crypto';
export const digest = value => createHash('sha256').update(value).digest('hex');
export const SESSION_TTL = 30 * 24 * 60 * 60 * 1000;
export function openStore(path) {
  const db = new DatabaseSync(path);
  db.exec('PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA busy_timeout=5000;');
  const version = db.prepare('PRAGMA user_version').get().user_version;
  if (version === 0) {
    db.exec(`BEGIN IMMEDIATE;
      CREATE TABLE players(id TEXT PRIMARY KEY, profile TEXT NOT NULL, revision INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE sessions(token_hash TEXT PRIMARY KEY, player_id TEXT NOT NULL REFERENCES players(id), expires INTEGER NOT NULL);
      CREATE TABLE receipts(player_id TEXT NOT NULL REFERENCES players(id), key TEXT NOT NULL, fingerprint TEXT NOT NULL, response TEXT NOT NULL, PRIMARY KEY(player_id,key));
      PRAGMA user_version=1;
      COMMIT;`);
  } else if (version !== 1 && version !== 2 && version !== 3) { db.close(); throw new Error('unsupported_schema'); }
  if (version < 2) {
    transaction(db,()=>{
      db.exec(`ALTER TABLE sessions ADD COLUMN family TEXT;
        CREATE TABLE accounts(player_id TEXT PRIMARY KEY REFERENCES players(id), username TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, recovery_hash TEXT NOT NULL);
        CREATE TABLE refresh_tokens(token_hash TEXT PRIMARY KEY, player_id TEXT NOT NULL REFERENCES players(id), family TEXT NOT NULL, expires INTEGER NOT NULL, used INTEGER NOT NULL DEFAULT 0);
        CREATE INDEX refresh_family ON refresh_tokens(family);
        CREATE INDEX session_family ON sessions(family);
        PRAGMA user_version=2;`);
    });
  }
  if (version < 3) transaction(db,()=>{
    db.exec(`CREATE TABLE live_catalog(singleton INTEGER PRIMARY KEY CHECK(singleton=1),version INTEGER NOT NULL,payload TEXT NOT NULL);
      CREATE TABLE live_definitions(kind TEXT NOT NULL,id TEXT NOT NULL,fingerprint TEXT NOT NULL,PRIMARY KEY(kind,id));
      CREATE TABLE live_players(player_id TEXT PRIMARY KEY REFERENCES players(id),state TEXT NOT NULL);
      PRAGMA user_version=3;`);
  });
  return db;
}
export function transaction(db, fn) {
  db.exec('BEGIN IMMEDIATE');
  try { const result = fn(); db.exec('COMMIT'); return result; }
  catch (err) { db.exec('ROLLBACK'); throw err; }
}
