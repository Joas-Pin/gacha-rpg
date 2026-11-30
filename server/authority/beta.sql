CREATE SCHEMA IF NOT EXISTS astral_beta;
CREATE TABLE IF NOT EXISTS astral_beta.policy(
 singleton INTEGER PRIMARY KEY CHECK(singleton=1),
 maintenance INTEGER NOT NULL DEFAULT 1 CHECK(maintenance IN(0,1)),
 min_build INTEGER NOT NULL DEFAULT 39 CHECK(min_build BETWEEN 39 AND 999999),
 social INTEGER NOT NULL DEFAULT 1 CHECK(social IN(0,1)),
 arena INTEGER NOT NULL DEFAULT 1 CHECK(arena IN(0,1)),
 live INTEGER NOT NULL DEFAULT 1 CHECK(live IN(0,1)),
 feedback INTEGER NOT NULL DEFAULT 1 CHECK(feedback IN(0,1))
);
INSERT INTO astral_beta.policy(singleton) VALUES(1) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS astral_beta.invites(
 hash TEXT PRIMARY KEY CHECK(length(hash)=64), expires BIGINT NOT NULL,
 used_by TEXT UNIQUE REFERENCES astral_data.accounts(player_id), revoked INTEGER NOT NULL DEFAULT 0 CHECK(revoked IN(0,1))
);
CREATE TABLE IF NOT EXISTS astral_beta.members(
 player_id TEXT PRIMARY KEY REFERENCES astral_data.accounts(player_id),
 status TEXT NOT NULL CHECK(status IN('active','suspended')),
 notice_version INTEGER NOT NULL CHECK(notice_version=1), accepted_at BIGINT NOT NULL
);
CREATE TABLE IF NOT EXISTS astral_beta.feedback(
 id TEXT PRIMARY KEY, player_id TEXT NOT NULL REFERENCES astral_beta.members(player_id),
 category TEXT NOT NULL CHECK(category IN('bug','performance','balance','accessibility','other')),
 rating INTEGER NOT NULL CHECK(rating BETWEEN 1 AND 5), day BIGINT NOT NULL, created BIGINT NOT NULL
);
CREATE INDEX IF NOT EXISTS beta_feedback_player_day ON astral_beta.feedback(player_id,day);
CREATE TABLE IF NOT EXISTS astral_beta.privacy_requests(
 id TEXT PRIMARY KEY, player_id TEXT NOT NULL REFERENCES astral_beta.members(player_id),
 kind TEXT NOT NULL CHECK(kind IN('access','correction','deletion')),
 status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN('pending','resolved','declined')),
 created BIGINT NOT NULL, resolved BIGINT
);
CREATE UNIQUE INDEX IF NOT EXISTS beta_privacy_pending ON astral_beta.privacy_requests(player_id,kind) WHERE status='pending';
CREATE TABLE IF NOT EXISTS astral_beta.audit(
 id TEXT PRIMARY KEY, action TEXT NOT NULL, subject TEXT NOT NULL, created BIGINT NOT NULL
);
-- Only trusted tools can change policy, suspend, issue/revoke invites, or resolve privacy requests.
REVOKE ALL ON SCHEMA astral_beta FROM PUBLIC;
GRANT USAGE ON SCHEMA astral_beta TO astral_runtime;
GRANT SELECT ON astral_beta.policy,astral_beta.members TO astral_runtime;
GRANT INSERT ON astral_beta.members TO astral_runtime;
GRANT SELECT ON astral_beta.invites TO astral_runtime;
GRANT UPDATE(used_by) ON astral_beta.invites TO astral_runtime;
GRANT SELECT,INSERT ON astral_beta.feedback,astral_beta.privacy_requests TO astral_runtime;
