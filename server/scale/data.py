"""Offline snapshot migration. PostgreSQL is a verified shadow, not live authority."""
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import sys
import tempfile
import psycopg
from psycopg import sql
from psycopg.types.json import Jsonb

TABLES = {
    "players": ("id profile revision", "id"),
    "sessions": ("token_hash player_id expires family", "token_hash"),
    "accounts": ("player_id username password_hash recovery_hash", "player_id"),
    "refresh_tokens": ("token_hash player_id family expires used", "token_hash"),
    "receipts": ("player_id key fingerprint response", "player_id key"),
    "live_catalog": ("singleton version payload", "singleton"),
    "live_definitions": ("kind id fingerprint", "kind id"),
    "live_players": ("player_id state", "player_id"),
    "social_profiles": ("player_id nickname cleared tower defense visible", "player_id"),
    "friends": ("sender recipient accepted", "sender recipient"),
    "guilds": ("id name points", "id"),
    "guild_members": ("player_id guild_id role contributed last_day", "player_id"),
    "guild_requests": ("player_id guild_id", "player_id"),
    "guild_daily": ("player_id day", "player_id day"),
    "arena_ratings": ("season player_id rating wins losses draws", "season player_id"),
    "arena_matches": ("id season day attacker defender outcome delta created", "id"),
    "social_blocks": ("blocker target", "blocker target"),
    "social_reports": ("id reporter target reason day created status", "id"),
    "rate_windows": ("scope subject window hits", "scope subject"),
    "receipt_tombstones": ("player_id key fingerprint", "player_id key"),
}

def connect():
    # libpq reads PGHOST/PGDATABASE/PGUSER/PGPASSWORD, never print credentials.
    return psycopg.connect(connect_timeout=5, autocommit=True)

def init(conn):
    with conn.transaction():
        conn.execute("SELECT pg_advisory_xact_lock(87233001)")
        conn.execute(Path(__file__).with_name("schema.sql").read_text())

