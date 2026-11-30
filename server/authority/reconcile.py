"""Repair missing Redis outbox entries, never delete the authoritative journal."""
import asyncio
import os
import sys
from pathlib import Path
import psycopg
from psycopg.rows import dict_row
from redis.asyncio import Redis
from dispatcher import STREAM,PUBLISH
import time

async def main():
    if sys.argv[1:]!=["repair"]:
        raise ValueError("usage: reconcile.py repair")
    repaired=0
    checked=0
    async with await psycopg.AsyncConnection.connect(autocommit=True,connect_timeout=5) as conn:
        if (await (await conn.execute("SELECT current_database()")).fetchone())[0]!="astral_authority":
            raise ValueError("authority_database_required")
        # Freeze gameplay mutations while scanning the journal, then exclude dispatcher.
        if not (await (await conn.execute('SELECT pg_try_advisory_lock(87234001)')).fetchone())[0]:
            raise ValueError('stop_authority_writers_first')
        if not (await (await conn.execute("SELECT pg_try_advisory_lock(87235001)")).fetchone())[0]:
            raise ValueError("stop_dispatcher_first")
        async with Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],decode_responses=True,socket_connect_timeout=2,socket_timeout=3) as cache:
            last=""
            while True:
                async with conn.transaction():
                    async with conn.cursor(row_factory=dict_row) as cur:
                        await cur.execute("SELECT id,player_id,revision,op,created FROM astral_authority.outbox WHERE id>%s ORDER BY id LIMIT 64",(last,))
                        rows=await cur.fetchall()
                        if not rows:break
                        for row in rows:
                            new=await cache.eval(PUBLISH,2,STREAM,STREAM+":ids",row["id"],row["player_id"],row["revision"],row["op"],row["created"])
                            old=await (await conn.execute("SELECT stream_id FROM astral_authority.deliveries WHERE event_id=%s",(row["id"],))).fetchone()
                            if not old or old[0]!=new:
                                await conn.execute("INSERT INTO astral_authority.deliveries VALUES(%s,%s,%s) ON CONFLICT(event_id) DO UPDATE SET stream_id=excluded.stream_id,delivered_at=excluded.delivered_at",(row["id"],new,int(time.time()*1000)))
                                repaired+=1
                            checked+=1
                        last=rows[-1]["id"]
        print(f"Reconciliation complete: checked={checked} repaired={repaired}")
if __name__=="__main__":
    try:asyncio.run(main())
    except Exception as exc:
        print("reconcile_failed:"+(str(exc) if isinstance(exc,ValueError) else type(exc).__name__),file=sys.stderr)
        sys.exit(1)
