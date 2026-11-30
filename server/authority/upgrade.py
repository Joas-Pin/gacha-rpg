"""Idempotent operator-only migration for existing activated authority v0.0.34."""
from pathlib import Path
import os
import sys
from psycopg import sql
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect

def main():
    credentials={
        "astral_runtime":os.environ.get("AUTHORITY_RUNTIME_PASSWORD",""),
        "astral_dispatcher":os.environ.get("AUTHORITY_DISPATCH_PASSWORD",""),
        "astral_observer":os.environ.get("AUTHORITY_OBSERVER_PASSWORD",""),
        "astral_consumer":os.environ.get("AUTHORITY_CONSUMER_PASSWORD",""),
    }
    if any(not 32<=len(password)<=128 for password in credentials.values()) or len(set(credentials.values()))!=4:
        raise ValueError("four_distinct_runtime_passwords_required")
    with connect() as conn:
        if conn.execute("SELECT current_database()").fetchone()[0]!="astral_authority":
            raise ValueError("authority_database_required")
        with conn.transaction():
            conn.execute("SELECT pg_advisory_xact_lock(87234001)")
            conn.execute("SELECT pg_advisory_xact_lock(87233001)")
            if not conn.execute("SELECT 1 FROM astral_authority.control WHERE singleton=1").fetchone():
                raise ValueError("activate_first")
            conn.execute(Path(__file__).with_name("operations.sql").read_text())
            for role,password in credentials.items():
                ident=sql.Identifier(role)
                if not conn.execute("SELECT 1 FROM pg_roles WHERE rolname=%s",(role,)).fetchone():
                    conn.execute(sql.SQL("CREATE ROLE {} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS").format(ident))
                conn.execute(sql.SQL("ALTER ROLE {} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD {}").format(ident,sql.Literal(password)))
                conn.execute(sql.SQL("REVOKE ALL ON ALL TABLES IN SCHEMA astral_data,astral_authority,astral_queue FROM {}").format(ident))
                conn.execute(sql.SQL("REVOKE ALL ON SCHEMA astral_data,astral_authority,astral_queue FROM {}").format(ident))
                conn.execute(sql.SQL("REVOKE ALL ON ALL SEQUENCES IN SCHEMA astral_data FROM {}").format(ident))
            conn.execute("REVOKE CREATE ON SCHEMA public FROM PUBLIC")
            conn.execute("GRANT USAGE ON SCHEMA astral_data,astral_authority TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT,UPDATE,DELETE ON astral_data.players,astral_data.sessions,astral_data.accounts,astral_data.refresh_tokens,astral_data.receipts,astral_data.live_catalog,astral_data.live_definitions,astral_data.live_players,astral_data.social_profiles,astral_data.friends,astral_data.guilds,astral_data.guild_members,astral_data.guild_requests,astral_data.guild_daily,astral_data.arena_ratings,astral_data.arena_matches,astral_data.social_blocks,astral_data.social_reports,astral_data.receipt_tombstones TO astral_runtime")
            conn.execute("GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA astral_data TO astral_runtime")
            conn.execute("GRANT SELECT ON astral_authority.control,astral_authority.ops_version TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT,UPDATE ON astral_authority.commands TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT ON astral_authority.outbox TO astral_runtime")
            conn.execute("GRANT USAGE ON SCHEMA astral_authority TO astral_dispatcher,astral_observer")
            conn.execute("GRANT SELECT ON astral_authority.outbox TO astral_dispatcher")
            conn.execute("GRANT SELECT,INSERT ON astral_authority.deliveries TO astral_dispatcher")
            conn.execute("GRANT SELECT(status,lease_until,created) ON astral_authority.commands TO astral_observer")
            conn.execute("GRANT SELECT(id) ON astral_authority.outbox TO astral_observer")
            conn.execute("GRANT SELECT(event_id) ON astral_authority.deliveries TO astral_observer")
            conn.execute("GRANT USAGE ON SCHEMA astral_authority TO astral_consumer")
            conn.execute("GRANT SELECT ON astral_authority.outbox TO astral_consumer")
            conn.execute("GRANT SELECT,INSERT ON astral_authority.consumed_events TO astral_consumer")
            conn.execute("GRANT SELECT(event_id) ON astral_authority.consumed_events TO astral_observer")
    print("Authority operations schema 2 and runtime roles ready")

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        print("upgrade_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__),file=sys.stderr)
        sys.exit(1)
