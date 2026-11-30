"""Synthetic CI integration assertions; no secret or profile output."""
import time
import os
import sys
import urllib.request
import urllib.error
from pathlib import Path
import redis
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect
with connect() as conn, redis.Redis(host=os.environ["REDIS_HOST"],password=os.environ["REDIS_PASSWORD"],decode_responses=True,socket_timeout=3) as cache:
    for _ in range(60):
        total=conn.execute("SELECT count(*) FROM astral_authority.outbox").fetchone()[0]
        done=conn.execute("SELECT count(*) FROM astral_authority.deliveries").fetchone()[0]
        if total>0 and total==done:
            break
        time.sleep(1)
    assert total>0 and total==done,(total,done)
    stream="astral:authority:events"
    events=cache.xrange(stream)
    assert len(events)==total
    assert len({data["event_id"] for _,data in events})==total
    for event_id,stream_id in conn.execute("SELECT event_id,stream_id FROM astral_authority.deliveries"):
        assert cache.hget(stream+":ids",event_id)==stream_id
    # Simulate publish succeeded but PG acknowledgement rolled back.
    event_id=conn.execute("SELECT event_id FROM astral_authority.deliveries LIMIT 1").fetchone()[0]
    conn.execute("DELETE FROM astral_authority.deliveries WHERE event_id=%s",(event_id,))
    for _ in range(20):
        if conn.execute("SELECT 1 FROM astral_authority.deliveries WHERE event_id=%s",(event_id,)).fetchone():break
        time.sleep(1)
    assert conn.execute("SELECT 1 FROM astral_authority.deliveries WHERE event_id=%s",(event_id,)).fetchone()
    assert cache.xlen(stream)==total
    lag=None
    for _ in range(60):
        consumed=conn.execute('SELECT count(*) FROM astral_authority.consumed_events').fetchone()[0]
        try:pending=cache.xpending(stream,'astral-authority-consumers')['pending']
        except redis.exceptions.ResponseError:pending=-1
        groups=cache.xinfo_groups(stream)
        lag=next((g.get('lag') for g in groups if g['name']=='astral-authority-consumers'),None)
        if consumed==total and pending==0 and lag==0:break
        time.sleep(1)
    assert consumed==total and pending==0 and lag==0,(consumed,total,pending,lag)
# A Prometheus scrape or health probe can occupy the observer's bounded
# connection. Retry only that transient contention; still require all metrics.
for _ in range(10):
    try:
        with urllib.request.urlopen("http://observer:9101/metrics",timeout=10) as r:
            body=r.read().decode().splitlines()
    except urllib.error.HTTPError as exc:
        if exc.code!=503:raise
        time.sleep(0.5)
        continue
    assert "astral_authority_postgres_up 1" in body and "astral_authority_redis_up 1" in body
    assert "astral_authority_outbox_pending 0" in body
    break
else:
    raise AssertionError("observer scrape contention deadline")
if sys.argv[1:]!=["recovery"]:
    with urllib.request.urlopen("http://worker:8787/metrics",timeout=10) as r:
        assert "astral_parallel_battles_total" in r.read().decode()
print("Outbox replay deduplication, delivery journal and private worker metrics verified")
