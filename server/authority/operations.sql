CREATE TABLE IF NOT EXISTS astral_authority.ops_version(singleton INTEGER PRIMARY KEY CHECK(singleton=1),version INTEGER NOT NULL CHECK(version=1));
INSERT INTO astral_authority.ops_version SELECT 1,1 WHERE NOT EXISTS(SELECT 1 FROM astral_authority.ops_version WHERE singleton=1);
ALTER TABLE astral_authority.ops_version DROP CONSTRAINT IF EXISTS ops_version_version_check;
UPDATE astral_authority.ops_version SET version=2 WHERE singleton=1;
ALTER TABLE astral_authority.ops_version ADD CONSTRAINT ops_version_version_check CHECK(version=2);
CREATE TABLE IF NOT EXISTS astral_authority.deliveries(event_id TEXT PRIMARY KEY REFERENCES astral_authority.outbox(id),stream_id TEXT NOT NULL UNIQUE,delivered_at BIGINT NOT NULL);
CREATE INDEX IF NOT EXISTS outbox_created ON astral_authority.outbox(created,id);
CREATE INDEX IF NOT EXISTS command_lease ON astral_authority.commands(status,lease_until);
CREATE TABLE IF NOT EXISTS astral_authority.consumed_events(event_id TEXT PRIMARY KEY REFERENCES astral_authority.outbox(id),consumed_at BIGINT NOT NULL);
