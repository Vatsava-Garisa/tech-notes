# Chapter 10 — Rapid-Fire Review, Behavioural Prompts and Final Revision Checklist

## 10.1 Frequently Asked vs Supporting Topics (Priority Map)

|Priority|Topics|
|---|---|
|🔥 **Asked in almost every senior loop**|Event loop (browser vs Node phases), promises/async-await pitfalls, closures/`this`/prototypes, Node streams + backpressure, worker threads vs cluster vs child processes, error handling & graceful shutdown, REST/HTTP semantics, JWT/session/OAuth, caching strategies + stampede, SQL indexes/transactions/isolation, MongoDB modeling + indexing, idempotency, queues/Kafka basics, microservices vs monolith, resilience patterns, one full system design, production debugging stories|
|📚 **Supporting / follow-up depth**|V8 internals/hidden classes, generators/symbols, WeakRef, TS conditional/mapped types, `.d.ts`, tsconfig details, HTTP/3, Buffers, EventEmitter internals, OWASP details, Redis cluster slots, Mongo sharding internals, Redlock debate, DDD tactical patterns, CRDTs, event sourcing|

## 10.2 Rapid-Fire Q&A (aim for ≤ 30 seconds each)

|#|Question|Crisp answer|
|---|---|---|
|1|Is Node single-threaded?|JS execution is; the process uses libuv's thread pool, V8 helper threads, and optional workers.|
|2|What blocks the event loop?|Sync CPU work, sync fs/crypto, huge JSON, catastrophic regex, long loops.|
|3|`nextTick` vs `setImmediate`?|`nextTick` runs before the loop continues (before promises); `setImmediate` runs in the check phase after poll.|
|4|Why can `Promise.all` be dangerous?|Fail-fast without cancelling others; unbounded concurrency exhausts resources.|
|5|`Promise.allSettled` vs `all`?|`allSettled` never rejects and reports every outcome.|
|6|What is backpressure?|A signal that the consumer is slower than the producer; `write()` returns false → wait for `'drain'`.|
|7|Worker threads vs cluster?|Workers: CPU parallelism in one process, can share memory. Cluster: multiple processes sharing a server port to use all cores.|
|8|`process.on('uncaughtException')` use?|Log and exit; state is unknown. Not for recovery.|
|9|What does `await` do under the hood?|Suspends the async function and resumes as a microtask when the promise settles.|
|10|`==` vs `===`?|Loose with coercion vs strict. Only `x == null` is idiomatic.|
|11|`let` vs `var` vs `const`?|Block vs function scope, TDZ, rebinding rules.|
|12|Arrow function differences?|Lexical `this`/`arguments`, no `new`, no `prototype`.|
|13|What is a closure?|Function + its lexical environment, enabling private state and factories.|
|14|Shallow vs deep copy?|Shallow shares nested references; deep duplicates recursively (`structuredClone`).|
|15|`Map` vs `Object`?|`Map`: any key type, ordered, size, no prototype pitfalls; Object: fixed-shape records and JSON.|
|16|`type` vs `interface`?|Interface merges and extends cleanly; type supports unions/mapped/conditional types.|
|17|`unknown` vs `any`?|`unknown` forces narrowing; `any` disables checking.|
|18|When does TS check at runtime?|Never; types are erased. Use Zod/validators at boundaries.|
|19|What is `never` for?|Exhaustiveness and functions that don't return.|
|20|Discriminated union?|Union with a literal tag property that enables narrowing.|
|21|`401` vs `403`?|Unauthenticated vs authenticated-but-forbidden.|
|22|PUT vs PATCH?|Replace the whole resource vs partial update.|
|23|Idempotent methods?|GET, HEAD, PUT, DELETE, OPTIONS (POST/PATCH not by default).|
|24|JWT vs session?|Stateless/bearer, hard to revoke vs server state, easy to revoke.|
|25|OAuth vs OIDC?|Authorization/delegation vs authentication layer (ID token) on OAuth.|
|26|What is CORS?|Browser-enforced relaxation of the same-origin policy via response headers.|
|27|CSRF defense?|SameSite cookies, CSRF tokens, Origin checks, no state change on GET.|
|28|Offset vs cursor pagination?|Offset is O(offset) and unstable; cursor/keyset is index-friendly and stable.|
|29|ACID?|Atomicity, Consistency, Isolation, Durability.|
|30|Default isolation in PG vs MySQL?|Read Committed vs Repeatable Read.|
|31|Phantom read?|Re-running a range query returns different rows because of concurrent inserts.|
|32|Composite index rule?|Leftmost prefix; equality columns first, range/sort last.|
|33|Why not index everything?|Write amplification, memory, planner overhead.|
|34|N+1 problem?|One query for the list plus one per item; fix with joins/batching.|
|35|Embedding vs referencing (Mongo)?|Embed bounded, co-accessed data; reference unbounded/shared data.|
|36|ESR rule?|Equality, Sort, Range ordering in compound indexes.|
|37|Shard key qualities?|High cardinality, even distribution, non-monotonic, appears in queries.|
|38|Read concern/write concern?|Consistency of reads / durability acknowledgment of writes (`majority`).|
|39|Redis single-threaded implication?|Commands are atomic; slow commands block everyone.|
|40|Cache-aside?|Read cache, on miss load DB and populate; invalidate on write.|
|41|Cache stampede fix?|Single-flight/locks, stale-while-revalidate, jittered TTL.|
|42|Cache penetration fix?|Negative caching, Bloom filter, validation.|
|43|Kafka ordering guarantee?|Per partition only.|
|44|Consumer group parallelism limit?|Number of partitions.|
|45|At-least-once + ? = effectively once|Idempotent consumers.|
|46|Outbox pattern solves?|Dual-write problem between DB and broker.|
|47|Saga?|Sequence of local transactions with compensations.|
|48|CAP in one line?|During a partition choose consistency or availability.|
|49|Circuit breaker states?|Closed → Open → Half-open.|
|50|Retry best practice?|Backoff + jitter + limits + idempotency; retry at one layer only.|
|51|Bulkhead?|Isolate resource pools so failures don't spread.|
|52|Horizontal vs vertical scaling?|More machines (needs statelessness) vs bigger machine.|
|53|Why modular monolith first?|Boundaries without distributed-system costs.|
|54|What does an API gateway do?|Routing, auth, rate limits, TLS termination, aggregation.|
|55|Aggregate in DDD?|Consistency boundary with a root enforcing invariants.|
|56|Dependency inversion?|Depend on abstractions; inject implementations.|
|57|RED vs USE?|Rate/Errors/Duration for services; Utilization/Saturation/Errors for resources.|
|58|How to find a memory leak?|Heap snapshots compare, retainers, fix unbounded growth.|
|59|PID 1 problem in Docker?|No signal/zombie handling; use `--init`/tini and exec-form CMD.|
|60|Liveness vs readiness?|Restart me vs send me traffic.|

