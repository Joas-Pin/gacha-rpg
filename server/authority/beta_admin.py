"""Trusted local operator CLI. No public administrative endpoint."""
import argparse
import hashlib
import json
import os
import secrets
import sys
import time
import uuid
from pathlib import Path
import psycopg

def now():return int(time.time()*1000)
def audit(conn,action,subject):
    conn.execute("INSERT INTO astral_beta.audit VALUES(%s,%s,%s,%s)",(str(uuid.uuid4()),action,subject,now()))
def main():
    p=argparse.ArgumentParser()
    sub=p.add_subparsers(dest="cmd",required=True)
    initialize=sub.add_parser("init");initialize.add_argument("--ci-fixture",action="store_true")
    sub.add_parser("status")
    invite=sub.add_parser("invite");invite.add_argument("--hours",type=int,default=24)
    revoke=sub.add_parser("revoke-invite");revoke.add_argument("hash")
    policy=sub.add_parser("policy");policy.add_argument("field",choices=["maintenance","min_build","social","arena","live","feedback"]);policy.add_argument("value",type=int)
    for action in ("suspend","restore"):
        cmd=sub.add_parser(action);cmd.add_argument("player_id")
    sub.add_parser("members")
    sub.add_parser("feedback")
    sub.add_parser("privacy")
    sub.add_parser("audit")
    resolve=sub.add_parser("resolve-privacy");resolve.add_argument("id");resolve.add_argument("status",choices=["resolved","declined"])
    args=p.parse_args()
    result=None
    with psycopg.connect(connect_timeout=5) as conn:
        conn.execute("SET LOCAL statement_timeout='8s'")
        if conn.execute("SELECT current_database()").fetchone()[0]!="astral_authority":raise ValueError("authority_database_required")
        conn.execute("SELECT pg_advisory_xact_lock(87234001)")
        if not conn.execute("SELECT 1 FROM astral_authority.control WHERE singleton=1").fetchone():raise ValueError("activate_first")
        if args.cmd=="init":
            if args.ci_fixture and os.environ.get("GITHUB_ACTIONS")!="true":raise ValueError("ci_fixture_only")
            installed=conn.execute("SELECT to_regnamespace('astral_beta') IS NOT NULL").fetchone()[0]
            if not installed and not args.ci_fixture:
                if conn.execute("SELECT mode FROM astral_authority.control WHERE singleton=1").fetchone()[0]!="empty" or conn.execute("SELECT 1 FROM astral_data.players LIMIT 1").fetchone():
                    raise ValueError("fresh_empty_beta_required")
            conn.execute(Path(__file__).with_name("beta.sql").read_text())
            result={"ok":True,"beta_schema":1}
        elif args.cmd=="status":
            result=list(conn.execute("SELECT maintenance,min_build,social,arena,live,feedback FROM astral_beta.policy WHERE singleton=1").fetchone())
        elif args.cmd=="invite":
            if not 1<=args.hours<=168:raise ValueError("invalid_hours")
            token=secrets.token_hex(32);key=hashlib.sha256(token.encode()).hexdigest()
            conn.execute("INSERT INTO astral_beta.invites(hash,expires) VALUES(%s,%s)",(key,now()+args.hours*3600000))
            audit(conn,"invite_created",key)
            result={"invite":token,"hash":key,"expires_in_hours":args.hours}
        elif args.cmd=="revoke-invite":
            if conn.execute("UPDATE astral_beta.invites SET revoked=1 WHERE hash=%s AND used_by IS NULL",(args.hash,)).rowcount!=1:raise ValueError("unused_invite_not_found")
            audit(conn,"invite_revoked",args.hash);result={"ok":True}
        elif args.cmd=="policy":
            if not (39<=args.value<=999999 if args.field=="min_build" else args.value in (0,1)):raise ValueError("invalid_value")
            from psycopg import sql
            conn.execute(sql.SQL("UPDATE astral_beta.policy SET {}=%s WHERE singleton=1").format(sql.Identifier(args.field)),(args.value,))
            audit(conn,"policy_"+args.field,str(args.value));result={"ok":True}
        elif args.cmd in ("suspend","restore"):
            status="suspended" if args.cmd=="suspend" else "active"
            if conn.execute("UPDATE astral_beta.members SET status=%s WHERE player_id=%s",(status,args.player_id)).rowcount!=1:raise ValueError("member_not_found")
            if args.cmd=="suspend":
                conn.execute("DELETE FROM astral_data.sessions WHERE player_id=%s",(args.player_id,))
                conn.execute("DELETE FROM astral_data.refresh_tokens WHERE player_id=%s",(args.player_id,))
            audit(conn,args.cmd,args.player_id);result={"ok":True}
        elif args.cmd=="members":
            result=conn.execute("SELECT player_id,status,accepted_at FROM astral_beta.members ORDER BY accepted_at DESC LIMIT 100").fetchall()
        elif args.cmd=="feedback":
            result=conn.execute("SELECT category,rating,count(*) FROM astral_beta.feedback GROUP BY category,rating ORDER BY category,rating").fetchall()
        elif args.cmd=="privacy":
            result=conn.execute("SELECT id,player_id,kind,created FROM astral_beta.privacy_requests WHERE status='pending' ORDER BY created LIMIT 100").fetchall()
        elif args.cmd=="audit":
            result=conn.execute("SELECT action,subject,created FROM astral_beta.audit ORDER BY created DESC LIMIT 100").fetchall()
        elif args.cmd=="resolve-privacy":
            if conn.execute("UPDATE astral_beta.privacy_requests SET status=%s,resolved=%s WHERE id=%s AND status='pending'",(args.status,now(),args.id)).rowcount!=1:raise ValueError("pending_request_not_found")
            audit(conn,"privacy_"+args.status,args.id);result={"ok":True}
    print(json.dumps(result,separators=(",",":")))
if __name__=="__main__":
    try:main()
    except Exception as exc:
        print("beta_admin_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__),file=sys.stderr)
        sys.exit(1)
