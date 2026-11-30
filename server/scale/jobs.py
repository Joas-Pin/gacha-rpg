"""Durable, fenced preview simulations. Never modify imported profiles."""
import base64
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
import uuid
import secrets
import redis
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from data import connect,init

STOP=False
MAX_ATTEMPTS=3
RATE_LUA="""
local now=redis.call('TIME')
local minute=math.floor(tonumber(now[1])/60)
local global=KEYS[1]..':'..minute
local actor=KEYS[2]..':'..minute
if tonumber(redis.call('GET',global) or '0')>=60 or tonumber(redis.call('GET',actor) or '0')>=10 then return 0 end
redis.call('INCR',global)
redis.call('EXPIRE',global,120)
redis.call('INCR',actor)
redis.call('EXPIRE',actor,120)
return 1
"""
# 'global' is not reserved by Lua (unlike 'local').
def admission(player):
    with redis.Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],socket_connect_timeout=3,socket_timeout=3) as r:
        if not r.eval(RATE_LUA,2,"astral:preview:global","astral:preview:actor:"+hashlib.sha256(player.encode()).hexdigest()):
            raise ValueError("preview_rate_limited")

def enqueue(conn,job_id,player,stage):
    if not 1<=stage<=12:
        raise ValueError("invalid_stage")
    with conn.transaction():
        conn.execute("SELECT pg_advisory_xact_lock(87233002)")
        existing=conn.execute("SELECT player_id,stage,status FROM astral_queue.jobs WHERE id=%s",(job_id,)).fetchone()
        if existing:
            if existing[:2]!=(player,stage):
                raise ValueError("job_id_conflict")
            return {"id":str(job_id),"status":existing[2]}
        if conn.execute("SELECT count(*) FROM astral_queue.jobs WHERE status IN ('queued','running')").fetchone()[0]>=1000:
            raise ValueError("queue_full")
        row=conn.execute("SELECT profile,revision FROM astral_data.players WHERE id=%s",(player,)).fetchone()
        if not row:
            raise ValueError("unknown_player")
        admission(player)
        conn.execute("INSERT INTO astral_queue.jobs(id,player_id,revision,stage,seed,profile) VALUES(%s,%s,%s,%s,%s,%s)",(job_id,player,row[1],stage,secrets.randbelow(2147483646)+1,row[0]))
        return {"id":str(job_id),"status":"queued"}

def claim(conn):
    token=uuid.uuid4()
    with conn.transaction():
        conn.execute("""UPDATE astral_queue.jobs SET status='failed',error='attempts_exhausted',profile=NULL,lease_token=NULL,lease_until=NULL,finished_at=now()
        WHERE status='running' AND lease_until<=now() AND attempts>=3""")
        with conn.cursor(row_factory=dict_row) as cursor:
            cursor.execute("""WITH candidate AS (
             SELECT id FROM astral_queue.jobs WHERE attempts<3 AND ((status='queued' AND available_at<=now()) OR (status='running' AND lease_until<=now()))
             ORDER BY created_at,id FOR UPDATE SKIP LOCKED LIMIT 1
            ) UPDATE astral_queue.jobs j SET status='running',attempts=j.attempts+1,lease_token=%s,lease_until=now()+interval '45 seconds'
            FROM candidate c WHERE j.id=c.id RETURNING j.id,j.profile,j.stage,j.seed,j.attempts,j.lease_token""",(token,))
            return cursor.fetchone()

def simulate(job):
    with tempfile.TemporaryDirectory(prefix="astral-job-") as temp:
        path=Path(temp)/"profile.cfg"
        path.write_text(job["profile"],encoding="utf-8")
        args=base64.b64encode(json.dumps({"op":"battle","stage":job["stage"],"seed":job["seed"]}).encode()).decode()
        p=subprocess.run([os.environ.get("GODOT_BIN","godot"),"--headless","--path","/app/game","--script","res://server/engine_rpc.gd","--",str(path),args],capture_output=True,timeout=15,check=True)
        if len(p.stdout)>6*1024*1024 or any(x in p.stdout+p.stderr for x in (b"SCRIPT ERROR",b"Parse Error",b"ERROR:")):
            raise ValueError("engine_failed")
        line=next((x for x in reversed(p.stdout.splitlines()) if x.startswith(b"RPC_RESULT:")),None)
        if not line:
            raise ValueError("engine_failed")
        payload=json.loads(line[11:])
        if not payload.get("ok"):
            return {"ok":False,"error":"preview_rejected"}
        return {"ok":True,"preview":True,"result":payload["result"]}

def finish(conn,job,result=None):
    # Fencing token and unexpired lease prevent stale workers committing.
    if result is not None:
        return conn.execute("""UPDATE astral_queue.jobs SET status='done',result=%s,error=NULL,profile=NULL,lease_token=NULL,lease_until=NULL,finished_at=now()
        WHERE id=%s AND status='running' AND lease_token=%s AND lease_until>now()""",(Jsonb(result),job["id"],job["lease_token"])).rowcount==1
    terminal=job["attempts"]>=MAX_ATTEMPTS
    return conn.execute("""UPDATE astral_queue.jobs SET status=%s,error='engine_failed',profile=CASE WHEN %s THEN NULL ELSE profile END,
    lease_token=NULL,lease_until=NULL,available_at=now()+interval '5 seconds',finished_at=CASE WHEN %s THEN now() ELSE NULL END
    WHERE id=%s AND status='running' AND lease_token=%s AND lease_until>now()""",("failed" if terminal else "queued",terminal,terminal,job["id"],job["lease_token"])).rowcount==1

def stop(*_):
    global STOP
    STOP=True

def main():
    os.umask(0o077)
    signal.signal(signal.SIGTERM,stop)
    signal.signal(signal.SIGINT,stop)
    args=sys.argv[1:]
    with connect() as conn:
        if conn.execute("SELECT current_database()").fetchone()[0]=="astral_authority":
            raise ValueError("preview_forbidden_on_authority")
        init(conn)
        if args and args[0]=="worker":
            once=args[1:]==["--once"]
            if args[1:] not in ([],["--once"]):
                raise ValueError("invalid_worker_args")
            while not STOP:
                job=claim(conn)
                if not job:
                    if once:return
                    time.sleep(1)
                    continue
                try:
                    result=simulate(job)
                except Exception:
                    result=None
                committed=finish(conn,job,result)
                print(json.dumps({"event":"preview_job","id":str(job["id"]),"committed":committed}),flush=True)
                if once:return
        elif len(args)==4 and args[0]=="enqueue":
            print(json.dumps(enqueue(conn,uuid.UUID(args[1]),str(uuid.UUID(args[2])),int(args[3]))))
        elif len(args)==2 and args[0]=="status":
            with conn.cursor(row_factory=dict_row) as cur:
                cur.execute("SELECT id,status,attempts,error,result FROM astral_queue.jobs WHERE id=%s",(uuid.UUID(args[1]),))
                row=cur.fetchone()
                if not row:raise ValueError("unknown_job")
                print(json.dumps(row,default=str,ensure_ascii=False))
        else:
            raise ValueError("usage: jobs.py enqueue JOB_UUID PLAYER_UUID STAGE | status JOB_UUID | worker [--once]")

if __name__=="__main__":
    try:
        main()
    except Exception as exc:
        code = getattr(exc,"sqlstate",None)
        print("queue_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__)+(" sqlstate="+code if code else ""),file=sys.stderr)
        sys.exit(1)
