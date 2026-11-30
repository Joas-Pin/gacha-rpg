"""Private durable consumer receipt. No game rewards or external side effects."""
import asyncio
import os
import signal
import time
import uuid
from pathlib import Path
import psycopg
from redis.asyncio import Redis
from redis.exceptions import ResponseError
from dispatcher import STREAM

GROUP="astral-authority-consumers"
async def ensure_group(cache):
    try:
        await cache.xgroup_create(STREAM,GROUP,id="0-0",mkstream=True)
    except ResponseError as exc:
        if "BUSYGROUP" not in str(exc):raise

async def consume(conn,cache,stream_id,data):
    # Trust the journal, not Redis payloads. ACK only after durable commit.
    event_id=data.get("event_id","")
    async with conn.transaction():
        row=await (await conn.execute("SELECT player_id,revision,op,created FROM astral_authority.outbox WHERE id=%s",(event_id,))).fetchone()
        if not row or tuple(map(str,row))!=tuple(data.get(k) for k in ("player_id","revision","op","created")):
            # Invalid event stays pending for operator investigation.
            return False
        await conn.execute("INSERT INTO astral_authority.consumed_events VALUES(%s,%s) ON CONFLICT(event_id) DO NOTHING",(event_id,int(time.time()*1000)))
    await cache.xack(STREAM,GROUP,stream_id)
    return True

async def main():
    stop=asyncio.Event()
    for sig in (signal.SIGTERM,signal.SIGINT):
        asyncio.get_running_loop().add_signal_handler(sig,stop.set)
    name="consumer-"+str(uuid.uuid4())
    cursor="0-0"
    async with await psycopg.AsyncConnection.connect(autocommit=True,connect_timeout=5) as conn:
        await conn.execute("SET statement_timeout TO '5s'")
        async with Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],decode_responses=True,socket_connect_timeout=2,socket_timeout=3) as cache:
            while not stop.is_set():
                try:
                    await ensure_group(cache)
                    claimed=await cache.xautoclaim(STREAM,GROUP,name,30000,start_id=cursor,count=16)
                    cursor=claimed[0]
                    for id,data in claimed[1]:await consume(conn,cache,id,data)
                    for _,entries in await cache.xreadgroup(GROUP,name,{STREAM:">"},count=16,block=1000):
                        for id,data in entries:await consume(conn,cache,id,data)
                    Path("/tmp/authority-consumer-heartbeat").touch()
                except Exception as exc:
                    print("consumer_error:"+type(exc).__name__,flush=True)
                    if conn.closed:raise
                    await asyncio.sleep(1)
if __name__=="__main__":
    asyncio.run(main())
