from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scale"))
from data import connect
with connect() as conn:
    assert conn.execute("SELECT current_user").fetchone()[0]=="astral_runtime"
    assert conn.execute("SELECT NOT rolsuper AND NOT rolcreatedb AND NOT rolcreaterole FROM pg_roles WHERE rolname=current_user").fetchone()[0]
    assert conn.execute("SELECT has_table_privilege(current_user,'astral_data.players','UPDATE')").fetchone()[0]
    assert not conn.execute("SELECT has_table_privilege(current_user,'astral_authority.control','UPDATE')").fetchone()[0]
    assert not conn.execute("SELECT has_table_privilege(current_user,'astral_data.import_manifest','SELECT')").fetchone()[0]
    assert not conn.execute("SELECT has_table_privilege(current_user,'astral_authority.outbox','DELETE')").fetchone()[0]
    assert not conn.execute("SELECT has_schema_privilege(current_user,'astral_data','CREATE')").fetchone()[0]
print("Runtime privilege boundaries verified")
