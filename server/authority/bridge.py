"""Private stdio bridge to psycopg/Redis. Only trusted server code supplies SQL."""
import json
import os
import sys
from pathlib import Path
import redis
from psycopg.rows import dict_row
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect

LIMIT="""
local t=redis.call('TIME')
local minute=math.floor(tonumber(t[1])/60)
local key=KEYS[1]..':'..minute
local n=tonumber(redis.call('GET',key) or '0')
if n>=tonumber(ARGV[1]) then return 0 end
redis.call('INCR',key)
redis.call('EXPIRE',key,120)
return 1
"""

def main():
    with connect() as conn, redis.Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],socket_connect_timeout=2,socket_timeout=2) as cache:
        if conn.execute("SELECT current_database()").fetchone()[0]!="astral_authority":
            raise ValueError("authority_database_required")
        if not conn.execute("SELECT 1 FROM astral_authority.control WHERE singleton=1").fetchone():
            raise ValueError("authority_not_activated")
        if not conn.execute("SELECT 1 FROM astral_authority.ops_version WHERE singleton=1 AND version=1").fetchone():
            raise ValueError("authority_upgrade_required")
        conn.execute("SET search_path TO astral_data,public")
        conn.execute("SET statement_timeout TO '5s'")
        conn.execute("SET lock_timeout TO '3s'")
        with conn.cursor(row_factory=dict_row) as cursor:
            for line in sys.stdin:
                try:
                    req=json.loads(line)
                    kind=req["kind"]
                    if kind=="close":
                        print(json.dumps({"ok":True}),flush=True)
                        return
                    if kind=="ping":
                        value=bool(cache.ping())
                    elif kind=="limit":
                        value=bool(cache.eval(LIMIT,1,"astral:api:"+req["scope"]+":"+req["subject"],req["limit"]))
                    elif kind=="query":
                        cursor.execute(req["sql"],tuple(req.get("args",[])))
                        value={"rows":cursor.fetchall() if cursor.description else [],"changes":max(0,cursor.rowcount)}
                        for row in value["rows"]:
                            if any(type(v) is int and abs(v)>9007199254740991 for v in row.values()):
                                raise ValueError("integer_out_of_range")
                    else:
                        raise ValueError("invalid_bridge_operation")
                    print(json.dumps({"ok":True,"value":value},ensure_ascii=False,separators=(",",":")),flush=True)
                except Exception as exc:
                    print(json.dumps({"ok":False,"error":type(exc).__name__,"sqlstate":getattr(exc,"sqlstate",None)}),flush=True)

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        # No SQL parameters or database connection details in logs.
        print("authority_bridge_failed:"+type(exc).__name__,file=sys.stderr)
        sys.exit(1)