## 10.3 Behavioural and Leadership Prompts for Senior Roles

Prepare **STAR-format** stories (Situation, Task, Action, Result) with metrics and _what you would do differently_:

1. A production incident you led or resolved: detection, mitigation, root cause, prevention.
2. A major performance improvement (numbers: p99 before/after, cost, throughput).
3. A system you designed from scratch: key trade-offs, alternatives rejected, what failed.
4. A technical disagreement you resolved; how you used data/prototypes/ADRs.
5. Mentoring a junior engineer; raising code quality; introducing a practice (testing, observability, code review standards).
6. A migration (monolith → services, JS → TS, DB migration) executed with zero/minimal downtime.
7. A time you simplified something (removed complexity) or said "no" to scope.
8. A mistake you made in production and what changed afterwards.
9. How you estimate, break down, and de-risk large projects; how you communicate with product/stakeholders.
10. Why this company/role; how you keep up with the ecosystem.

**Signals interviewers look for at senior level:** ownership, trade-off reasoning, operational maturity (on-call, SLOs), clear communication, pragmatism over dogma, mentoring and influence beyond own code.

## 10.4 Questions You Should Ask the Interviewer

- How do you deploy and roll back? Deployment frequency? On-call load and incident culture?
- What are the SLOs, and how do you handle error budgets?
- Biggest scaling/reliability pain right now? Biggest tech debt?
- How are architectural decisions made (ADRs/RFCs)? Testing strategy and CI time?
- How are services owned? What does career growth look like for seniors?

