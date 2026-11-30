"""Async PostgreSQL/Redis outbox dispatcher. Delivery is at least once."""
import asyncio
import os
import signal
import time
import json
from pathlib import Path
import psycopg
from redis.asyncio import Redis
from psycopg.rows import dict_row

STREAM="astral:authority:events"
# Redis keeps a durable event-id map. Never trim the stream automatically.
# If Redis data is lost or restored independently, delivery can be lost;
# PostgreSQL retains the journal for operator reconciliation.
PUBLISH="""
local old=redis.call('HGET',KEYS[2],ARGV[1])
if old then
  local row=redis.call('XRANGE',KEYS[1],old,old,'COUNT',1)
  if #row==1 then
    local f=row[1][2]
    if #f==10 and f[1]=='event_id' and f[2]==ARGV[1] and f[3]=='player_id' and f[4]==ARGV[2] and f[5]=='revision' and f[6]==ARGV[3] and f[7]=='op' and f[8]==ARGV[4] and f[9]=='created' and f[10]==ARGV[5] then return old end
  end
end
local id=redis.call('XADD',KEYS[1],'*','event_id',ARGV[1],'player_id',ARGV[2],'revision',ARGV[3],'op',ARGV[4],'created',ARGV[5])
redis.call('HSET',KEYS[2],ARGV[1],id)
return id
"""
async def dispatch(conn,cache):
    async with conn.transaction():
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute("SELECT pg_try_advisory_xact_lock(87235001) AS locked")
            if not (await cur.fetchone())["locked"]:
                return 0
            await cur.execute("""SELECT o.id,o.player_id,o.revision,o.op,o.created FROM astral_authority.outbox o
                WHERE NOT EXISTS(SELECT 1 FROM astral_authority.deliveries d WHERE d.event_id=o.id)
                ORDER BY o.created,o.id LIMIT 16""")
            rows=await cur.fetchall()
            for row in rows:
                stream_id=await cache.eval(PUBLISH,2,STREAM,STREAM+":ids",row["id"],row["player_id"],row["revision"],row["op"],row["created"])
                await cur.execute("INSERT INTO astral_authority.deliveries VALUES(%s,%s,%s) ON CONFLICT(event_id) DO NOTHING",(row["id"],stream_id,int(time.time()*1000)))
            return len(rows)

async def main():
    stop=asyncio.Event()
    for sig in (signal.SIGTERM,signal.SIGINT):
        asyncio.get_running_loop().add_signal_handler(sig,stop.set)
    async with await psycopg.AsyncConnection.connect(autocommit=True,connect_timeout=5) as conn:
        await conn.execute("SET statement_timeout TO '5s'")
        async with Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],decode_responses=True,socket_connect_timeout=2,socket_timeout=2) as cache:
            while not stop.is_set():
                try:
                    await cache.ping()
                    n=await dispatch(conn,cache)
                    Path('/tmp/authority-dispatcher-heartbeat').touch()
                    if n:print(json.dumps({"event":"outbox_batch","count":n}),flush=True)
                except Exception as exc:
                    # No parameters or credentials in diagnostic logs.
                    print(json.dumps({"event":"dispatch_error","category":type(exc).__name__}),flush=True)
                    if conn.closed:raise
                    n=0
                if not n:
                    try:await asyncio.wait_for(stop.wait(),timeout=1)
                    except TimeoutError:pass

if __name__=="__main__":
    asyncio.run(main())
