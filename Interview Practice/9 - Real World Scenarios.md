# Chapter 9 — Real-World Backend Scenarios and Troubleshooting

> **How to answer scenario questions:** (1) **Stabilize** — mitigate user impact first (rollback, scale out, feature-flag off, shed load). (2) **Triage with data** — metrics → traces → logs → profiles, narrowing by layer. (3) **Form hypotheses and test them**, one change at a time. (4) **Fix root cause**, (5) **prevent recurrence** (alerts, tests, limits, runbooks, blameless post-mortem). Interviewers reward _methodical_ thinking over a single "magic" answer.

### The universal triage flow

```mermaid
flowchart TD
    A[Alert / user report] --> B{Impact & scope?<br/>all users / one tenant / one endpoint / one region}
    B --> C[Recent change? deploy, config, flag, traffic, dependency]
    C -->|yes| R[Rollback / disable flag → stabilize]
    C -->|no| D[RED metrics: rate, errors, duration]
    D --> E[Which layer? LB → app → cache → DB → downstream]
    E --> F[Traces: slow span?] --> G[Profile / explain / logs]
    G --> H[Root cause → fix → verify → post-mortem]
```

---

## 9.1 🚑 An API suddenly becomes slow. How do you investigate?

**Stabilize/scope:** is it all endpoints or one? all users or some? since when (correlate with deploys, traffic, cron jobs, DB maintenance, dependency incidents)? Check p50/p95/p99 and error rate; compare to baseline.

**Layered investigation**

|Layer|Check|Typical culprits|
|---|---|---|
|Client/edge|CDN, LB metrics, request rate, 5xx/timeouts, TLS|traffic spike, bot/scraper, retry storm|
|App process|CPU, **event loop delay/ELU**, memory/GC, active handles|blocked loop (sync CPU, big JSON, regex), GC thrash, thread pool saturation|
|Dependencies|Distributed trace: which span is long?|slow query, lock wait, N+1, slow 3rd-party API, DNS (`dns.lookup` on thread pool)|
|Database|slow query log, `pg_stat_statements`, active queries (`pg_stat_activity`), locks, connection count, replication lag|missing index/plan regression after stats change, lock contention, long transaction, pool exhaustion|
|Cache|hit ratio, latency, evictions, big keys|cold cache after deploy/flush, stampede, eviction storm|
|Infra|CPU throttling (K8s limits), noisy neighbors, network, disk IOPS, DNS|container CPU limit throttling → latency spikes|

**Fast discriminator:** _Is CPU high?_ → profile (flame graph). _CPU low but latency high?_ → waiting on I/O (DB, downstream, pool, locks) → trace spans. _Latency grows with concurrency?_ → saturation/queueing (pool, thread pool, rate limit, single-threaded hotspot).

**Fixes (examples):** add the missing index / fix the query plan; batch (kill N+1); add timeouts + circuit breaker for the slow dependency; increase pool or reduce transaction time; move CPU work to workers; cache; scale out; shed load. **Prevent:** SLO alerts on p99, query regression tests, load tests in CI, dashboards per dependency, DB slow-query alerts.

---

## 9.2 🚑 A Node.js process consumes excessive memory. How do you debug it?

1. **Characterize:** `rss` vs `heapUsed` vs `external/arrayBuffers`. Steady growth or step growth? Does it drop after GC? Is it tied to a particular endpoint/job? Container OOMKilled (exit 137)?
2. **If `heapUsed` grows** (JS leak): take heap snapshots (baseline → after load → after more load) and use **Comparison** view; inspect retainers. Typical: unbounded Map/array/cache, listeners, timers, closures, request/response objects stored globally, large per-request arrays, promise chains never resolved, in-memory queues growing.
3. **If `rss` grows but heap is flat:** Buffers/streams not consumed, native addons, **fragmentation** (try `jemalloc`), too many worker threads/isolates, big `Buffer.allocUnsafe` pools, compression (`zlib` memory), TLS/socket buffers (slow clients with unconsumed writes → `res.write` backpressure ignored).
4. **If sudden spike:** one request loading a huge payload/file/result set into memory → stream/paginate; JSON parse of huge body → limit sizes.
5. **Mitigate:** set `--max-old-space-size` below container limit; add `maxmemory` style caps to in-process caches; restart policy with graceful drain as a stop-gap (not a fix); alert on memory growth slope.
6. **Verify the fix** under the same load; add a **soak test** and a memory regression alert.

