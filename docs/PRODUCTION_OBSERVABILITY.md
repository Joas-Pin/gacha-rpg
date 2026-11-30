# Production Observability, Resilience & Supply Chain v0.0.38

Private Authority Lab candidate. SQLite schema 6 and PostgreSQL authority ops schema 2 are unchanged. No new secrets, database migration, public ingress or automatic release.

## Failure isolation

PostgreSQL pool acquisition and standalone probe queries, and Redis admission commands, have separate per-process circuits. Three consecutive failures open a circuit for 3 seconds; one half-open probe is allowed, then success closes it. Late success from an older generation cannot close a newer open circuit. PG scoped transactions are never interrupted by the breaker and no SQL mutation is automatically retried. Redis failure rejects new API admission with 503; already durably accepted jobs retain normal fenced processing. No stale gameplay results or bypass of distributed rate limits. Never retry with a different idempotency key if a commit outcome is uncertain.

Pool total, idle, waiting, configured maximum and discarded connections are exported. Circuit state is 0 closed, 1 half-open, 2 open; transition/rejection counts are cumulative process counters.

## Observability

The optional OTLP/HTTP JSON exporter emits fixed-name spans for HTTP, PostgreSQL, Redis, Godot RPC and worker execution, with process-specific service instance IDs, bounded sample and queue. It does not capture SQL text/parameters, raw URLs, bearer tokens, usernames, player IDs or profile contents. No incoming untrusted trace context. No network export when disabled. Collector failures are best effort, bounded and never change the result of gameplay. This is a lightweight custom OTLP exporter, not the OpenTelemetry SDK; API and worker roots are independent (no persisted trace context across the durable job boundary). The collector debug exporter writes only basic summaries and has no durable trace backend or public port.

Enable explicitly after updating the private lab:
```bash
authority -f compose.authority.observability.yaml up -d --build --wait --scale worker=3 api-a api-b worker dispatcher observer consumer otel
authority -f compose.authority.observability.yaml up -d --force-recreate --wait gateway prometheus
authority -f compose.authority.observability.yaml up -d --wait grafana
authority -f compose.authority.observability.yaml logs --tail=20 otel
```
Optional ASTRAL_TRACE_SAMPLE from 0 to 1 (default 0.1). Collector resides on the isolated backend network; keep /metrics, /ready and collector private. For TLS add the existing TLS override to both lifecycle commands; do not accidentally revert its port mapping. To disable traces recreate APIs/workers with base compose only and stop collector explicitly.

Grafana adds API p95 latency, 30-day availability, error budget remaining, pool saturation and circuit/trace signals. Provisional SLO 99.5% availability: API-handled v1 non-OPTIONS requests, with 429, 499 (aborted) and 5xx counted as bad; ordinary deterministic 4xx counted as handled. No traffic yields undefined ratios. This is an API-layer SLI, not an external end-to-end availability claim: gateway rejections, outages before the API, DNS/TLS and missing scrape intervals require independent blackbox monitoring. Prometheus keeps up to 31 days subject to the existing 512 MB size cap; partial history is not a complete 30-day SLO. Fast burn alert uses both 5m and 1h windows. Alert routing to on-call and durable traces are not configured.

## Query tuning, failure tests and capacity

Observer combines command count, expired lease count and oldest pending creation in a single grouped scan. Fixed read-only EXPLAIN summaries report node types/estimated costs only. CI captures query-plan estimates in the disposable database, not production timings or proof of an index improvement.

Existing real crash/lease/Redis/restore tests are extended with actual collector, PostgreSQL and Redis outages. CI tests successful OTLP export and recovery without blocking healthy gameplay, circuit transitions, recovery with the same database, and parses SLO rules. The isolated CI fixture is never the production database.

Manual sustained test on a disposable private lab (synthetic guest accounts, max four):
```bash
ASTRAL_LOAD_PLAYERS=4 ASTRAL_LOAD_DURATION_SECONDS=1800 node tools/authority_benchmark.mjs > release-evidence/benchmark.json
```
The Live Service CI manual workflow input authority_soak_seconds accepts 0 or 300..1800; PR runs keep the short smoke. The benchmark is bounded by existing rate/admission limits and not a production capacity certification. CI artifact astral-authority-ci-evidence includes benchmark, query plan and actual isolated dump/restore comparison seconds. RTO/RPO are intentionally null: a quiesced fixture restore is not a measured incident recovery or offsite RPO.

## Immutable inputs

Direct GitHub Actions references in the three workflows are pinned to full verified commit SHAs. The build-input script resolves actual registry manifest digests and exact wheel SHA-256 hashes from PyPI release metadata, never fabricates them. It validates every direct workflow use and Python requirements. CI applies candidates to its disposable checkout before Docker builds and hash-locked wheel installation, and publishes astral-build-chain. Candidate files retain their repo-relative paths.

Review the actual artifact and commit only verified candidate inputs; rerun CI with the committed sources. A private checkout without a Python lock retains its existing pinned-version install; with the lock Docker uses pip --only-binary=:all: --require-hashes. npm ci is mandatory. The production gate rejects candidates that exist only in CI. Base apt packages, Godot binary, SDK toolchain, nested third-party action dependencies and built-image provenance are not fully locked or attested.

## Release policy v3

From a clean exact main checkout, collect real evidence and assemble:
```bash
mkdir -p release-evidence
node tools/collect_ci_evidence.mjs Joas-Pin/gacha-rpg > release-evidence/ci.json
# Place reviewed benchmark.json, recovery.json, review.json,
# supply-chain.json and build-chain.json from the same commit in that directory.
node tools/assemble_release_evidence.mjs release-evidence
node tools/release_gate.mjs release-evidence
```
The assembler refuses missing/wrong-commit files and refuses to overwrite an existing manifest. Policy v3 additionally verifies image/workflow/Python input hashes against the exact committed Git tree and requires the existing audit/SBOM hash summaries. Keep the original audit and SBOM files for manual review; the gate does not independently attest those reports. Manual reviews and target-like capacity, measured disaster recovery, image integrity, offsite backup, device and security tests remain necessary. Neither CI nor the gate grants deployment authority.

## Update

Stop old writers and gateway, verify a private backup with tools/backup_authority.sh, then update code. Restart the same services with their previous private/TLS overrides and no volume deletion. No new schema upgrade from v0.0.37. Old/new mixed runtimes are not a tested configuration. Do not run down -v on persistent data.

Query plan privilege boundaries: execute `query_plans.py` in the observer for command backlog, dispatcher for the real pending-outbox projection and ordering, and runtime for receipt lookup. The observer keeps column-level SELECT on outbox.id only. CI requires one expected plan from each role and checks that observer cannot read outbox.created. No database grants are widened.
