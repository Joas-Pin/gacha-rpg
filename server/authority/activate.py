"""Explicit activation of an isolated PostgreSQL authority; no source writes."""
from psycopg import sql
from pathlib import Path
import sys
import time
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect,init,TABLES,checksum,pg_names,pg_table

def main():
    if len(sys.argv)!=2 or sys.argv[1] not in ("empty","imported"):
        raise ValueError("usage: activate.py empty|imported")
    mode=sys.argv[1]
    with connect() as conn:
        if conn.execute("SELECT current_database()").fetchone()[0]!="astral_authority":
            raise ValueError("authority_database_required")
        locale=conn.execute("SELECT datlocprovider::text,datcollate,datctype,pg_encoding_to_char(encoding) FROM pg_catalog.pg_database WHERE datname=current_database()").fetchone()
        if not locale or locale[0]!="c" or locale[1] not in ("C","POSIX") or locale[2] not in ("C","POSIX") or locale[3]!="UTF8":
            raise ValueError("target_requires_libc_C_UTF8")
        init(conn)
        with conn.transaction():
            conn.execute("SELECT pg_advisory_xact_lock(87234001)")
            conn.execute("SELECT pg_advisory_xact_lock(87233001)")
            conn.execute(Path(__file__).with_name("schema.sql").read_text())
            if conn.execute("SELECT 1 FROM astral_authority.control").fetchone():
                raise ValueError("already_activated")
            imported=conn.execute("SELECT source_schema,manifest FROM astral_data.import_manifest WHERE singleton=1").fetchone()
            if mode=="imported":
                if not imported or imported[0]!=6 or set(imported[1])!=set(TABLES):
                    raise ValueError("verified_import_required")
                for table,(columns,keys) in TABLES.items():
                    with conn.cursor(name="activate_"+table) as cursor:
                        cursor.execute(sql.SQL("SELECT {} FROM {} ORDER BY {}").format(pg_names(columns),pg_table(table),pg_names(keys)))
                        if checksum(cursor)!=imported[1][table]:
                            raise ValueError("target_changed_since_import:"+table)
            else:
                if imported or any(conn.execute(f'SELECT 1 FROM astral_data."{t}" LIMIT 1').fetchone() for t in TABLES):
                    raise ValueError("empty_authority_required")
            if conn.execute("SELECT 1 FROM astral_queue.jobs LIMIT 1").fetchone():
                raise ValueError("preview_jobs_present")
            conn.execute("INSERT INTO astral_authority.control VALUES(1,%s,%s)",(mode,int(time.time()*1000)))
    print("Authority activated: "+mode)

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        print("activation_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__),file=sys.stderr)
        sys.exit(1)