(See also 1.7 and 8.12.)

---

## 9.3 🚑 MongoDB queries become slow as data grows. What do you do?

1. **Identify** slow operations: profiler (`slowms`), `currentOp`, Atlas Performance Advisor, application metrics.
2. **`explain('executionStats')`:** `COLLSCAN` vs `IXSCAN`; ratio `totalDocsExamined / nReturned` (should be ≈1); in-memory `SORT` stage; `keysExamined`.
3. **Indexing:** create compound indexes following **ESR**; remove unused/redundant ones; add partial indexes for hot subsets; use covered queries via projection.
4. **Query shape:** avoid large `skip()` (→ range-based pagination), unanchored regex, `$ne/$nin`, `$where`, huge `$in`; project only needed fields; limit results; avoid `$lookup` on large unindexed collections.
5. **Schema:** documents too large? Unbounded arrays? Apply **subset/bucket/computed** patterns, pre-aggregate with `$merge`, archive old data (TTL/online archive), separate hot/cold collections.
6. **Working set vs RAM:** if indexes + hot data exceed WiredTiger cache → page faults/disk IO → add RAM, shrink indexes, or **shard**.
7. **Scale reads/writes:** secondary reads (tolerating staleness), then sharding with a well-chosen key. Check **replication lag**, lock/ticket saturation, disk IOPS.
8. **Prevent:** index review in code review, query performance tests on production-sized data, alerts on slow query counts and scan ratios.

---

## 9.4 🚑 Redis cache becomes inconsistent with the database. How do you handle it?

**Why it happens:** race between read-miss repopulation and writes (see 6.2); invalidation failure (Redis down/timeouts, crash between DB commit and `DEL`); multiple writers (other services updating DB without invalidating); replication lag if reading cache replicas; TTL too long; cache key mismatch (forgetting a variant).

**Handling**

- **Triage:** targeted purge for affected keys (not `FLUSHALL`: it triggers a stampede); fix data if cache contains corrupted values; check which write path skipped invalidation.
- **Design fixes:** always **delete (not update) after DB commit**; **short TTL as a safety net**; **versioned keys**; invalidate from a **single source** (CDC/outbox event → invalidator) so every writer path is covered; **delayed double-delete**; store a `version/updatedAt` and ignore older values (Lua compare-and-set); use **write-through** for critical entities; for must-be-fresh reads bypass the cache (read from the primary or use `If-Match` semantics).
- **Detect:** background **reconciliation/audit job** sampling cache vs DB and alerting on mismatch rate; metrics for invalidation failures; log cache key + version.
- **Resilience:** if `DEL` fails, retry via a durable queue (outbox) rather than dropping.

---

## 9.5 🚑 A service sees duplicate requests. How do you prevent duplicate processing?

**Sources of duplicates:** client double-click/timeouts + retries; load balancer or SDK auto-retries; **at-least-once** queues redelivering; webhooks redelivered; Kafka rebalances; cron running on multiple instances; users refreshing after POST.

**Defense in depth**

1. **Idempotency keys** at the API (4.9): claim key atomically, store result, replay.
2. **DB uniqueness**: unique constraint on a business key (`(user_id, cart_id)`, `(event_id)`), `INSERT ... ON CONFLICT DO NOTHING`. _The database is the final arbiter._
3. **Consumer inbox/dedupe table** committed in the same transaction as side effects.
4. **Natural idempotency**: conditional updates (`WHERE status='pending'`), "set" operations rather than "increment".
5. **Optimistic locking** (version column / ETag `If-Match`).
6. **Client-side prevention**: disable submit button, request IDs; but never rely on it.
7. **External side effects** (emails/charges): pass provider idempotency keys; record intent before calling out (**outbox**).
8. **Distributed lock** only as an optimization to reduce duplicate work, not as the correctness mechanism.

