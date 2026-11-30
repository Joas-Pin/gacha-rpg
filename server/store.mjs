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
  } else if (version !== 1 && version !== 2 && version !== 3 && version !== 4 && version !== 5 && version !== 6) { db.close(); throw new Error('unsupported_schema'); }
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
  if (version < 4) transaction(db,()=>{
    db.exec(`CREATE TABLE social_profiles(player_id TEXT PRIMARY KEY REFERENCES players(id), nickname TEXT NOT NULL COLLATE NOCASE UNIQUE, cleared INTEGER NOT NULL DEFAULT 0, tower INTEGER NOT NULL DEFAULT 0, defense TEXT, visible INTEGER NOT NULL DEFAULT 1);
      CREATE TABLE friends(sender TEXT NOT NULL REFERENCES social_profiles(player_id),recipient TEXT NOT NULL REFERENCES social_profiles(player_id), accepted INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(sender,recipient),CHECK(sender<>recipient));
      CREATE TABLE guilds(id TEXT PRIMARY KEY,name TEXT NOT NULL COLLATE NOCASE UNIQUE,points INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE guild_members(player_id TEXT PRIMARY KEY REFERENCES social_profiles(player_id),guild_id TEXT NOT NULL REFERENCES guilds(id),role TEXT NOT NULL CHECK(role IN ('leader','officer','member')),contributed INTEGER NOT NULL DEFAULT 0,last_day INTEGER NOT NULL DEFAULT -1);
      CREATE TABLE guild_requests(player_id TEXT PRIMARY KEY REFERENCES social_profiles(player_id),guild_id TEXT NOT NULL REFERENCES guilds(id));
      CREATE TABLE guild_daily(player_id TEXT NOT NULL REFERENCES social_profiles(player_id),day INTEGER NOT NULL,PRIMARY KEY(player_id,day));
      CREATE TABLE arena_ratings(season TEXT NOT NULL,player_id TEXT NOT NULL REFERENCES social_profiles(player_id),rating INTEGER NOT NULL DEFAULT 1000,wins INTEGER NOT NULL DEFAULT 0,losses INTEGER NOT NULL DEFAULT 0,draws INTEGER NOT NULL DEFAULT 0,PRIMARY KEY(season,player_id));
      CREATE TABLE arena_matches(id TEXT PRIMARY KEY,season TEXT NOT NULL,day INTEGER NOT NULL,attacker TEXT NOT NULL REFERENCES social_profiles(player_id),defender TEXT NOT NULL REFERENCES social_profiles(player_id),outcome TEXT NOT NULL,delta INTEGER NOT NULL,created INTEGER NOT NULL,UNIQUE(day,attacker,defender));
      CREATE INDEX arena_attacker_day ON arena_matches(attacker,day);
      CREATE INDEX guild_members_guild ON guild_members(guild_id);
      PRAGMA user_version=4;`);
  });
  if (version < 5) transaction(db,()=>{
    db.exec(`CREATE TABLE social_blocks(blocker TEXT NOT NULL REFERENCES social_profiles(player_id),target TEXT NOT NULL REFERENCES social_profiles(player_id),PRIMARY KEY(blocker,target),CHECK(blocker<>target));
      CREATE TABLE social_reports(id TEXT PRIMARY KEY,reporter TEXT NOT NULL REFERENCES social_profiles(player_id),target TEXT NOT NULL REFERENCES social_profiles(player_id),reason TEXT NOT NULL CHECK(reason IN ('nickname','harassment','cheating','other')),day INTEGER NOT NULL,created INTEGER NOT NULL,status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','dismissed','reviewed')),UNIQUE(reporter,target,day),CHECK(reporter<>target));
      CREATE INDEX reports_status ON social_reports(status,created);
      CREATE TABLE rate_windows(scope TEXT NOT NULL,subject TEXT NOT NULL,window INTEGER NOT NULL,hits INTEGER NOT NULL,PRIMARY KEY(scope,subject));
      CREATE INDEX rate_window_expiry ON rate_windows(window);
      PRAGMA user_version=5;`);
  });
  if (version < 6) transaction(db,()=>{
    db.exec(`CREATE TABLE receipt_tombstones(player_id TEXT NOT NULL REFERENCES players(id),key TEXT NOT NULL,fingerprint TEXT NOT NULL,PRIMARY KEY(player_id,key));
      PRAGMA user_version=6;`);
  });
  return db;
}
export function transaction(db, fn) {
  db.exec('BEGIN IMMEDIATE');
  try { const result = fn(); db.exec('COMMIT'); return result; }
  catch (err) { db.exec('ROLLBACK'); throw err; }
}
