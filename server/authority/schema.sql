CREATE SCHEMA IF NOT EXISTS astral_authority;
CREATE TABLE IF NOT EXISTS astral_authority.control(singleton INTEGER PRIMARY KEY CHECK(singleton=1),mode TEXT NOT NULL CHECK(mode IN ('empty','imported')),activated BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS astral_authority.commands(
 id TEXT PRIMARY KEY,player_id TEXT NOT NULL REFERENCES astral_data.players(id),
 key TEXT NOT NULL,fingerprint TEXT NOT NULL,revision BIGINT NOT NULL,operation TEXT NOT NULL,
 session_hash TEXT, status TEXT NOT NULL CHECK(status IN ('queued','running','done','failed')),
 attempts INTEGER NOT NULL DEFAULT 0,lease_token TEXT,lease_until BIGINT,available BIGINT NOT NULL,created BIGINT NOT NULL,
 result_status INTEGER,response TEXT,finished BIGINT, UNIQUE(player_id,key));
CREATE INDEX IF NOT EXISTS commands_claim ON astral_authority.commands(status,available,created);
CREATE TABLE IF NOT EXISTS astral_authority.outbox(
 id TEXT PRIMARY KEY,player_id TEXT NOT NULL REFERENCES astral_data.players(id),revision BIGINT NOT NULL,
 op TEXT NOT NULL,created BIGINT NOT NULL,UNIQUE(player_id,revision));