## 10.5 Suggested Study Plan (4 Weeks)

|Week|Focus|Output|
|---|---|---|
|1|JS core + async internals, TS fundamentals/advanced|Re-implement Chapter 8.1–8.7 from memory; explain event-loop output questions aloud|
|2|Node internals, API design, auth, security, databases (SQL + Mongo)|Build a small API with auth, pagination, idempotency, validation, tests; explain indexes with `EXPLAIN`|
|3|Redis/caching, queues/Kafka, distributed patterns, resilience|Add Redis cache-aside + BullMQ worker + outbox to the API; simulate failures|
|4|System design (all six case studies), scenarios, mocks|6 whiteboard designs timed at 40 min; 2 mock interviews; revise Chapter 10|

---

## 10.6 ✅ Final Senior-Level Interview Revision Checklist

Tick each item only when you can **explain it from first principles, write the code, and name the trade-offs**.

### JavaScript

- [ ] Execution context, scope chain, closures (and closure-related leaks)
- [ ] Hoisting/TDZ; `var` vs `let/const` in loops
- [ ] `this` rules, `call/apply/bind`, arrow functions; lost-`this` fixes
- [ ] Prototype chain, `new`, class sugar, private fields, prototype pollution
- [ ] Event loop: call stack, microtasks vs macrotasks, ordering questions (incl. ESM vs CJS gotcha)
- [ ] Promise states/chaining/combinators; async/await pitfalls; `return await`; unhandled rejections
- [ ] GC (generational, mark-sweep), common leaks, how to use heap snapshots
- [ ] Shallow vs deep copy; `structuredClone` limits
- [ ] Coercion & equality tables; floating-point/money handling
- [ ] Debounce, throttle, currying, memoize, compose/pipe
- [ ] Iterators/generators/async iterators; Symbols
- [ ] ESM vs CJS (live bindings, cycles, top-level await, interop)
- [ ] Map/Set/WeakMap/WeakSet/WeakRef; immutability and freeze limits
- [ ] V8 optimization basics (shapes, inline caches, deopts)

### TypeScript

- [ ] Inference vs annotation; `satisfies`; `as const`
- [ ] `type` vs `interface`; unions, intersections, discriminated unions + exhaustiveness
- [ ] Generics + constraints + defaults; utility types; custom mapped/conditional types; `infer`
- [ ] Narrowing, type guards, assertion functions; `unknown/any/never/void`
- [ ] Enums vs unions; overloads; structural typing + branding; assertions are not casts
- [ ] `.d.ts`, module augmentation, `tsconfig` strict options (`noUncheckedIndexedAccess`, `NodeNext`, `verbatimModuleSyntax`)
- [ ] Typed Express + runtime validation (Zod); typed config; Result types; DI-friendly architecture

### Node.js

- [ ] Architecture (V8 + libuv), event loop phases, `nextTick/setImmediate/setTimeout`
- [ ] Thread pool: what uses it, how to size, incident pattern
- [ ] Worker threads vs child processes vs cluster; choosing in containers
- [ ] Streams: types, `pipeline`, backpressure, large-file processing
- [ ] Buffers, EventEmitter gotchas, AsyncLocalStorage
- [ ] Error classification, `uncaughtException`/`unhandledRejection` policy
- [ ] Graceful shutdown (K8s flow, PID 1, keep-alive handling, jobs/consumers)
- [ ] Security checklist (injection, SSRF, path traversal, ReDoS, supply chain, permissions)
- [ ] Profiling/debugging toolbox (CPU/heap profiles, ELU, diagnostic reports)

