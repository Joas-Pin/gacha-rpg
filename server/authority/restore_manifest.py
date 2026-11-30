"""Emit only deterministic counts and SHA-256 hashes; compare stopped source and restore."""
import json
import sys
from pathlib import Path
from psycopg import sql
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect,TABLES,checksum,pg_names,pg_table
def main():
    with connect() as conn:
        with conn.transaction():
            conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
            result={}
            for table,(columns,keys) in TABLES.items():
                with conn.cursor(name="restore_"+table) as cur:
                    cur.execute(sql.SQL("SELECT {} FROM {} ORDER BY {}").format(pg_names(columns),pg_table(table),pg_names(keys)))
                    result[table]=checksum(cur)
            for table,order in [("control","singleton"),("ops_version","singleton"),("commands","id"),("outbox","id"),("deliveries","event_id"),("consumed_events","event_id")]:
                with conn.cursor(name="restore_auth_"+table) as cur:
                    cur.execute(sql.SQL("SELECT * FROM {} ORDER BY {}").format(sql.Identifier("astral_authority",table),sql.Identifier(order)))
                    result["authority."+table]=checksum(cur)
            if conn.execute("SELECT to_regnamespace('astral_beta') IS NOT NULL").fetchone()[0]:
                for table,order in [("policy","singleton"),("invites","hash"),("members","player_id"),("feedback","id"),("privacy_requests","id"),("audit","id")]:
                    with conn.cursor(name="restore_beta_"+table) as cur:
                        cur.execute(sql.SQL("SELECT * FROM {} ORDER BY {}").format(sql.Identifier("astral_beta",table),sql.Identifier(order)))
                        result["beta."+table]=checksum(cur)
            with conn.cursor(name="restore_receipt_order") as cur:
                cur.execute('SELECT receipt_order,player_id,"key",fingerprint,response FROM astral_data.receipts ORDER BY receipt_order')
                result["receipt_order"]=checksum(cur)
            print(json.dumps(result,sort_keys=True))
if __name__=="__main__":
    main()
