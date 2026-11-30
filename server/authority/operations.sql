CREATE TABLE IF NOT EXISTS astral_authority.ops_version(singleton INTEGER PRIMARY KEY CHECK(singleton=1),version INTEGER NOT NULL CHECK(version=1));
INSERT INTO astral_authority.ops_version VALUES(1,1) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS astral_authority.deliveries(event_id TEXT PRIMARY KEY REFERENCES astral_authority.outbox(id),stream_id TEXT NOT NULL UNIQUE,delivered_at BIGINT NOT NULL);
CREATE INDEX IF NOT EXISTS outbox_created ON astral_authority.outbox(created,id);
CREATE INDEX IF NOT EXISTS command_lease ON astral_authority.commands(status,lease_until);
