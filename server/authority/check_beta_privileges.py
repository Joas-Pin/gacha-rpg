import psycopg
with psycopg.connect(connect_timeout=3) as conn:
    assert conn.execute("SELECT current_user").fetchone()[0]=="astral_runtime"
    for table,privilege in (("policy","UPDATE"),("members","UPDATE"),("invites","INSERT"),("privacy_requests","UPDATE"),("audit","SELECT"),("members","DELETE"),("privacy_requests","DELETE"),("invites","DELETE")):
        assert not conn.execute("SELECT has_table_privilege(current_user,%s,%s)",("astral_beta."+table,privilege)).fetchone()[0]
    assert conn.execute("SELECT has_column_privilege(current_user,'astral_beta.invites','used_by','UPDATE')").fetchone()[0]
    assert not conn.execute("SELECT has_column_privilege(current_user,'astral_beta.invites','expires','UPDATE')").fetchone()[0]
print("Closed-beta runtime privileges verified")
