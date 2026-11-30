"""Restricted operator privacy procedures. Caller holds global transaction lock."""
from psycopg.rows import dict_row
from psycopg import sql
import uuid

def request(conn,request_id,kind):
    row=conn.execute("SELECT player_id FROM astral_beta.privacy_requests WHERE id=%s AND kind=%s AND status='pending'",(request_id,kind)).fetchone()
    if not row:raise ValueError("pending_request_not_found")
    return row[0]

def export(conn,request_id):
    player=request(conn,request_id,"access")
    with conn.cursor(row_factory=dict_row) as cur:
        def rows(query):
            cur.execute(query,(player,))
            return cur.fetchall()
        return {
            "scope":"account_and_own_gameplay_v1",
            "request_id":request_id,
            "account":rows("SELECT player_id,username FROM astral_data.accounts WHERE player_id=%s"),
            "membership":rows("SELECT player_id,status,notice_version,accepted_at FROM astral_beta.members WHERE player_id=%s"),
            "profile":rows("SELECT revision,profile FROM astral_data.players WHERE id=%s"),
            "live":rows("SELECT state FROM astral_data.live_players WHERE player_id=%s"),
            "social":rows("SELECT nickname,cleared,tower,visible FROM astral_data.social_profiles WHERE player_id=%s"),
            "ratings":rows("SELECT season,rating,wins,losses,draws FROM astral_data.arena_ratings WHERE player_id=%s ORDER BY season"),
            "feedback":rows("SELECT category,rating,created FROM astral_beta.feedback WHERE player_id=%s ORDER BY created"),
            "privacy":rows("SELECT id,kind,status,created,resolved FROM astral_beta.privacy_requests WHERE player_id=%s ORDER BY created"),
            "commands":rows("SELECT revision,status,attempts,created,finished,result_status FROM astral_authority.commands WHERE player_id=%s ORDER BY created"),
            "scope_limits":"No passwords, token hashes, invite hashes, third-party identities, shared history, raw receipts, backups or security records. Manual review required before responding."
        }

def deletion_plan(conn,request_id):
    player=request(conn,request_id,"deletion")
    blockers=[]
    # Do not erase shared histories or event journal/Redis relationships by guessing.
    for schema,table in [("astral_data","social_profiles"),("astral_data","receipts"),("astral_data","receipt_tombstones"),("astral_authority","commands"),("astral_authority","outbox"),("astral_queue","jobs")]:
        if conn.execute(sql.SQL("SELECT 1 FROM {} WHERE player_id=%s LIMIT 1").format(sql.Identifier(schema,table)),(player,)).fetchone():
            blockers.append(schema+"."+table)
    if conn.execute("SELECT revision FROM astral_data.players WHERE id=%s",(player,)).fetchone()[0]!=0:
        blockers.append("nonzero_revision")
    return player,blockers

def delete_pristine(conn,request_id):
    player,blockers=deletion_plan(conn,request_id)
    if blockers:raise ValueError("deletion_requires_manual_review")
    if not conn.execute("SELECT 1 FROM astral_beta.members WHERE player_id=%s AND status='suspended'",(player,)).fetchone():
        raise ValueError("suspend_first")
    # All steps atomic; FK violation rolls everything back, no cascading shared deletion.
    conn.execute("DELETE FROM astral_beta.audit WHERE subject=%s OR subject IN(SELECT id FROM astral_beta.privacy_requests WHERE player_id=%s) OR subject IN(SELECT hash FROM astral_beta.invites WHERE used_by=%s)",(player,player,player))
    for schema,table,column in [
        ("astral_beta","feedback","player_id"),("astral_beta","privacy_requests","player_id"),
        ("astral_beta","invites","used_by"),("astral_beta","members","player_id"),
        ("astral_data","sessions","player_id"),("astral_data","refresh_tokens","player_id"),
        ("astral_data","live_players","player_id"),("astral_data","accounts","player_id"),
        ("astral_data","players","id")]:
        conn.execute(sql.SQL("DELETE FROM {} WHERE {}=%s").format(sql.Identifier(schema,table),sql.Identifier(column)),(player,))
    return str(uuid.uuid4())
