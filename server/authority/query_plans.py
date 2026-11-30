"""Fixed read-only query plans. Output only node types and cost/row estimates."""
import json
import psycopg

QUERIES = {
    "command_backlog": ("SELECT status,count(*),count(*) FILTER (WHERE status='running' AND lease_until<=extract(epoch from clock_timestamp())*1000),min(created) FILTER (WHERE status IN ('queued','running')) FROM astral_authority.commands GROUP BY status", ()),
    "pending_outbox": ("SELECT o.id,o.player_id,o.revision,o.op,o.created FROM astral_authority.outbox o WHERE NOT EXISTS(SELECT 1 FROM astral_authority.deliveries d WHERE d.event_id=o.id) ORDER BY o.created,o.id LIMIT 16", ()),
    "receipt_order": ("SELECT receipt_order FROM astral_data.receipts WHERE player_id=%s ORDER BY receipt_order LIMIT 1", ("00000000-0000-0000-0000-000000000000",)),
}
ROLE_QUERIES = {
    'astral_observer': ('command_backlog',),
    'astral_dispatcher': ('pending_outbox',),
    'astral_runtime': ('receipt_order',),
}

def shape(plan):
    return {"node": plan["Node Type"], "cost": plan["Total Cost"], "rows": plan["Plan Rows"],
            "children": [shape(p) for p in plan.get("Plans", [])]}
def main():
    with psycopg.connect(connect_timeout=3) as conn:
        conn.execute("SET TRANSACTION READ ONLY")
        conn.execute("SET LOCAL statement_timeout='3s'")
        role = conn.execute('SELECT current_user').fetchone()[0]
        if role not in ROLE_QUERIES:
            raise RuntimeError('query plans require a scoped runtime, observer or dispatcher role')
        result = {}
        for name in ROLE_QUERIES[role]:
            query, args = QUERIES[name]
            plan = conn.execute("EXPLAIN (FORMAT JSON) " + query, args).fetchone()[0][0]["Plan"]
            result[name] = shape(plan)
        print(json.dumps(result, indent=2))
if __name__ == "__main__":
    main()
