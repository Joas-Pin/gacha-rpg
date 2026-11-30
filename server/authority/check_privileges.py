from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect
with connect() as conn:
    role=conn.execute("SELECT current_user").fetchone()[0]
    assert role in ("astral_runtime","astral_dispatcher","astral_observer","astral_consumer")
    assert conn.execute("SELECT NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole FROM pg_roles WHERE rolname=current_user").fetchone()[0]
    def table(name,privilege):
        return conn.execute("SELECT has_table_privilege(current_user,c.oid,%s) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname||'.'||c.relname=%s",(privilege,name)).fetchone()[0]
    assert not table("astral_authority.control","UPDATE")
    assert not table("astral_data.import_manifest","SELECT")
    assert not table("astral_authority.outbox","DELETE")
    assert not conn.execute("SELECT has_schema_privilege(current_user,'astral_data','CREATE')").fetchone()[0]
    assert table("astral_data.players","UPDATE") == (role=="astral_runtime")
    assert table("astral_data.accounts","SELECT") == (role=="astral_runtime")
    assert table("astral_authority.deliveries","INSERT") == (role=="astral_dispatcher")
    assert table("astral_authority.consumed_events","INSERT") == (role=="astral_consumer")
    if role=="astral_runtime":
        assert not table("astral_authority.deliveries","SELECT")
        assert not conn.execute("SELECT has_column_privilege(current_user,'astral_authority.deliveries','event_id','SELECT')").fetchone()[0]
    if role=="astral_dispatcher":
        assert table("astral_authority.outbox","SELECT")
    if role=="astral_observer":
        assert not table("astral_authority.outbox","SELECT")
        assert conn.execute("SELECT has_column_privilege(current_user,'astral_authority.outbox','id','SELECT')").fetchone()[0]
        assert not conn.execute("SELECT has_column_privilege(current_user,'astral_authority.outbox','created','SELECT')").fetchone()[0]
        assert conn.execute("SELECT has_column_privilege(current_user,'astral_authority.deliveries','event_id','SELECT')").fetchone()[0]
        assert not table("astral_data.receipts","SELECT")
        assert not conn.execute("SELECT has_column_privilege(current_user,'astral_authority.commands','session_hash','SELECT')").fetchone()[0]
        assert conn.execute("SELECT has_column_privilege(current_user,'astral_authority.commands','status','SELECT')").fetchone()[0]
print("Privilege boundaries verified:",role)
