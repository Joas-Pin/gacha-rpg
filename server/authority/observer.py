"""Private aggregate metrics, using bounded async PostgreSQL connections."""
import asyncio
import os
import psycopg
from redis.asyncio import Redis

async def collect(conn,cache):
    lines=["# TYPE astral_authority_commands gauge"]
    cursor=await conn.execute("""SELECT status,count(*),
        count(*) FILTER (WHERE status=\'running\' AND lease_until<=extract(epoch from clock_timestamp())*1000),
        min(created) FILTER (WHERE status IN (\'queued\',\'running\'))
        FROM astral_authority.commands GROUP BY status""")
    rows=await cursor.fetchall()
    counts={row[0]:row[1] for row in rows}
    expired=sum(row[2] for row in rows)
    oldest=min((row[3] for row in rows if row[3] is not None),default=None)
    cursor=await conn.execute("SELECT extract(epoch from clock_timestamp())*1000")
    now_ms=float((await cursor.fetchone())[0])
    lines.extend(["# TYPE astral_authority_expired_leases gauge",f"astral_authority_expired_leases {expired}",
        "# TYPE astral_authority_oldest_pending_seconds gauge",f"astral_authority_oldest_pending_seconds {max(0,(now_ms-oldest)/1000) if oldest is not None else 0}"])
    for status in ("queued","running","done","failed"):
        lines.append(f'astral_authority_commands{{status="{status}"}} {counts.get(status,0)}')
    queries={
        "astral_authority_outbox_pending":"SELECT count(*) FROM astral_authority.outbox o WHERE NOT EXISTS(SELECT 1 FROM astral_authority.deliveries d WHERE d.event_id=o.id)",
        "astral_authority_outbox_delivered":"SELECT count(*) FROM astral_authority.deliveries",
        "astral_authority_events_consumed":"SELECT count(*) FROM astral_authority.consumed_events",
    }
    for name,query in queries.items():
        cursor=await conn.execute(query)
        lines.extend(["# TYPE "+name+" gauge",name+" "+str((await cursor.fetchone())[0])])
    lines.append("astral_authority_postgres_up 1")
    try:
        await cache.ping()
        lines.append("astral_authority_redis_up 1")
    except Exception:
        lines.append("astral_authority_redis_up 0")
    return "\n".join(lines)+"\n"

async def main():
    # A bounded single scrape at a time; no arbitrary SQL or public endpoint.
    lock=asyncio.Lock()
    async with Redis(host=os.environ.get("REDIS_HOST","redis"),password=os.environ["REDIS_PASSWORD"],socket_connect_timeout=2,socket_timeout=2) as cache:
        async def handle(reader,writer):
            try:
                request=await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"),timeout=2)
                if not request.startswith(b"GET /metrics HTTP/"):
                    status="404 Not Found";body="not found\n"
                elif lock.locked():
                    status="503 Service Unavailable";body="busy\n"
                else:
                    async with lock:
                        try:
                            async with await psycopg.AsyncConnection.connect(autocommit=True,connect_timeout=3) as conn:
                                await conn.execute("SET statement_timeout TO '3s'")
                                body=await collect(conn,cache)
                            status="200 OK"
                        except Exception:
                            status="200 OK";body="astral_authority_postgres_up 0\n"
                encoded=body.encode()
                writer.write(f"HTTP/1.1 {status}\r\nContent-Type: text/plain; version=0.0.4\r\nContent-Length: {len(encoded)}\r\nConnection: close\r\n\r\n".encode()+encoded)
                await asyncio.wait_for(writer.drain(),timeout=2)
            except Exception:pass
            finally:
                writer.close()
                await writer.wait_closed()
        server=await asyncio.start_server(handle,"0.0.0.0",9101,limit=8192)
        async with server:await server.serve_forever()

if __name__=="__main__":
    asyncio.run(main())