### Backend & APIs

- [ ] REST principles, methods/idempotency, status codes, headers, problem-details errors
- [ ] HTTP/1.1 vs 2 vs 3; TLS handshake basics
- [ ] AuthN vs AuthZ; JWT pitfalls; refresh-token rotation; OAuth2 + PKCE; OIDC; BOLA
- [ ] Cookies, CORS (preflight), CSRF
- [ ] Rate limiting algorithms (+ Redis implementation); API versioning
- [ ] Keyset pagination; validation; centralized error handling; middleware lifecycle
- [ ] Idempotency keys end-to-end
- [ ] WebSockets vs SSE vs long polling; scaling WebSockets
- [ ] Uploads (presigned/multipart/resumable), streaming, security
- [ ] Logging/metrics/tracing, RED/USE, SLOs
- [ ] OWASP Top 10 / API Top 10 mapping to mitigations
- [ ] HTTP caching (Cache-Control, ETag, conditional requests)
- [ ] Background jobs, cron in multi-instance, webhooks (sign, dedupe, ack fast)

### Databases

- [ ] Normal forms, denormalization trade-offs
- [ ] Joins/algorithms, index types, composite index rule, covering/partial, non-sargable pitfalls
- [ ] Reading `EXPLAIN ANALYZE`; N+1; slow-query workflow
- [ ] ACID, MVCC, isolation levels & anomalies, write skew, locking strategies, deadlocks, `SKIP LOCKED`
- [ ] Constraints as concurrency guards; migrations without downtime
- [ ] Connection pooling sizing; PgBouncer modes; pool exhaustion playbook
- [ ] Mongo architecture, modeling patterns, ESR indexing, aggregation, transactions
- [ ] Replica sets, read/write concerns, sharding & shard-key selection, performance checklist
- [ ] SQL vs NoSQL decision framework

### Caching, Messaging, Distributed Systems

- [ ] Redis data structures + persistence/replication/cluster/eviction; Lua atomicity
- [ ] Cache patterns; invalidation races; stampede/penetration/avalanche/hot key
- [ ] Queue vs pub/sub vs streaming; Kafka concepts (partitions, groups, offsets, ISR, acks)
- [ ] RabbitMQ/BullMQ/SQS differences; choosing a broker
- [ ] Delivery semantics; retries/backoff; DLQ; idempotent consumers; ordering
- [ ] Eventual consistency; outbox; saga (orchestration/choreography); 2PC trade-offs
- [ ] CAP/PACELC; consistency models; distributed locks + fencing tokens
- [ ] Timeouts, retries, circuit breaker, bulkhead, load shedding, hedging

### System Design & Architecture

- [ ] Monolith vs modular monolith vs microservices; strangler migration
- [ ] API gateway/BFF, load balancing (L4/L7, algorithms), scaling ladder, replication/sharding, service discovery
- [ ] Sync vs async communication; EDA, CQRS, event sourcing trade-offs
- [ ] DDD (bounded contexts, aggregates), Clean/Hexagonal, SOLID, patterns, DI
- [ ] HA/DR: RTO/RPO, multi-AZ/region, safe deployments
- [ ] Can whiteboard: notification system, auth system, URL shortener, chat app, file pipeline, job processor
- [ ] Back-of-envelope estimation and bottleneck analysis

### Coding & Scenarios

- [ ] Implemented from scratch: debounce/throttle, Promise combinators, deepClone, EventEmitter, LRU, concurrency limiter, retry+backoff, rate limiter, polyfills
- [ ] Stream-based large file processing
- [ ] Solved array/string/recursion problems with complexity analysis
- [ ] Can predict outputs for event-loop/closure/coercion puzzles
- [ ] Rehearsed scenario playbooks: slow API, memory leak, slow Mongo, cache inconsistency, duplicates, traffic spikes, cascading failures, pool exhaustion, external API failures, production debugging
- [ ] Have 6–8 STAR stories with metrics ready

---
