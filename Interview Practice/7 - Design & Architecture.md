# Chapter 7 — System Design and Software Architecture

> **Senior-level interviews weight this chapter heavily.** The expectation is not memorized diagrams but _structured thinking_: clarify requirements, estimate scale, propose a design, then discuss trade-offs, bottlenecks and failure modes.

## 7.1 Monolith vs Microservices vs Modular Monolith

### 🔥🏗️ Q1. Monolith vs microservices: how do you decide?

| |**Monolith**|**Modular Monolith**|**Microservices**|
|---|---|---|---|
|Deployment unit|One|One|Many, independent|
|Module boundaries|Often blurred|**Enforced** (public interfaces, no cross-module DB access)|Network boundaries|
|Data|One shared DB|One DB, **schema/ownership per module**|**DB per service**|
|Latency/calls|In-process|In-process|Network (latency, failures, serialization)|
|Transactions|Local ACID|Local ACID|Distributed (sagas, eventual consistency)|
|Team scaling|Merge conflicts, coupled releases|Good for small–mid orgs|Autonomous teams (Conway's Law)|
|Scaling|Scale everything together|Same|Scale hot services independently|
|Tech diversity|None|Limited|Polyglot possible|
|Ops complexity|Low|Low|**High** (service discovery, tracing, CI/CD per service, versioning, on-call)|
|Failure isolation|Poor|Poor|Good _if_ designed with resilience patterns|
|Debugging|Easy (single stack trace)|Easy|Needs distributed tracing|

**Answer:** Start with a **well-structured modular monolith**; extract services when there is a concrete pressure: independent scaling needs, different release cadence, team ownership boundaries, fault isolation, or a different tech stack requirement. Premature microservices create a **distributed monolith**: all the costs, none of the benefits (symptoms: services must be deployed together; shared DB; chatty synchronous call chains; lockstep releases).

**How to split:** by **business capability / bounded context** (DDD), not by technical layer; the **strangler fig** pattern to migrate incrementally (route traffic piece by piece through a facade/gateway); extract the most independent, highest-value, lowest-coupling module first; keep the data ownership clear (**the hardest part**).

**Microservices prerequisites:** CI/CD automation, containerization + orchestration, centralized logging/metrics/tracing, contract testing, API versioning, service ownership/on-call, resilience patterns.

```mermaid
flowchart TB
    subgraph MM["Modular Monolith (one deployable)"]
      direction LR
      OR["Orders module"] -->|"public interface only"| IN["Inventory module"]
      OR -->|"events (in-process bus)"| NT["Notifications module"]
      OR --- ODB[("orders schema")]
      IN --- IDB[("inventory schema")]
    end
```

Rules in a modular monolith: modules expose a small API (TypeScript `index.ts` barrel + lint rule `no-restricted-imports`/`dependency-cruiser`/Nx module boundaries), **no cross-module table joins/imports of internals**, communicate via interfaces or domain events → each module can later become a service with minimal change.

---

## 7.2 API Gateway, Load Balancing, Scaling, Service Discovery

### 🔥🏗️ Q2. What does an API Gateway do, and what is BFF?

**API Gateway** = single entry point for clients: **routing**, **authentication/JWT validation**, **rate limiting**, **TLS termination**, request/response transformation, **aggregation/composition**, caching, observability, canary routing, protocol translation (REST ↔ gRPC). Examples: Kong, NGINX, Envoy/Istio ingress, AWS API Gateway, Apigee, Traefik.

**Risks:** single point of failure (run multiple instances), bottleneck, becoming a "god" service containing business logic (keep it thin). **BFF (Backend-for-Frontend):** a dedicated gateway/service per client type (web, mobile, partner) that shapes data for that client, avoiding over/under-fetching. **GraphQL** gateways/federation are an alternative.

### 🔥🏗️ Q3. Load balancing

|Layer|Operates on|Capabilities|Examples|
|---|---|---|---|
|**L4 (transport)**|TCP/UDP|Fast, protocol-agnostic, no HTTP awareness|AWS NLB, HAProxy (tcp), IPVS|
|**L7 (application)**|HTTP|Path/host/header routing, TLS termination, cookies, retries, WAF|NGINX, Envoy, ALB, HAProxy (http)|

**Algorithms:** round-robin, **weighted** round-robin, **least connections**, **least response time**, **IP hash / consistent hashing** (affinity, cache locality), **power of two choices** (pick 2 random, choose the less loaded: excellent practical behavior), random. **Health checks:** active (probe `/readyz`) + passive (eject on errors); **connection draining** on deploy; **slow start** for new instances. **Sticky sessions:** needed for in-memory session/WebSocket polling fallback; harms balance and failover. Prefer stateless services + shared session store. **Global LB:** DNS (GeoDNS, latency-based), anycast, CDN. **DNS TTL** impacts failover speed.

### 🔥🏗️ Q4. Horizontal vs vertical scaling; database scaling

| |**Vertical (scale up)**|**Horizontal (scale out)**|
|---|---|---|
|How|Bigger machine|More machines|
|Pros|No code change, simple, strong consistency|Near-linear capacity, redundancy|
|Cons|Hardware ceiling, cost curve, single point of failure|Needs **stateless** design, LB, distributed data problems|

**Making an app horizontally scalable:** stateless processes (session/state in Redis/DB), externalize files (object storage), idempotent handlers, shared-nothing, config via env, health checks.

**Database scaling ladder (do in order):**

1. **Optimize** queries and indexes; fix N+1; add caching.
2. **Connection pooling** (PgBouncer).
3. **Vertical scale** the primary.
4. **Read replicas** for read-heavy loads (async → **replication lag**: read-your-writes issues).
5. **Partitioning** (single-node table partitioning by range/hash/list: pruning, easier retention).
6. **Sharding** (horizontal partitioning across nodes): choose a shard key (tenant/user ID), plan cross-shard queries, resharding, hot shards, no cross-shard transactions/joins. **Consistent hashing** minimizes data movement when adding nodes. Tools: Vitess (MySQL), Citus (PG), MongoDB native, Cassandra/Dynamo-style.
7. **CQRS / read models**, search engines, analytics store (OLAP) offloading.
8. **Archive/cold storage** old data.

**Replication types:** async (fast, may lose data on failover), sync (safe, slower), semi-sync; **single-leader** (simple), **multi-leader** (multi-region writes; conflict resolution needed), **leaderless** (Dynamo-style quorums).

### 🏗️ Q5. Service discovery

- **Client-side:** client queries a registry (Consul, Eureka, etcd) and load-balances itself. Needs a client library.
- **Server-side:** client calls a stable address (LB/proxy); infrastructure resolves instances (AWS ELB, **Kubernetes Service + kube-proxy/CoreDNS**).
- **Service mesh** (Istio/Linkerd): sidecar proxies handle discovery, mTLS, retries, circuit breaking, traffic shifting, telemetry, outside application code.
- In Kubernetes you mostly just use DNS names: `http://orders.default.svc.cluster.local`.

---

## 7.3 Inter-Service Communication and Event-Driven Architecture

### 🔥🏗️ Q6. Synchronous vs asynchronous communication

| |**Synchronous** (REST, gRPC, GraphQL)|**Asynchronous** (queues, events, streams)|
|---|---|---|
|Coupling|**Temporal coupling**: both must be up|Decoupled in time|
|Latency/UX|Immediate response|Eventual; need status/notification channel|
|Failure handling|Timeouts, retries, circuit breakers|Retries, DLQ, redelivery|
|Consistency|Easier to reason about|Eventual consistency|
|Debugging|Simple traces|Harder: need correlation IDs, event catalogs|
|Fit|Queries, user-facing request/response, need an immediate answer|Commands that can take time, fan-out, integration between bounded contexts, spikes absorption|

**Protocols:** REST/JSON (ubiquitous, cacheable), **gRPC** (HTTP/2, Protobuf: compact, typed, streaming, deadlines, great for internal services; harder from browsers), **GraphQL** (flexible client queries; N+1/complexity/caching concerns), **WebSockets/SSE** (push).

**Anti-pattern:** long synchronous chains `A → B → C → D` (latency adds, availability multiplies: 4 × 99.9% ≈ 99.6%). Break with async events, caching, data replication (local read models), or merging chatty services.

**Commands vs Events vs Queries:** _command_ = "do this" (one receiver, may be rejected), _event_ = "this happened" (past tense, facts, many consumers), _query_ = read.

### 🔥🏗️ Q7. Event-driven architecture: patterns and pitfalls

|Pattern|Notes|
|---|---|
|**Event notification**|Thin event (`OrderCreated {id}`); consumers call back for details (coupling back to the source)|
|**Event-carried state transfer**|Event includes needed data → consumers keep local copies, no callbacks; bigger payloads, eventual consistency|
|**Event sourcing**|Store state as an **append-only log of events**; current state = replay (+ snapshots). Full audit trail, temporal queries; complexity, schema evolution (upcasting), eventual read models|
|**CQRS**|Separate **write model** (commands) from **read models** (denormalized projections, per query need). Often with events feeding projections|
|**Choreography vs orchestration**|See sagas (6.5)|
|**Outbox/inbox**|Reliable publish/consume (6.5)|

**Pitfalls:** event schema evolution (versioning, backward-compatible additive changes, schema registry (Avro/Protobuf/JSON Schema)); **ordering** assumptions; duplicate delivery; "event spaghetti" (nobody knows the flow) → event catalog/AsyncAPI docs + tracing; eventual consistency leaking into UX; large "god events"; using events as a remote procedure call.

---

## 7.4 DDD, Clean Architecture, SOLID, Design Patterns, Dependency Injection

### 🔥🏗️ Q8. Domain-Driven Design essentials

|Concept|Meaning|
|---|---|
|**Ubiquitous language**|Same terms in code, docs and conversation with domain experts|
|**Bounded context**|A boundary within which a model/term has one meaning ("Customer" in Billing ≠ in Support). Maps naturally to modules/services|
|**Context map**|Relationships between contexts: partnership, customer/supplier, conformist, **anti-corruption layer (ACL)** (translate foreign model), shared kernel, open-host service|
|**Entity**|Identity-based object (`Order#42`)|
|**Value object**|Immutable, equality by value (`Money`, `Address`, `Email`)|
|**Aggregate**|Cluster of entities/VOs with a **root** that enforces invariants; **consistency boundary = one transaction**; reference other aggregates **by ID** only; keep aggregates small|
|**Domain event**|Something meaningful that happened (`OrderPaid`)|
|**Repository**|Collection-like abstraction for loading/saving aggregates|
|**Domain service / Application service**|Domain logic spanning aggregates / use-case orchestration|
|**Strategic vs tactical DDD**|Strategic = contexts & subdomains (core/supporting/generic); tactical = building blocks above|

```ts
// Aggregate root protecting an invariant; a value object for money
class Money {
  private constructor(readonly amount: bigint /* minor units */, readonly currency: string) {}
  static of(amount: bigint, currency: string) { if (amount < 0n) throw new Error('negative'); return new Money(amount, currency); }
  add(o: Money) { this.assertSame(o); return new Money(this.amount + o.amount, this.currency); }
  private assertSame(o: Money) { if (o.currency !== this.currency) throw new Error('currency mismatch'); }
}

class Order {                                      // aggregate root
  private items: { sku: string; qty: number; price: Money }[] = [];
  private status: 'draft' | 'placed' | 'paid' | 'cancelled' = 'draft';
  private events: DomainEvent[] = [];
  addItem(sku: string, qty: number, price: Money) {
    if (this.status !== 'draft') throw new DomainError('Cannot modify a placed order');   // invariant
    if (qty <= 0) throw new DomainError('qty must be positive');
    this.items.push({ sku, qty, price });
  }
  place() {
    if (this.items.length === 0) throw new DomainError('Empty order');
    this.status = 'placed';
    this.events.push({ type: 'OrderPlaced', orderId: this.id });
  }
  pullEvents() { const e = this.events; this.events = []; return e; }
  constructor(readonly id: string) {}
}
```

### 🔥🏗️ Q9. Clean / Hexagonal architecture

**Dependency Rule:** source-code dependencies point **inward** toward the domain. The domain knows nothing about HTTP, DB, frameworks.

```mermaid
flowchart LR
    subgraph Outer["Frameworks & Drivers"]
      HTTP[Express/Fastify controllers]
      DB[Postgres/Mongo adapters]
      MQ[Kafka/BullMQ adapters]
    end
    subgraph App["Application layer (use cases)"]
      UC[PlaceOrderUseCase]
    end
    subgraph Domain["Domain"]
      ENT[Entities / Aggregates / Value Objects]
    end
    HTTP --> UC
    UC --> ENT
    UC -- "depends on interfaces (ports)" --> PORT[(OrderRepository, PaymentGateway, Clock)]
    DB -. implements .-> PORT
    MQ -. implements .-> PORT
```

**Benefits:** testability (swap adapters with fakes), framework/DB independence, clearer boundaries. **Costs:** more files/indirection; over-engineering for simple CRUD (don't use full clean architecture for a 5-endpoint CRUD API).

**Folder sketch:**

```
src/
  modules/orders/
    domain/        (Order.ts, Money.ts, events.ts)
    application/   (PlaceOrder.ts, ports.ts)
    infrastructure/(PgOrderRepository.ts, StripePaymentGateway.ts)
    api/           (orders.controller.ts, orders.schemas.ts)
```

### 🔥 Q10. SOLID with backend examples

|Principle|Meaning|Example / smell|
|---|---|---|
|**S**ingle Responsibility|One reason to change|`UserService` that validates, hashes, saves, sends email and logs → split (`UserRegistration` use case orchestrates `PasswordHasher`, `UserRepository`, `Mailer`)|
|**O**pen/Closed|Open to extension, closed to modification|Add a new payment method by adding a `PaymentStrategy` class instead of editing a giant `switch`|
|**L**iskov Substitution|Subtypes must be usable wherever base type is expected without surprises|`ReadOnlyRepository extends Repository` throwing on `save()` violates LSP|
|**I**nterface Segregation|Small, focused interfaces|Don't force every repo to implement `bulkImport`, `export`; split `Reader`/`Writer`|
|**D**ependency Inversion|Depend on abstractions; high-level policy doesn't import low-level details|`OrderService` depends on `PaymentGateway` interface, not the Stripe SDK|

```ts
// OCP + DIP via Strategy
interface PaymentProvider { charge(amount: Money, token: string): Promise<ChargeResult>; }
class StripeProvider implements PaymentProvider { /* ... */ }
class RazorpayProvider implements PaymentProvider { /* ... */ }

class CheckoutService {
  constructor(private readonly providers: Record<string, PaymentProvider>, private readonly orders: OrderRepository) {}
  async pay(orderId: string, method: string, token: string) {
    const provider = this.providers[method] ?? (() => { throw new ValidationError('Unsupported method'); })();
    // ...
  }
}
```

### 🔥 Q11. Design patterns commonly used in backend systems

|Pattern|Where you see it|
|---|---|
|**Repository**|Abstract persistence for aggregates|
|**Unit of Work**|Group changes into one transaction (TypeORM/MikroORM/Prisma `$transaction`)|
|**Factory / Builder**|Creating complex objects, query builders, test data builders|
|**Strategy**|Payment/shipping/pricing rules, auth strategies (Passport), retry/backoff policies|
|**Observer / Pub-Sub**|EventEmitter, domain events|
|**Decorator**|Wrapping handlers for caching/logging/metrics/retry; NestJS decorators/interceptors|
|**Adapter / Facade**|Wrap third-party SDKs; ACL|
|**Proxy**|Lazy loading, caching proxy, circuit-breaker wrapper|
|**Chain of Responsibility**|**Middleware** pipelines|
|**Singleton**|DB pool, config, logger: in Node, a **module-level instance** (module cache) is the idiom; beware hidden global state in tests|
|**Template Method**|Base job/handler with hooks|
|**State**|Order/payment lifecycle state machines (XState)|
|**Command**|Job queue payloads, CQRS commands, undo|
|**CQRS, Saga, Outbox, Circuit Breaker, Bulkhead**|Architectural patterns (see earlier chapters)|

### 🔥 Q12. Dependency Injection in Node/TS: what and why?

**Answer** DI = a component **receives** its dependencies instead of creating them. Benefits: loose coupling, testability (inject fakes), explicit dependency graph, configurable lifetimes (singleton/request-scoped/transient). A **composition root** wires everything in one place at startup.

```ts
// 1) Plain constructor injection + manual composition root (often enough!)
class OrderService {
  constructor(
    private readonly repo: OrderRepository,
    private readonly payments: PaymentGateway,
    private readonly clock: () => Date = () => new Date(),
    private readonly logger: Logger,
  ) {}
}
// composition root
const pool = new Pool(env.DB);
const orderService = new OrderService(new PgOrderRepository(pool), new StripeGateway(env.STRIPE_KEY), undefined, logger);

// 2) Container-based (NestJS / tsyringe / InversifyJS / awilix)
@Injectable()
export class OrdersController {
  constructor(private readonly orders: OrderService) {}     // resolved by Nest's IoC container via metadata
}

// Test: inject fakes, no module mocking required
const svc = new OrderService(new InMemoryOrderRepository(), new FakePaymentGateway(), () => new Date('2025-01-01'), silentLogger);
```

**Interfaces vanish at runtime in TS**, so containers use **tokens** (classes, strings, symbols) for abstractions. **Scopes:** singleton (pools, clients), request-scoped (per-request context; costs performance in Nest), transient. **Pitfalls:** service locator anti-pattern (pulling from the container everywhere), circular dependencies, over-abstraction (interfaces with one implementation "just in case").

### 🏗️ Q13. High availability and fault tolerance

- **Eliminate SPOFs** at every tier: ≥2 instances across **availability zones**, replicated DB with automated failover, redundant LB, multi-AZ cache/queue clusters.
- **Availability math:** serial dependencies multiply (0.999 × 0.999 = 0.998); redundancy in parallel: 1 − (1−a)ⁿ. Targets: 99.9% ≈ 8.8 h downtime/year; 99.99% ≈ 52 min.
- **RTO/RPO:** recovery time and data loss objectives drive backup/replication design (sync vs async, PITR, cross-region replicas). **Test restores.**
- **Deployment safety:** rolling/blue-green/canary, feature flags, automatic rollback on SLO burn, backward-compatible DB migrations (expand → migrate → contract).
- **Multi-region:** active-passive (simpler, failover), active-active (needs conflict resolution/global data strategy; data residency).
- **Graceful degradation**, bulkheads, load shedding, chaos testing, runbooks, on-call, post-mortems (blameless).

---

## 7.5 A Framework for System Design Interviews

### 🏗️ Q14. How do you structure a system design answer? (use this every time)

1. **Clarify requirements (3–5 min).** Functional ("what must it do?"), **non-functional** (latency, availability, consistency, durability, scale, security, compliance), explicit **out-of-scope**. Ask: users? read:write ratio? peak vs average? data size/retention? global or single region?
2. **Estimate scale (back-of-envelope).** QPS, storage, bandwidth, memory for cache. State assumptions.
3. **API design.** Key endpoints, request/response, idempotency, pagination, auth.
4. **Data model & storage choice.** Entities, access patterns → SQL/NoSQL/cache/blob/search; indexes; partition key.
5. **High-level architecture.** Draw boxes: clients → CDN/LB/gateway → services → cache/DB/queue/workers.
6. **Deep dives** on the 2–3 hardest parts (the interviewer will steer).
7. **Bottlenecks, failure modes, trade-offs:** SPOFs, hot keys, retries/duplicates, consistency, backpressure, security, observability, cost.
8. **Evolution:** what changes at 10× scale? what would you build first (MVP)?

**Handy numbers:** 1 day ≈ 86,400 s ≈ 10⁵ s. 1M requests/day ≈ 12 QPS. 100M/day ≈ 1,200 QPS. Peak ≈ 2–10× average. Single Redis ≈ 50–100k+ ops/s. A single well-tuned PG node handles low thousands to tens of thousands simple QPS. SSD random read ~0.1 ms; network round trip same DC ~0.5 ms; cross-region ~50–150 ms. 1 char = 1 byte (ASCII), UUID = 16 B binary.

---

## 7.6 Design: Scalable Notification System

### 🏗️ Q15. Design a notification system (email, SMS, push, in-app) for millions of users

**Requirements:** multi-channel; templated; user preferences/opt-outs/quiet hours; triggered (transactional: OTP, receipts) and bulk (marketing); near-real-time for transactional; **no duplicates**; retries; delivery tracking; rate limits per provider/user; high availability. Assume 50M users, 10M notifications/day average (≈115/s) with 10× bursts for campaigns.

```mermaid
flowchart LR
    SRC["Producers: services / events / scheduler"] --> API["Notification API (validate, authZ, idempotency-key)"]
    API --> PREF["Preference + template service"]
    PREF --> ROUTE["Router / Orchestrator"]
    ROUTE --> QP[["Priority queues: transactional (high) / bulk (low)"]]
    QP --> WE["Email workers"]
    QP --> WS["SMS workers"]
    QP --> WP["Push workers"]
    QP --> WI["In-app (WebSocket/SSE + inbox DB)"]
    WE --> PE["Email provider (SES/SendGrid) + fallback provider"]
    WS --> PS["SMS provider (Twilio) + fallback"]
    WP --> PP["APNs / FCM"]
    PE & PS & PP --> CB["Provider callbacks / webhooks (delivered, bounced, complaint)"]
    CB --> TRK[("Delivery log / status store")]
    ROUTE --> DLQ[["DLQ"]]
```

**Key design decisions**

- **Decouple with queues** per channel; **separate priority lanes** (OTP must not wait behind a 5M-user campaign).
- **Idempotency:** `notificationId` / `(userId, templateId, businessKey)` unique constraint → duplicate trigger events don't send twice; workers use an **inbox/dedupe table or Redis `SET NX`** before calling provider; pass provider idempotency keys if supported.
- **Preference & compliance:** check opt-in/out, channel preference, quiet hours/timezone, frequency capping (Redis counters), unsubscribe link handling, regional rules (GDPR/CAN-SPAM/TCPA).
- **Templating:** versioned templates with variables + i18n; render in worker; validate variables.
- **Fan-out for campaigns:** campaign service reads the audience in **chunks** (cursor over segment), enqueues batches; workers throttle to provider limits (token bucket per provider/account); stagger sending to protect sender reputation.
- **Retries:** exponential backoff + jitter; classify errors (invalid token/number = permanent; 5xx/429 = transient); **provider failover** (circuit breaker → secondary provider). Remove invalid push tokens on `Unregistered` responses.
- **Delivery tracking:** state machine `queued → sent → delivered | failed | bounced | opened`; webhooks from providers update state; store in a write-optimized store (Cassandra/DynamoDB/PG partitioned by time) with TTL/retention.
- **Scheduling:** delayed jobs (BullMQ delayed / SQS delay / Kafka + scheduler service / DB `send_at` index polled with `SKIP LOCKED`).
- **Observability:** per-channel/provider success rate, queue depth/age (SLO: OTP delivered < 10 s p99), bounce/complaint rates, provider latency.
- **Security:** don't log PII/OTP; encrypt tokens/phone numbers at rest; signed webhooks; rate limit the notification API to avoid being used as a spam relay.

**Trade-offs/discussion:** delivery semantics: for OTP/transactional messages a lost message breaks the user flow while a duplicate merely annoys, so choose **at-least-once with a dedupe window**; for low-value marketing sends at-most-once is acceptable; push vs pull for in-app; per-user ordering rarely needed; build vs buy (SES/SendGrid/Twilio/OneSignal/Knock).

---

## 7.7 Design: Authentication System

### 🏗️ Q16. Design an authentication and authorization system

**Requirements:** signup/login (password + social/SSO + MFA), sessions/tokens, password reset, device management, RBAC/permissions, service-to-service auth, audit log, 10M users, login spikes, security first.

```mermaid
flowchart TB
    C[Client apps: web / mobile / partners] --> GW[API Gateway]
    GW -->|"validate JWT via JWKS (local, no network)"| SVC[Microservices]
    C -->|"login / refresh / SSO"| AUTH["Auth Service (IdP or Keycloak/Auth0/Cognito)"]
    AUTH --> UDB[("Users DB: PG; password hashes (argon2id), MFA secrets (encrypted)")]
    AUTH --> RS[("Redis: rate limits, refresh/session store, denylist, OTP/reset tokens")]
    AUTH --> KMS[["KMS/HSM: signing keys (rotated), field encryption"]]
    AUTH --> AUD[["Audit/Event stream (Kafka)"]]
    AUTH --> MAIL["Notification service (reset, MFA codes, alerts)"]
    SVC --> PDP["Authorization: policy engine / permission service (OPA, OpenFGA)"]
```

**Components & decisions**

- **Tokens:** short-lived **access JWT** (5–15 min, asymmetric signature `ES256/RS256`, `kid`, JWKS endpoint with key rotation, claims: `sub`, `aud`, `scope`, `tenant`), **opaque rotating refresh tokens** stored hashed with family/reuse detection (see 4.3). Web: refresh in HttpOnly SameSite cookie; mobile: secure keystore.
- **Passwords:** argon2id/bcrypt, breach-password check (k-anonymity HIBP API), password policy (length over complexity), rate limiting + progressive delays + lockout per account & IP (careful: lockout enables DoS → use CAPTCHA/step-up), **constant-time** comparison, **uniform responses** to prevent user enumeration ("if the email exists, we sent a link").
- **MFA:** TOTP, WebAuthn/passkeys (phishing-resistant), SMS as last resort (SIM swap), recovery codes, step-up auth for sensitive actions.
- **Password reset:** high-entropy single-use token (≥128-bit), **stored hashed**, short TTL (15–60 min), invalidates sessions on use.
- **Social/SSO:** OIDC/SAML; account linking rules (verify email ownership to avoid account takeover).
- **Authorization:** RBAC for coarse roles; ABAC/ReBAC for fine-grained (OpenFGA/Zanzibar-style), decisions **centralized as policy but enforced at each service**; object-level checks; multi-tenancy `tenantId` in every query/claim.
- **Service-to-service:** mTLS (mesh) and/or client-credentials OAuth with scoped tokens, workload identity (SPIFFE).
- **Revocation:** refresh-token revocation (immediate), access-token denylist by `jti` only for high-risk cases, **token versioning** (`tokenVersion` in user record compared at gateway cache), short TTL as the main control.
- **Scalability:** JWT validation is stateless (gateways verify locally); the auth service scales horizontally; hashing is CPU-heavy → separate worker pool/autoscaling and strict rate limiting; cache JWKS; session store in Redis cluster.
- **Observability & security ops:** audit log (login success/fail, MFA changes, token reuse), anomaly detection (impossible travel), alerts, secrets management, key rotation runbooks, GDPR deletion/export.
- **Build vs buy:** use an IdP (Auth0/Cognito/Keycloak/Okta) unless unique requirements; building auth is a liability. Keep a thin **user profile** service separate from **credentials**.

**Likely follow-ups:** logout across devices? revoke all families + gateway cache bust. Token theft? short TTL + rotation + binding (DPoP/mTLS) + device checks. Multi-region? replicate users DB, regional refresh stores, key distribution.

---

## 7.8 Design: URL Shortener

### 🏗️ Q17. Design a URL shortener (like bit.ly)

**Requirements:** create short URL (optional custom alias, expiry), redirect with very low latency, analytics (clicks), high availability. **Scale assumptions:** 100M new URLs/month (≈40 writes/s), read:write = 100:1 → ≈4,000 redirects/s average, peaks 10×. Storage: 100M × 12 months × 5 years = 6B URLs × ~500 B ≈ **3 TB**.

**API**

```
POST /api/v1/urls   { longUrl, customAlias?, expiresAt? }  → 201 { shortUrl }
GET  /{code}        → 301/302 Location: longUrl
```

`301` (permanent, browser caches → fewer hits, loses analytics) vs `302`/`307` (every click hits you → analytics accurate). Choose **302** if you need analytics.

**Generating the short code (the core question)**

|Approach|How|Pros|Cons|
|---|---|---|---|
|**Hash** (MD5/SHA-256 of URL → first 7 Base62 chars)|Deterministic|Same URL ↔ same code (dedupe)|**Collisions** → check-and-retry; predictable; same URL for different users conflicts|
|**Random** Base62, 7 chars (62⁷ ≈ 3.5 trillion)|Random + unique constraint|Unpredictable|Collision retry (rare at moderate fill)|
|**Counter/ID → Base62** (Snowflake / DB sequence / range allocation)|Monotonic ID encoded in Base62|No collisions, short|Predictable/enumerable (add shuffling/obfuscation, e.g. Feistel/Hashids); central counter = bottleneck → **pre-allocate ID ranges per app instance** (ZooKeeper/etcd/DB range allocator)|
|**Key Generation Service (KGS)**|Pre-generate unique keys into a table; instances fetch batches|Fast, no collisions at request time|Extra component; handle key leakage on crash (acceptable)|

```ts
const ALPHABET = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
function toBase62(n: bigint): string {
  if (n === 0n) return '0';
  let s = '';
  while (n > 0n) { s = ALPHABET[Number(n % 62n)] + s; n /= 62n; }
  return s;
}
// 7 chars of Base62 ≈ 3.5e12 unique codes
```

```mermaid
flowchart LR
    U[Client] --> CDN["CDN / Edge (cache hot redirects)"]
    CDN --> LB[Load balancer]
    LB --> RS["Redirect service (stateless)"]
    RS --> C[("Redis: code → longUrl (TTL, LRU)")]
    C -. miss .-> DB[("Primary store: DynamoDB/Cassandra/PG, key = code")]
    RS --> K[["Kafka: click events"]]
    K --> AN["Analytics consumers → ClickHouse/BigQuery"]
    LB --> WS["Write service → KGS / ID allocator"]
    WS --> DB
```

**Data model:** `urls(code PK, long_url, user_id, created_at, expires_at)`. Access pattern is **pure key-value lookup** → DynamoDB/Cassandra/Redis-backed or sharded SQL (shard by `code` hash). Unique index on `code`; optional secondary index on `user_id` for "my links".

**Scaling reads:** read-heavy, extremely cacheable → **Redis** (Pareto: 20% of URLs = 80% of traffic, ~20% memory for hot set), CDN caching of redirects, local in-process cache; replicas. **Analytics asynchronously** via event stream, never in the redirect critical path.

**Deep-dive topics:** custom alias uniqueness (conditional write); expiry/cleanup (TTL index/lazy delete + background sweeper); abuse (malware/phishing URL checks (Safe Browsing), rate limiting per user/IP, CAPTCHA); **enumeration** protection; multi-region (replicate read store, region-local caches); idempotent create for same user+URL; **hot key** (viral link) → CDN/local cache; blocklists; privacy.

---

## 7.9 Design: Chat Application

### 🏗️ Q18. Design a chat application (1:1 and group, WhatsApp/Slack-like)

**Requirements:** real-time 1:1 and group messaging, delivery/read receipts, online presence, message history/sync across devices, media sharing, push when offline, **message ordering per conversation**, durable (no loss). **Scale:** 50M DAU, 40 messages/user/day = 2B msgs/day ≈ 23k msgs/s avg (peak 100k/s). Connections: say 10M concurrent WebSockets → at ~50–100k connections per node ⇒ 100–200 gateway nodes.

```mermaid
flowchart TB
    subgraph Edge
      LB[L4/L7 LB with WS support]
    end
    C1[Client A] <-->|WebSocket| G1["Chat Gateway node 1"]
    C2[Client B] <-->|WebSocket| G2["Chat Gateway node 2"]
    LB --- G1
    LB --- G2
    G1 --> MS["Message Service (validate, authZ, assign seq/ID)"]
    MS --> DB[("Message store: Cassandra/Scylla/DynamoDB partitioned by conversation_id, clustered by message_id")]
    MS --> BUS[["Kafka / Redis Streams: message events"]]
    BUS --> FAN["Fan-out service: find recipients' gateway nodes"]
    FAN --> SESS[("Session/Presence registry (Redis): userId → gatewayNodeId")]
    FAN -->|"route to node"| G2
    FAN -->|"offline"| PUSH["Push Notification Service (APNs/FCM)"]
    MS --> OBJ[("Object storage (media) + CDN; messages store only URLs/thumbnail refs")]
```

**Flow:** A sends over WS → gateway authenticates (handshake token) → Message Service **assigns a monotonic per-conversation sequence number/ID (e.g. Snowflake/ULID or per-conversation counter)**, persists, publishes → fan-out looks up each recipient's gateway node in the **session registry**, forwards to that node (via pub/sub topic per node or direct RPC), which pushes down the socket; **offline** recipients get a push notification, and on reconnect pull `GET /messages?conversation=…&afterSeq=…` (sync). Client **acks** → server updates `delivered`/`read` state (receipts).

**Key decisions & discussion**

- **WebSocket gateways are stateful, but everything else is stateless**; session registry in Redis (`userId → node`, TTL refreshed by heartbeats).
- **Ordering:** per-conversation order via a single sequencer (partition by `conversation_id` in Kafka ensures ordered processing; sequence numbers let clients detect gaps and reorder). Global ordering is unnecessary.
- **Reliability:** client-generated **`clientMsgId`** for idempotent send + retry; server ack after durable write; client resends unacked messages on reconnect → at-least-once + dedupe by `clientMsgId`.
- **Group chat fan-out:** small groups → fan-out on write to each member's inbox; huge channels (10k+) → fan-out on read / pub-sub on channel topic; hybrid. **Per-user inbox** vs **per-conversation log** trade-off.
- **Storage:** write-heavy, time-ordered by conversation → wide-column (Cassandra: partition key `conversation_id` + bucket by time to cap partition size, clustering `message_id DESC`), hot-warm-cold tiers. Search via Elasticsearch (async index).
- **Presence:** heartbeat to Redis with TTL; publish presence changes only to interested friends (avoid broadcast storms; coarse-grained "last seen").
- **Typing indicators:** ephemeral, no persistence, best-effort.
- **E2E encryption:** (Signal protocol) server stores ciphertext only → no server-side search/spam scan; mention key distribution, multi-device.
- **Media:** upload to object storage via presigned URLs, thumbnails by workers, send URL in message.
- **Scale/ops:** graceful WS draining + reconnect jitter on deploy; per-connection rate limits; backpressure (`bufferedAmount`); multi-region with home-region routing; abuse/spam controls; monitoring of connection count, send latency p99, queue lag.

---

## 7.10 Design: File Upload and Processing System

### 🏗️ Q19. Design a system to upload and process files (images/videos/documents, up to several GB)

**Requirements:** resumable large uploads, virus scan, validation, thumbnails/transcoding/OCR, status tracking, secure access, cost-efficient storage, scale to thousands of uploads/min.

```mermaid
flowchart LR
    C[Client] -->|"1. POST /uploads (metadata)"| API[Upload API]
    API -->|"2. presigned multipart URLs"| C
    C -->|"3. PUT parts directly"| S3[("Object storage: raw bucket")]
    S3 -->|"4. ObjectCreated event"| Q[["Queue (SQS/Kafka)"]]
    Q --> SCAN["Scanner workers (ClamAV, content-type sniff)"]
    SCAN -->|clean| PQ[["Processing queue (per type)"]]
    SCAN -->|infected| QUAR[("Quarantine + alert")]
    PQ --> W["Workers: thumbnails (sharp), transcode (ffmpeg), OCR, extract text"]
    W --> OUT[("Processed bucket + CDN")]
    W --> META[("Metadata DB: status, variants, checksums")]
    META --> N["Notify: webhook / WS / SSE / email"]
    Q -. failures .-> DLQ[["DLQ + retry"]]
```

**Design points**

- **Direct-to-storage uploads** with presigned/multipart URLs: your API never proxies GBs. Server validates `size`, `contentType` (and enforces via signed policy conditions), user quotas, and creates an `uploads` row (`pending → uploaded → scanning → processing → ready | failed`).
- **Resumability:** S3 multipart (parts retried independently, `ListParts` to resume) or **tus** protocol; complete upload call with part ETags; lifecycle rule to abort incomplete uploads after N days.
- **Integrity:** client sends SHA-256 / `Content-MD5`; server verifies after upload; content-addressed storage allows **dedupe**.
- **Processing pipeline:** event-driven (S3 event → queue → autoscaled workers); **idempotent** steps keyed by `uploadId + step`; each step writes output to deterministic keys (safe to retry); **bounded concurrency** per worker; heavy work (ffmpeg) in **separate containers** (`spawn`, resource limits, timeouts) or managed services (MediaConvert, Lambda); CPU work in Node → child processes/worker threads or offload.
- **Large file processing in Node:** **streams end-to-end** (S3 `GetObject` stream → transform → `Upload`), never buffer entire files; `highWaterMark` tuning; backpressure.
- **Status/notification:** `GET /uploads/{id}` polling + SSE/WebSocket/webhook completion events. Return `202 Accepted` semantics.
- **Security:** private buckets; **short-lived signed download URLs** or CDN signed cookies; scan before exposing; randomized keys; strip EXIF/metadata; content-type allow-list; sandbox processors (zip bombs, decompression limits, image bombs, SVG scripts); least-privilege IAM; encryption at rest (SSE-KMS) & in transit.
- **Cost:** storage tiering (lifecycle to infrequent access/Glacier), delete temp artifacts, CDN caching, right-size workers, spot instances for transcoding.
- **Failure handling:** retries with backoff, DLQ, poison-file detection (fails N times → mark `failed` with reason), reconciliation job for stuck states (`processing` > X minutes).

---

## 7.11 Design: Job Processing System

### 🏗️ Q20. Design a reliable distributed job processing system (like Sidekiq/BullMQ/Celery/Temporal)

**Requirements:** enqueue jobs from services; delayed + recurring jobs; priorities; retries with backoff; **at-least-once** execution; concurrency control & rate limiting; visibility (status, logs); scale workers horizontally; no lost jobs; graceful shutdown; multi-tenant fairness.

```mermaid
flowchart LR
    P[Producers / API] --> E["Enqueue API (validate, idempotency key, outbox)"]
    E --> BR[("Durable broker: Redis (AOF) / SQS / RabbitMQ / Kafka / Postgres SKIP LOCKED")]
    SCH["Scheduler (delayed + cron; leader-elected)"] --> BR
    BR --> W1["Worker pool A (priority queues, concurrency N)"]
    BR --> W2["Worker pool B"]
    W1 --> EXT[External services / DB]
    W1 -->|"success: ack"| BR
    W1 -->|"failure: retry w/ backoff"| BR
    W1 -->|"max attempts"| DLQ[["Dead-letter queue"]]
    W1 --> ST[("Job state store + metrics")]
    ST --> UI["Dashboard / alerts / replay tools"]
```

**Core mechanics**

- **Reliability:** a worker **claims** a job with a **lease/visibility timeout**; it must **ack** on success. If the worker dies, the lease expires and the job becomes visible again (hence **at-least-once**). Long jobs **heartbeat/renew** the lease. Handlers must be **idempotent** (dedupe key, natural idempotency, inbox table).
- **Enqueue atomicity:** use the **transactional outbox** when the job must be created atomically with a DB write.
- **Retries:** `attempts`, exponential backoff with jitter, error classification (retryable vs fatal → DLQ), per-job-type policies; **dead-letter queue** with replay tooling and alerts.
- **Scheduling:** delayed jobs (sorted set by `runAt` in Redis; DB index on `run_at`; SQS delay up to 15 min), cron (single leader or repeatable-jobs table with unique `(name, scheduledFor)` to avoid double-fire), **timezone/DST** handling, missed-run policy.
- **Priorities & fairness:** separate queues per priority + weighted polling; **per-tenant queues/rate limits** to prevent a noisy tenant starving others (round-robin across tenants / token bucket per tenant).
- **Concurrency/rate limiting:** per-worker concurrency, global rate limits (token bucket in Redis) for external API quotas, `max in-flight` per resource key (serialize jobs for the same entity: group keys).
- **Backpressure & autoscaling:** scale workers on **queue depth and oldest-job age** (KEDA); bound queue size; reject/slow producers if needed.
- **Workflows:** multi-step jobs with dependencies (flows/DAGs), saga/compensation; for long-running, durable workflows use **Temporal**/Step Functions (state persisted, replays deterministic code).
- **Observability:** metrics (enqueued/started/succeeded/failed, duration, queue latency = start − enqueue, DLQ depth), structured logs with `jobId`/`traceId`, tracing across enqueue → run.
- **Graceful shutdown:** stop fetching, finish current jobs within the grace period, otherwise release leases for redelivery.
- **Choice of broker:** Redis/BullMQ (simple, fast; durability depends on persistence config & failover semantics), **Postgres** (`SKIP LOCKED`: transactional with business data, great up to thousands/s; e.g. `pg-boss`, Graphile Worker), SQS (managed, visibility timeout, DLQ built-in), RabbitMQ (routing/ack), Kafka (stream processing, replay, but no per-message retry/delay primitives natively).

```ts
// Minimal lease-based worker loop on Postgres (concept)
async function workLoop(signal: AbortSignal) {
  while (!signal.aborted) {
    const job = await claimNextJob();                       // UPDATE ... SET locked_until = now()+30s ... WHERE ... FOR UPDATE SKIP LOCKED
    if (!job) { await sleep(500, { signal }).catch(() => {}); continue; }
    const hb = setInterval(() => extendLease(job.id), 10_000);
    try { await handlers[job.type](job.payload); await markDone(job.id); }
    catch (e) { await scheduleRetryOrDLQ(job, e); }
    finally { clearInterval(hb); }
  }
}
```

---
