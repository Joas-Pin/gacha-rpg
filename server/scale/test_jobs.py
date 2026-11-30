"""CI-only fencing and Redis admission checks on the isolated fixture."""
import sys
import uuid
from data import connect
from jobs import enqueue,claim,finish,simulate,admission

def main():
    player=str(uuid.UUID(sys.argv[1]))
    with connect() as conn:
        job_id=uuid.uuid4()
        enqueue(conn,job_id,player,1)
        assert enqueue(conn,job_id,player,1)["status"]=="queued"
        old=claim(conn)
        assert old["id"]==job_id and old["attempts"]==1
        # Simulate worker crash without waiting 45 seconds.
        conn.execute("UPDATE astral_queue.jobs SET lease_until=now()-interval '1 second' WHERE id=%s",(job_id,))
        new=claim(conn)
        assert new["id"]==job_id and new["attempts"]==2 and old["lease_token"]!=new["lease_token"]
        assert not finish(conn,old,{"ok":True,"preview":True})
        result=simulate(new)
        assert result["ok"] and result["preview"] and result["result"]["waves"]
        assert finish(conn,new,result)
        assert not finish(conn,new,result)
        row=conn.execute("SELECT status,profile,attempts FROM astral_queue.jobs WHERE id=%s",(job_id,)).fetchone()
        assert row==("done",None,2)
        assert enqueue(conn,job_id,player,1)["status"]=="done"
        # Independent Redis subject, shared counters across client connections.
        subject="ci-"+str(uuid.uuid4())
        for _ in range(10):
            admission(subject)
        try:
            admission(subject)
        except ValueError as exc:
            assert str(exc)=="preview_rate_limited"
        else:
            raise AssertionError("Redis limit did not apply")
    print("Lease recovery, fencing, preview isolation and Redis admission verified")

if __name__=="__main__":
    main()