def source(path):
    db = sqlite3.connect(Path(path).resolve().as_uri()+"?mode=ro", uri=True)
    if db.execute("PRAGMA user_version").fetchone()[0] != 6:
        db.close()
        raise ValueError("source_schema_must_be_6")
    if db.execute("PRAGMA integrity_check").fetchall() != [("ok",)] or db.execute("PRAGMA foreign_key_check").fetchone():
        db.close()
        raise ValueError("source_integrity_failed")
    actual = {r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")}
    if actual != set(TABLES):
        db.close()
        raise ValueError("unexpected_source_tables")
    db.execute("BEGIN")
    return db

def qnames(names):
    return ",".join('"'+n+'"' for n in names.split())

def pg_names(names):
    return sql.SQL(",").join(map(sql.Identifier, names.split()))

def pg_table(table):
    return sql.Identifier("astral_data", table)

def sqlite_rows(db, table, columns, keys, insertion=False):
    order = "rowid" if insertion and table=="receipts" else qnames(keys)
    return db.execute(f'SELECT {qnames(columns)} FROM "{table}" ORDER BY {order}')

def checksum(rows):
    digest = hashlib.sha256()
    count = 0
    for row in rows:
        digest.update(json.dumps(list(row),ensure_ascii=False,separators=(",",":"),allow_nan=False).encode("utf-8"))
        digest.update(b"\n")
        count += 1
    return {"rows":count,"sha256":digest.hexdigest()}

def manifest(conn, db):
    result = {}
    for table,(columns,keys) in TABLES.items():
        expected=checksum(sqlite_rows(db,table,columns,keys))
        with conn.cursor(name="verify_"+table) as cursor:
            cursor.execute(sql.SQL("SELECT {} FROM {} ORDER BY {}").format(pg_names(columns),pg_table(table),pg_names(keys)))
            actual=checksum(cursor)
        if expected != actual:
            raise ValueError("row_verification_failed:"+table)
        result[table]=actual
    # Preserve receipt insertion order independently of primary-key digest.
    expected=checksum(sqlite_rows(db,"receipts","player_id key fingerprint response","player_id key",True))
    with conn.cursor(name="verify_receipt_order") as cursor:
        cursor.execute('SELECT player_id,"key",fingerprint,response FROM astral_data.receipts ORDER BY receipt_order')
        if checksum(cursor)!=expected:
            raise ValueError("receipt_order_mismatch")
    return result

def migrate(conn, db, verify=False):
    # SHOW lc_collate was removed in PostgreSQL 16. Read the database
    # catalog instead; require libc bytewise ordering and UTF-8 so ordered
    # checksums agree with SQLite BINARY ordering.
    locale = conn.execute("""
        SELECT datlocprovider, datcollate, datctype, pg_encoding_to_char(encoding)
        FROM pg_catalog.pg_database WHERE datname=current_database()
    """).fetchone()
    if not locale or locale[0] != 'c' or locale[1] not in ('C','POSIX') or locale[2] not in ('C','POSIX') or locale[3] != 'UTF8':
        raise ValueError('target_requires_libc_C_UTF8')
    if conn.execute("SELECT to_regclass('astral_authority.control')").fetchone()[0] and conn.execute("SELECT 1 FROM astral_authority.control").fetchone():
        raise ValueError("authority_already_activated")
    init(conn)
    with conn.transaction():
        conn.execute("SELECT pg_advisory_xact_lock(87233001)")
        if conn.execute("SELECT to_regclass('astral_authority.control')").fetchone()[0] and conn.execute("SELECT 1 FROM astral_authority.control").fetchone():
            raise ValueError("authority_already_activated")
        # No overwrite, truncate or merge into an existing shadow.
        if not verify:
            if conn.execute("SELECT 1 FROM astral_data.import_manifest").fetchone():
                raise ValueError("target_already_imported")
            for table in TABLES:
                if conn.execute(sql.SQL("SELECT 1 FROM {} LIMIT 1").format(pg_table(table))).fetchone():
                    raise ValueError("target_not_empty:"+table)
            for table,(columns,keys) in TABLES.items():
                insert=sql.SQL("INSERT INTO {} ({}) VALUES ({})").format(pg_table(table),pg_names(columns),sql.SQL(",").join([sql.Placeholder()]*len(columns.split())))
                rows=sqlite_rows(db,table,columns,keys,True)
                with conn.cursor() as cursor:
                    while batch:=rows.fetchmany(256):
                        cursor.executemany(insert,batch)
            result=manifest(conn,db)
            conn.execute("INSERT INTO astral_data.import_manifest(singleton,source_schema,manifest) VALUES(1,6,%s)",(Jsonb(result),))
        else:
            stored=conn.execute("SELECT source_schema,manifest FROM astral_data.import_manifest WHERE singleton=1").fetchone()
            if not stored or stored[0]!=6:
                raise ValueError("missing_import_manifest")
            result=manifest(conn,db)
            if result!=stored[1]:
                raise ValueError("manifest_mismatch")
        return {"ok":True,"source_schema":6,"tables":len(result),"manifest":result}

def main():
    os.umask(0o077)
    if len(sys.argv)!=3 or sys.argv[1] not in ("import","verify"):
        raise ValueError("usage: data.py import|verify SNAPSHOT.sqlite|-")
    # stdin supports private backups without changing permissions or mounting
    # host paths. Bound the temporary file to 1 GiB.
    with tempfile.TemporaryDirectory(prefix="astral-migrate-") as temp:
        path=sys.argv[2]
        if path=="-":
            path=str(Path(temp)/"snapshot.sqlite")
            with open(path,"wb") as output:
                size=0
                while chunk:=sys.stdin.buffer.read(1024*1024):
                    size+=len(chunk)
                    if size>1024**3:
                        raise ValueError("snapshot_too_large")
                    output.write(chunk)
        db=source(path)
        try:
            with connect() as conn:
                print(json.dumps(migrate(conn,db,sys.argv[1]=="verify"),sort_keys=True))
        finally:
            db.close()

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        # Database errors can include sensitive row values; never print them.
        code = getattr(exc,"sqlstate",None)
        detail = str(exc) if isinstance(exc,ValueError) else type(exc).__name__
        print("migration_failed:"+detail+(" sqlstate="+code if code else ""),file=sys.stderr)
        sys.exit(1)
