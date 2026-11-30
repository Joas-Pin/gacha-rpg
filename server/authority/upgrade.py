"""Idempotent operator-only migration for existing activated authority v0.0.34."""
from pathlib import Path
import os
import sys
from psycopg import sql
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect

def main():
    password=os.environ.get("AUTHORITY_RUNTIME_PASSWORD","")
    if len(password)<32 or len(password)>128:
        raise ValueError("runtime_password_required")
    with connect() as conn:
        if conn.execute("SELECT current_database()").fetchone()[0]!="astral_authority":
            raise ValueError("authority_database_required")
        with conn.transaction():
            conn.execute("SELECT pg_advisory_xact_lock(87234001)")
            conn.execute("SELECT pg_advisory_xact_lock(87233001)")
            if not conn.execute("SELECT 1 FROM astral_authority.control WHERE singleton=1").fetchone():
                raise ValueError("activate_first")
            conn.execute(Path(__file__).with_name("operations.sql").read_text())
            if not conn.execute("SELECT 1 FROM pg_roles WHERE rolname='astral_runtime'").fetchone():
                conn.execute("CREATE ROLE astral_runtime LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS")
            conn.execute(sql.SQL("ALTER ROLE astral_runtime LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD {}").format(sql.Literal(password)))
            conn.execute("REVOKE CREATE ON SCHEMA public FROM PUBLIC")
            conn.execute("REVOKE ALL ON ALL TABLES IN SCHEMA astral_data,astral_authority,astral_queue FROM astral_runtime")
            conn.execute("GRANT USAGE ON SCHEMA astral_data,astral_authority TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT,UPDATE,DELETE ON astral_data.players,astral_data.sessions,astral_data.accounts,astral_data.refresh_tokens,astral_data.receipts,astral_data.live_catalog,astral_data.live_definitions,astral_data.live_players,astral_data.social_profiles,astral_data.friends,astral_data.guilds,astral_data.guild_members,astral_data.guild_requests,astral_data.guild_daily,astral_data.arena_ratings,astral_data.arena_matches,astral_data.social_blocks,astral_data.social_reports,astral_data.receipt_tombstones TO astral_runtime")
            conn.execute("GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA astral_data TO astral_runtime")
            conn.execute("GRANT SELECT ON astral_authority.control,astral_authority.ops_version TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT,UPDATE ON astral_authority.commands TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT ON astral_authority.outbox TO astral_runtime")
            conn.execute("GRANT SELECT,INSERT ON astral_authority.deliveries TO astral_runtime")
    print("Authority operations schema 1 and runtime role ready")

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        print("upgrade_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__),file=sys.stderr)
        sys.exit(1)