---

## 9.6 🚑 How would you handle traffic spikes?

**Before the spike (capacity & architecture):** stateless services + **autoscaling** (HPA on CPU + custom metrics like queue lag/RPS; scale _before_ saturation, since new pods take time); **CDN/edge caching** for static and cacheable API responses; **multi-layer caching** with stampede protection; **async processing** (queue write-heavy/slow work; return `202`); **read replicas**; **connection pooling/PgBouncer**; DB capacity; **rate limiting per client/tenant**; pre-warm caches/instances for planned events; load test to know the breaking point; **capacity headroom** (N+1/N+2).

**During the spike (protect the system):** **load shedding** (reject low-priority traffic early with `503`/`429` + `Retry-After`), **prioritization** (checkout over browse), **graceful degradation** (disable recommendations, serve stale data, simplify pages), **feature flags/kill switches**, **queue buffering with backpressure**, **virtual waiting room** for ticket-sale style events, **circuit breakers** on dependencies, **bounded queues/timeouts** to avoid unbounded latency growth ("a queue that's never full is a latency bomb").

**After:** review dashboards, tune autoscaling thresholds, record the new baseline, add regression load tests.

**Distinguish:** legitimate spike vs **abuse/DDoS** (WAF, bot management, IP reputation, CAPTCHA, per-IP limits) vs **retry storm** (clients retrying a failing service → add jitter/backoff/circuit breakers; server `Retry-After`).

---

## 9.7 🚑 How do you prevent one failing microservice from taking down the whole system?

**Mechanisms (layered):**

1. **Timeouts** on _every_ outbound call with deadlines propagated and budgets decreasing downstream.
2. **Circuit breakers** to fail fast and give the dependency time to recover.
3. **Bulkheads**: separate connection pools/concurrency limits per dependency, separate thread/worker pools or queues; isolate critical paths from non-critical ones (e.g. recommendations shouldn't consume checkout's pool).
4. **Retries only with backoff + jitter + budgets**, only for idempotent operations.
5. **Fallbacks/degradation**: cached data, defaults, hide non-essential features.
6. **Async decoupling** with queues/events so the caller does not need the callee to be up; **outbox** for reliability.
7. **Load shedding & rate limiting** at the failing service and at the caller.
8. **Health checks and autoscaling**; readiness that does **not** depend on non-critical downstreams (or you'll cascade-fail the fleet).
9. **Data replication/local read models** to remove synchronous dependencies for reads.
10. **Observability and SLO alerts**, **chaos testing**, runbooks.

**Why cascades occur (Node-specific):** slow dependency → in-flight promises/requests accumulate → memory, sockets and pool slots exhaust → event loop delay → health checks fail → pods restart → traffic concentrates on remaining pods → full outage. Timeouts + concurrency limits cut this chain.

---

## 9.8 🏗️🚑 How would you design a reliable background job processing system?

See **7.11** for the architecture. In the scenario answer emphasize: durable broker; **at-least-once + idempotent handlers**; lease/visibility timeouts and heartbeats; retries with backoff & jitter; DLQ + replay + alerts; outbox for atomic enqueue; rate limiting/concurrency control; priorities and tenant fairness; autoscale on queue age; graceful shutdown; observability (queue depth, age, failure rate); leader-elected scheduler for cron; poison-job handling; and **runbooks** for stuck/failed jobs.

---

## 9.9 🚑 How do you handle graceful shutdown without losing in-flight requests?

See **3.10** for code. Scenario summary: on `SIGTERM` flip **readiness** to failing → wait for LB/endpoint propagation (preStop sleep) → `server.close()` + close idle keep-alive connections → let in-flight requests finish (bounded by a deadline) → stop consumers/workers and finish or release jobs → flush logs/metrics → close DB/Redis/Kafka → exit; hard-kill timer as a backstop; `terminationGracePeriodSeconds` > total drain; PID 1/`tini` and exec-form `CMD`; WebSockets told to reconnect with jitter. Make handlers **idempotent** anyway, because forced kills (OOM, node loss) still happen.

---

## 9.10 🚑 How do you debug production issues?

**Principles:** **observability before you need it** (structured logs with correlation IDs, RED/USE metrics, distributed tracing, profiling endpoints behind auth); **don't change prod blindly**; **reproduce** locally/staging using production-shaped data or traffic replay when possible.

**Playbook**

1. **Define the symptom** precisely (what, who, since when, how many).
2. **Check recent changes** (deploys, config, flags, migrations, dependency/provider status).
3. **Mitigate** (rollback/flag/scale/shed) before deep dive.
4. **Follow a request** by `requestId`/`traceId` across services; find the slow/failed span.
5. **Compare** healthy vs unhealthy instances/users/regions (differences reveal causes).
6. **Use safe live tools:** metrics and logs first; then `--inspect` via port-forward on **one drained instance**, CPU profile for 30 s, heap snapshot on a drained instance, `strace`/`lsof`/`ss`, `kubectl top/describe/events`, DB `EXPLAIN` on a replica.
7. **Increase log verbosity temporarily and narrowly** (per-tenant/per-request debug flag) instead of globally.
8. **Write the post-mortem** (timeline, root cause, contributing factors, detection gap, action items with owners).

---

## 9.11 🚑 How do you handle database connection pool exhaustion?

**Symptoms:** requests hang then `timeout exceeded when trying to connect`; pool `waitingCount` grows; DB shows many `idle in transaction` sessions or `max_connections` reached; latency spikes while DB CPU is low.

**Diagnose:** `pool.totalCount/idleCount/waitingCount` metrics; `SELECT state, count(*) FROM pg_stat_activity GROUP BY 1`; look for **long-running transactions** and **`idle in transaction`**; slow queries holding connections; deploy scale-out (pods × `max`) exceeding `max_connections`.

**Root causes & fixes**

|Cause|Fix|
|---|---|
|**Connection leak** (missing `release()` on error path)|`try/finally`, use helper `withTx`; lint/tests; pool leak detection|
|Slow queries / lock waits holding connections|Optimize/index, `statement_timeout`, `lock_timeout`, `idle_in_transaction_session_timeout`|
|**External calls inside transactions** (HTTP/email while holding a connection)|Do I/O outside the transaction; outbox|
|Burst traffic > pool size|Bounded queue + fail fast (`connectionTimeoutMillis`), rate limit, scale DB/read replicas, cache|
|Too many app instances × pool size|Right-size pool; **PgBouncer/RDS Proxy** (transaction pooling)|
|Serverless fan-out|Proxy/pooler or HTTP-based DB access|
|N+1 queries inflating usage|Batch/join/DataLoader|

**Design rules:** pool size small and deliberate; queueing in the app is better than overloading the DB; **always set timeouts**; separate pools (or priorities) for critical vs batch workloads (bulkhead); monitor pool wait time as an SLI.

---

## 9.12 🚑 How do you handle failures in external API integrations?

1. **Never block forever:** connect + response **timeouts**, overall deadline, `AbortSignal`.
2. **Retry** transient failures (timeouts, 429/5xx) with **exponential backoff + jitter**, honoring `Retry-After`, only for idempotent calls or with idempotency keys; cap attempts and total time.
3. **Circuit breaker** + **bulkhead** per provider.
4. **Rate-limit yourself** to the provider's quotas (token bucket / queue) so you don't trigger 429s.
5. **Fallbacks:** secondary provider (payments, SMS, email), cached last-known-good data, degrade features, "pending" states.
6. **Async + reliability:** put the call behind a queue/job with retries and DLQ when the user doesn't need an immediate answer; persist intent first (outbox).
7. **Idempotency & reconciliation:** unknown outcome after timeout (did the charge succeed?) → don't blindly retry; use idempotency key and later **reconcile** via provider API/webhooks.
8. **Validate & isolate:** treat provider responses as untrusted (schema validation), **anti-corruption layer/adapter** so provider quirks don't leak into your domain, version pin SDKs.
9. **Observability:** per-provider latency/error metrics, alerts on error rate, request/response logging (redacted), status page monitoring.
10. **Contract & chaos tests:** mock failures (latency, 500s, malformed payloads) in tests.

---

## 9.13 Additional production scenarios 🚑

### A. Event loop blocked / CPU spike after deploy

**Signals:** high ELU, p99 event-loop delay, health checks time out, throughput drops. **Likely:** new sync loop/`JSON.parse` of huge payload/regex backtracking/`bcrypt` sync/large array sort. **Steps:** CPU profile under load → find the wide frame → offload to worker thread/queue, stream, bound input size, replace regex (anchors/`re2`), cache results. **Mitigate:** rollback.

### B. Zero-downtime deployment with a breaking database change

Use **expand → migrate → contract**: (1) add new column/table (backward-compatible, nullable/default); (2) deploy code that **writes both** and reads old; (3) **backfill** in batches (throttled, resumable, idempotent); (4) switch reads to new; (5) stop writing old; (6) later drop old. Avoid long locks: `CREATE INDEX CONCURRENTLY`, `lock_timeout`, `NOT VALID` constraints, no table rewrites in peak, test migration on production-sized data; keep **rollback compatibility** (old and new code must run against the same schema during rollout).

### C. Thundering herd after a restart/outage

Clients and caches all reconnect/refill simultaneously. **Fix:** jittered reconnect/backoff, slow start, staggered rollouts, connection limits, request coalescing, cache pre-warm, rate limiting at the edge, readiness gating, gradual traffic ramp.

### D. Race condition causing negative inventory / double booking

Check-then-act across requests. **Fix:** atomic conditional update (`UPDATE ... SET stock = stock - 1 WHERE id=? AND stock >= 1`), `SELECT ... FOR UPDATE`, optimistic locking, DB `CHECK (stock >= 0)`, reservation with TTL for carts, serialize per-key via queue partitioning. Never rely on application-level locks alone.

### E. Slow Kafka consumer / growing lag

Measure lag per partition; find slow handler/downstream; add consumers (≤ partitions); increase batch size/parallelism **per key-safe** boundaries; make processing idempotent & non-blocking; check rebalance loops (`max.poll.interval.ms`); partition skew/hot key → better key; consider backpressure to producers; isolate poison messages with retry/DLQ topics.

### F. Webhook flood / provider retries overwhelm you

Acknowledge quickly (persist + enqueue), dedupe by event ID, rate limit by provider IP range/signature, scale workers on queue depth, protect DB with batching, return `429`/`503` + `Retry-After` carefully (providers retry).

### G. Secrets leaked (API key committed or in logs)

**Rotate immediately** (revoke key first), audit usage logs for abuse, remove from history if needed (but assume compromised), add secret scanning (pre-commit, CI), move to secret manager, scoped short-lived credentials, log redaction, post-mortem.

### H. Large payload / OOM from a single request

Limit body size at proxy and parser, stream uploads/downloads, paginate queries with hard caps, reject deep/huge JSON (limit depth/array length), per-request memory budgeting, timeouts; guard GraphQL query depth/complexity.

### I. Time-related bugs (timezones, DST, clock skew)

Store/compute in **UTC**; convert at the edges; store IANA zone for user-local scheduling; avoid `Date` arithmetic across DST (use Temporal/`date-fns-tz`/Luxon); NTP in infra; don't rely on clocks across nodes for ordering (use logical clocks/DB sequences); token expiry `clockTolerance`.

### J. Database failover happened: what breaks?

Connections drop; pool must reconnect (set `keepAlive`, `connectionTimeoutMillis`, retry idempotent queries); DNS caching of old primary IP (respect TTL; `dns` lookups in Node aren't cached by default but your pool's long-lived sockets are); in-flight transactions are lost (retry safely); replication lag → possible lost acknowledged writes with async replication; apps should **retry with backoff**, health checks shouldn't flap, and writes should be idempotent. Run **game days** to test.

### K. Memory/connection leak from a library (e.g. HTTP client without keep-alive/agent misuse)

`ss`/`lsof` shows thousands of `TIME_WAIT`/`ESTABLISHED`; **reuse an `Agent` with keep-alive and `maxSockets`**; always consume or cancel response bodies; set timeouts; use `undici` pools.

---
