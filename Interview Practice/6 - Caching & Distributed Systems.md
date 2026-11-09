# Chapter 6 — Caching, Messaging and Distributed Systems

## 6.1 Redis Architecture and Data Structures

### 🔥 Q1. Why is Redis fast, and what is its architecture?

**Answer** Redis is an **in-memory data structure server**. It is fast because: data lives in RAM; it uses efficient purpose-built data structures; it executes commands on a **single main thread** (no locks, so each command is atomic) using **I/O multiplexing** (epoll); and the protocol (RESP) is simple. Redis 6+ can use **I/O threads** for socket reads/writes but still executes commands serially.

Consequences: **every command is atomic**; but **one slow command blocks everyone** (`KEYS *`, `SMEMBERS` on a huge set, `LRANGE 0 -1`, big `DEL`, `FLUSHALL`, long Lua scripts). Use `SCAN`, `UNLINK` (async delete), pipelining, and small values.

|Data structure|Commands|Real-world use|
|---|---|---|
|**String** (also numbers, bytes up to 512 MB)|`GET/SET/INCR/SETEX/SET NX PX`|Cache values, counters, rate limits, locks, feature flags|
|**Hash**|`HSET/HGET/HINCRBY`|Objects (user profile fields), per-field updates without rewriting the blob|
|**List**|`LPUSH/RPOP/BRPOP/LTRIM`|Simple queues, recent-activity feeds (capped lists)|
|**Set**|`SADD/SISMEMBER/SINTER`|Unique visitors, tags, "has user seen X", friend intersections|
|**Sorted Set (ZSET)**|`ZADD/ZRANGE/ZRANK/ZREMRANGEBYSCORE`|**Leaderboards**, priority queues, delayed jobs (score = timestamp), **sliding-window rate limiter**|
|**Bitmap / Bitfield**|`SETBIT/BITCOUNT`|Daily active users (1 bit per user)|
|**HyperLogLog**|`PFADD/PFCOUNT`|Approximate unique counts (~12 KB, 0.81% error)|
|**Geo**|`GEOADD/GEOSEARCH`|Nearby drivers/stores|
|**Stream**|`XADD/XREADGROUP/XACK`|Durable log with **consumer groups** (lightweight Kafka-like), event sourcing, job queues|
|**Pub/Sub**|`PUBLISH/SUBSCRIBE`|Fire-and-forget fan-out, **no persistence** (messages lost if no subscriber)|
|**JSON / Search / TimeSeries / Bloom** (modules, Redis Stack/8+)||Documents, secondary indexes, filters|

### 🔥 Q2. Redis persistence, replication, HA and clustering

|Topic|Details|
|---|---|
|**RDB snapshots**|Point-in-time dump (fork + copy-on-write). Compact, fast restart; can lose minutes of data|
|**AOF (append-only file)**|Logs every write; `appendfsync always/everysec/no` (everysec = lose ≤1 s). Rewritten periodically|
|RDB + AOF|Common for durability; **but Redis is not a primary system of record by default**; it's a cache/ephemeral store unless you design for durability|
|**Replication**|Async primary → replicas. Reads from replicas can be stale; writes can be lost on failover|
|**Sentinel**|Monitoring + automatic failover for a single primary (no sharding)|
|**Redis Cluster**|Sharding: **16384 hash slots** (`CRC16(key) mod 16384`); multi-key ops require keys in the same slot → **hash tags** `{user:42}:cart`. Cross-slot transactions/Lua are limited|
|**Eviction (`maxmemory-policy`)**|`noeviction`, `allkeys-lru`, `allkeys-lfu`, `volatile-lru/lfu/ttl/random`, `allkeys-random`. Cache → `allkeys-lru`/`lfu`; queues/locks/session store → `noeviction` or separate instances|
|**Expiration**|Passive (on access) + active sampling; set **TTL with jitter**|
|**Transactions**|`MULTI/EXEC` (queued, atomic, **no rollback**), `WATCH` (optimistic locking), **Lua scripts/Functions** (atomic multi-step logic)|
|**Pipelining**|Send many commands without waiting for each reply: cuts round trips (not atomic)|

```ts
// ioredis examples
await redis.set(`session:${id}`, JSON.stringify(sess), 'EX', 3600);
await redis.hincrby(`stats:${day}`, 'requests', 1);
await redis.zadd('leaderboard', score, userId);
const top = await redis.zrevrange('leaderboard', 0, 9, 'WITHSCORES');
const pipeline = redis.pipeline();
ids.forEach(id => pipeline.get(`user:${id}`));
const results = await pipeline.exec();                  // [[err, value], ...]

// Delayed job queue with ZSET: score = run-at timestamp
await redis.zadd('delayed', Date.now() + 60_000, jobId);
const due = await redis.zrangebyscore('delayed', 0, Date.now(), 'LIMIT', 0, 100);
```

---

## 6.2 Caching Patterns, Invalidation, Stampede, Penetration

### 🔥 Q3. Cache-aside, read-through, write-through, write-behind, refresh-ahead

|Pattern|Flow|Pros|Cons|
|---|---|---|---|
|**Cache-aside (lazy loading)**|App: read cache → on miss read DB → populate cache. Writes go to DB, then **invalidate** (delete) cache|Simple; cache only has requested data; resilient to cache failure|Stale-window; first request slow; app owns the logic|
|**Read-through**|Cache layer itself loads from DB on miss|Cleaner app code|Needs cache provider support|
|**Write-through**|Write to cache **and** DB synchronously (via cache layer)|Cache always fresh|Write latency; caches never-read data|
|**Write-behind (write-back)**|Write to cache; asynchronously flush to DB (batched)|Very fast writes, batching|**Data-loss risk** if cache dies before flush; complexity; ordering|
|**Refresh-ahead**|Proactively refresh hot keys before TTL expiry|No miss latency spikes|Wasted refresh for cold keys|

```mermaid
sequenceDiagram
    participant App
    participant Cache as Redis
    participant DB
    App->>Cache: GET user:42
    alt hit
        Cache-->>App: value
    else miss
        Cache-->>App: nil
        App->>DB: SELECT ...
        DB-->>App: row
        App->>Cache: SET user:42 (TTL + jitter)
    end
    Note over App,DB: On update: write DB, then DEL user:42
```

```ts
async function getUser(id: string): Promise<User | null> {
  const key = `user:v1:${id}`;                              // version in the key → easy bulk invalidation on schema change
  const cached = await redis.get(key);
  if (cached) return cached === 'null' ? null : JSON.parse(cached);

  const user = await db.users.findById(id);
  const ttl = 300 + Math.floor(Math.random() * 60);          // TTL jitter avoids synchronized expiry
  await redis.set(key, user ? JSON.stringify(user) : 'null', 'EX', user ? ttl : 30);   // negative caching with short TTL
  return user;
}
async function updateUser(id: string, patch: Partial<User>) {
  await db.users.update(id, patch);
  await redis.del(`user:v1:${id}`);                         // invalidate AFTER the DB commit
}
```

### 🔥 Q4. Cache invalidation: strategies and the consistency problem

> "There are only two hard things in Computer Science: cache invalidation and naming things."

|Strategy|Notes|
|---|---|
|**TTL (expiry)**|Simplest; bounded staleness; use it as the **safety net** for all other strategies|
|**Explicit invalidation on write** (delete key)|Prefer **delete over update** (avoids racing writers storing stale data)|
|**Event-driven invalidation**|DB change → CDC (Debezium) / outbox event → consumers purge keys. Works across services|
|**Versioned keys / namespaces**|`catalog:v{n}:...`; bump the version to invalidate a whole group atomically|
|**Tag-based**|Keep a set of keys per tag; delete members on change (CDN "surrogate keys")|
|**Write-through**|Keeps cache in step, at write cost|

**The classic race (why cache and DB become inconsistent):**

1. Reader A misses, reads old value from DB.
2. Writer B updates DB, deletes cache key.
3. Reader A (slow) writes the **old** value into the cache → **stale until TTL**.

Mitigations: **short TTL** as a backstop; **delayed double delete** (delete again after ~500 ms); **versioned values** (store `version`, only overwrite if newer via Lua/`WATCH`); **lease/tokens** on miss (Facebook "memcache leases"); **CDC-driven invalidation** from the DB commit log (single ordered source of truth); for strict consistency don't cache, or read from the primary.

### 🔥 Q5. Cache stampede (thundering herd), penetration, avalanche, hot key

|Problem|What happens|Mitigations|
|---|---|---|
|**Cache stampede / dogpile**|A hot key expires; thousands of concurrent requests miss and hit the DB simultaneously|**Request coalescing / single-flight** (one in-process promise per key), **distributed lock** around rebuild, **stale-while-revalidate** (serve stale, refresh in background), **probabilistic early expiration** (XFetch), TTL jitter, pre-warming|
|**Cache penetration**|Requests for keys that **don't exist** (attack or bug) bypass the cache every time|**Negative caching** (cache "not found" with short TTL), **Bloom filter** of valid IDs, input validation, rate limiting|
|**Cache avalanche**|Many keys expire at the same moment, or the cache cluster goes down → DB overwhelmed|TTL jitter, multi-layer cache, replicas/HA, circuit breaker + load shedding, graceful degradation|
|**Hot key**|One key receives disproportionate traffic (single Redis shard/CPU)|**Local in-process L1 cache** with short TTL, key replication (`key#1..#N`), client-side caching (RESP3 tracking)|
|**Big key**|Multi-MB values/huge collections block the single thread|Split, compress, avoid; monitor with `--bigkeys`/`MEMORY USAGE`|

```ts
// In-process single-flight + Redis cache: only ONE caller per key rebuilds
const inflight = new Map<string, Promise<unknown>>();
async function singleFlight<T>(key: string, loader: () => Promise<T>): Promise<T> {
  if (inflight.has(key)) return inflight.get(key) as Promise<T>;
  const p = loader().finally(() => inflight.delete(key));
  inflight.set(key, p);
  return p;
}

// Cross-instance rebuild lock + stale fallback
async function getWithLock<T>(key: string, ttl: number, loader: () => Promise<T>): Promise<T> {
  const hit = await redis.get(key);
  if (hit) return JSON.parse(hit);
  const lockKey = `lock:${key}`;
  const token = crypto.randomUUID();
  const got = await redis.set(lockKey, token, 'PX', 10_000, 'NX');
  if (got) {
    try {
      const fresh = await loader();
      await redis.set(key, JSON.stringify(fresh), 'EX', ttl);
      await redis.set(`${key}:stale`, JSON.stringify(fresh), 'EX', ttl * 10);   // longer-lived stale copy
      return fresh;
    } finally {
      await redis.eval(`if redis.call('get',KEYS[1])==ARGV[1] then return redis.call('del',KEYS[1]) else return 0 end`, 1, lockKey, token);
    }
  }
  const stale = await redis.get(`${key}:stale`);
  if (stale) return JSON.parse(stale);                           // serve stale while another request rebuilds
  await new Promise(r => setTimeout(r, 50));
  return getWithLock(key, ttl, loader);                          // retry with bounded attempts in real code
}
```

**Senior-Level Perspective**

- What _not_ to cache: highly personalized or permission-dependent data without keying by user/tenant (data leak!), rapidly changing data that must be exact (inventory/balance), large rarely-reused objects.
- Layered caching: browser → CDN → API gateway → **in-process L1** (LRU, tiny TTL) → **Redis L2** → DB. Each layer adds invalidation complexity.
- Always measure **hit ratio**, eviction rate, latency, memory; a cache with a poor hit ratio is added complexity for nothing. Design so the system survives **cold cache** and **cache outage** (the DB must be able to handle the miss traffic, or you need protection).
- **Never** let a cache failure break the request path: timeouts + fallback to DB with limits.

---

## 6.3 Message Queues, Pub/Sub, Kafka, RabbitMQ, BullMQ

### 🔥 Q6. Queue vs Pub/Sub vs Event Streaming

| |**Message Queue** (point-to-point)|**Pub/Sub**|**Event Streaming / Log**|
|---|---|---|---|
|Delivery|Each message consumed by **one** consumer (competing consumers)|Each message delivered to **all** subscribers|Messages **retained**; each consumer group reads independently at its own offset|
|Persistence|Until acked/consumed|Often transient (Redis Pub/Sub: none)|Retained by time/size/compaction; **replayable**|
|Order|Per queue (best effort w/ multiple consumers)|n/a|**Per partition**|
|Use|Task distribution, work queues|Notifications, cache invalidation broadcast|Event sourcing, CDC, analytics, stream processing, audit logs|
|Examples|RabbitMQ, SQS, BullMQ|Redis Pub/Sub, SNS, NATS|**Kafka**, Redpanda, Kinesis, Pulsar, Redis Streams|

### 🔥 Q7. Kafka architecture and core concepts

```mermaid
flowchart LR
    P1[Producer A] --> T
    P2[Producer B] --> T
    subgraph T["Topic: orders (3 partitions, replication factor 3)"]
      direction TB
      PA["Partition 0: offsets 0..n"]
      PB["Partition 1"]
      PC["Partition 2"]
    end
    T --> G1["Consumer Group 'billing' (3 consumers → 1 partition each)"]
    T --> G2["Consumer Group 'analytics' (own offsets)"]
```

|Concept|Explanation|
|---|---|
|**Broker / cluster**|Kafka servers; metadata managed by **KRaft** (Raft-based controllers; ZooKeeper removed in Kafka 4.0)|
|**Topic**|Named, append-only log category|
|**Partition**|Unit of **parallelism, ordering and storage**. Order guaranteed **only within a partition**|
|**Offset**|Monotonic position within a partition; consumers track what they've read|
|**Key**|Producer partitions by `hash(key)` → all events for one key (e.g. `orderId`/`userId`) land in the same partition → ordered processing per entity|
|**Replication**|Each partition has a **leader** + follower replicas; **ISR** (in-sync replicas) set; `min.insync.replicas` + `acks=all` → durability|
|**Consumer group**|Consumers sharing a `group.id` split partitions (**max useful consumers = #partitions**); rebalancing on join/leave|
|**Retention**|By time/size (`retention.ms`), or **log compaction** (keep latest value per key: changelog/state topics)|
|**Commit**|Consumer commits offset after processing (manual commit after success = at-least-once)|
|**Why fast**|Sequential disk I/O, OS page cache, zero-copy (`sendfile`), batching + compression, partitioned parallelism|

**Producer settings:** `acks=all` (durability), `enable.idempotence=true` (no duplicates from producer retries, per partition/session), `linger.ms` + `batch.size` (throughput), `compression.type` (lz4/zstd), `retries`/`delivery.timeout.ms`. **Transactions** (`transactional.id`) give atomic multi-partition writes and **exactly-once semantics within Kafka** (consume-transform-produce); effects on external systems still need idempotency.

```ts
// kafkajs consumer: manual commit AFTER successful processing + idempotent handler
const consumer = kafka.consumer({ groupId: 'billing' });
await consumer.connect();
await consumer.subscribe({ topic: 'orders', fromBeginning: false });
await consumer.run({
  autoCommit: false,
  eachMessage: async ({ topic, partition, message }) => {
    const event = JSON.parse(message.value!.toString());
    await processIdempotently(event.id, () => billing.charge(event));          // dedupe by event id
    await consumer.commitOffsets([{ topic, partition, offset: (BigInt(message.offset) + 1n).toString() }]);
  },
});
```

**Follow-up Questions**

- How do you guarantee ordering? (Same key → same partition; one consumer per partition; avoid parallel processing within a partition or use per-key sequencing; retries can reorder unless you pause the partition.)
- Consumer lag and what to do? (Lag = latest offset − committed offset. Scale consumers up to partition count, optimize handler, increase partitions (rebalances key→partition mapping!), check slow downstream.)
- How many partitions? (Target throughput ÷ per-consumer throughput, headroom for growth; too many → more file handles, longer rebalances/recovery. Can increase but not decrease; increasing breaks key ordering guarantees for existing keys.)
- Rebalance storms? (Slow handlers exceeding `max.poll.interval.ms`/`session.timeout.ms`; use static membership, cooperative-sticky assignor, heartbeat thread tuning.)
- Poison message? (Retry topic(s) with backoff + **DLQ** topic with error metadata; don't block the partition forever.)

### 🔥 Q8. RabbitMQ vs Kafka vs BullMQ vs SQS: how to choose

| |**RabbitMQ**|**Kafka**|**BullMQ (Redis)**|**AWS SQS/SNS**|
|---|---|---|---|---|
|Model|Smart broker: exchanges (direct/topic/fanout/headers) → queues; AMQP|Dumb broker, smart consumers; distributed log|Redis-based job queue library for Node|Managed queue (+SNS fan-out)|
|Retention/replay|Messages removed after ack|**Replay** by offset|Completed jobs kept per config|Up to 14 days, no replay of acked|
|Throughput|Tens of thousands/s per node|**Millions/s** cluster-wide|Thousands–tens of thousands/s (Redis-bound)|Very high, managed|
|Ordering|Per queue|Per partition|FIFO-ish, groups in Pro|FIFO queues (limited throughput)|
|Features|Routing, TTL, priorities, DLX, acks, publisher confirms|Streams processing, compaction, CDC ecosystem|Delayed, repeatable, rate-limited, priorities, retries, flows, UI (Bull Board)|DLQ, visibility timeout, long polling|
|Ops burden|Medium|High (or managed: MSK/Confluent/Redpanda)|Low (needs Redis w/ persistence settings)|Lowest|
|Best for|Task queues with complex routing, RPC patterns|Event backbone, high volume, multiple independent consumers, replay|Node background jobs, scheduled/retry flows|Serverless/AWS-native decoupling|

**Rule of thumb:** _jobs/tasks_ → queue (BullMQ/SQS/RabbitMQ). _Events as facts with multiple consumers + replay_ → Kafka.

**RabbitMQ essentials:** producer → **exchange** → (binding + routing key) → **queue** → consumer. **Acks** (manual ack after processing; `nack/requeue`), **prefetch** (QoS) to bound in-flight messages per consumer, **publisher confirms**, durable queues + persistent messages, **DLX** (dead-letter exchange) + TTL for retry delay queues, **quorum queues** (Raft; preferred over mirrored classic queues).

---

## 6.4 Delivery Guarantees, Retries, Dead Letter Queues, Idempotent Consumers

### 🔥 Q9. At-most-once vs at-least-once vs exactly-once

|Guarantee|How|Trade-off|
|---|---|---|
|**At-most-once**|Ack/commit **before** processing; no retries|Possible **loss**, never duplicates (OK for metrics/telemetry)|
|**At-least-once**|Ack/commit **after** processing; retry on failure|**Duplicates** possible → consumers must be **idempotent**. The practical default|
|**Exactly-once**|Idempotent producers + transactions + (idempotent consumers/dedupe)|True end-to-end exactly-once is impossible across arbitrary systems (Two Generals); what's achieved is **"effectively-once" = at-least-once + idempotency** (Kafka EOS works inside Kafka)|

### 🔥 Q10. Design retries, DLQ, and an idempotent consumer

```mermaid
flowchart LR
    Q[Main queue] --> C{Consumer}
    C -- success --> ACK[ack]
    C -- transient failure --> R1[retry queue 10s] --> Q
    R1 -. still failing .-> R2[retry queue 1m] --> Q
    R2 -. exceeds max attempts .-> DLQ[Dead Letter Queue]
    C -- permanent failure (validation) --> DLQ
    DLQ --> ALERT[alert + dashboard + manual/automatic replay tooling]
```

- **Classify errors:** _transient_ (timeouts, 503, deadlocks → retry with exponential backoff + jitter) vs _permanent_ (schema/validation errors, business-rule violations → straight to DLQ; retrying will never succeed).
- **DLQ** isn't a graveyard: include original payload, headers, error, attempt count, timestamps; **alert on DLQ depth**; build a replay tool; fix the root cause then redrive.
- **Poison pill** must not block the queue/partition.
- **Idempotent consumer (inbox pattern):**

```ts
async function handle(event: { id: string; type: string; payload: any }) {
  await db.tx(async (tx) => {
    const inserted = await tx.query(
      'INSERT INTO processed_events (event_id, consumer) VALUES ($1, $2) ON CONFLICT DO NOTHING', [event.id, 'billing']);
    if (inserted.rowCount === 0) return;                 // duplicate → skip silently
    await applyBusinessLogic(tx, event);                 // business write + dedupe record commit atomically
  });
}
```

- **Ordering + retries:** retrying a failed message while later ones succeed reorders processing; handle via per-key blocking, version numbers (ignore older), or state-machine transitions that tolerate it.
- **Backoff:** `delay = min(cap, base * 2^attempt) * random(0.5..1.5)`.

---

## 6.5 Eventual Consistency, Distributed Transactions, Sagas, Outbox

### 🔥 Q11. What is eventual consistency, and how do you design for it?

**Answer** If no new updates occur, all replicas/derived views **converge** to the same value _eventually_. Trade-off for availability/latency/scalability. Design implications: show **pending** states in the UI; make operations **idempotent and commutative where possible**; use **versioning/vector clocks/CRDTs** for conflict resolution; give **read-your-writes** where users expect it (route the user's reads to primary for a short window, or use causal consistency tokens); communicate **SLAs for propagation lag**; build **reconciliation jobs** that compare sources of truth.

### 🔥 Q12. The dual-write problem and the Transactional Outbox

**Problem:** "Save order to DB **and** publish `OrderCreated` to Kafka." No transaction spans both. If you write DB then publish and crash in between → **lost event**; reverse order → **phantom event**.

**Outbox pattern:** write the business row **and** an `outbox` row in **the same local DB transaction**. A separate **relay** (poller or **CDC** with Debezium reading the WAL/binlog) publishes outbox rows to the broker and marks them sent. Consumers are idempotent because delivery is at-least-once.

```mermaid
sequenceDiagram
    participant API
    participant DB as Order DB
    participant Relay as Outbox Relay / Debezium
    participant K as Kafka
    participant C as Consumers
    API->>DB: BEGIN; INSERT order; INSERT outbox(event); COMMIT
    Relay->>DB: poll / read WAL for new outbox rows
    Relay->>K: publish event (key=orderId)
    Relay->>DB: mark published
    K->>C: deliver (at-least-once) → idempotent handling
```

```sql
CREATE TABLE outbox (
  id BIGSERIAL PRIMARY KEY, aggregate_id UUID NOT NULL, type TEXT NOT NULL,
  payload JSONB NOT NULL, created_at TIMESTAMPTZ DEFAULT now(), published_at TIMESTAMPTZ
);
-- Poller (multiple relays safe with SKIP LOCKED)
SELECT * FROM outbox WHERE published_at IS NULL ORDER BY id FOR UPDATE SKIP LOCKED LIMIT 100;
```

### 🔥 Q13. Distributed transactions: 2PC vs Saga

| |**2PC (Two-Phase Commit)**|**Saga**|
|---|---|---|
|Idea|Coordinator asks all participants to **prepare**, then **commit**|Sequence of **local transactions**, each with a **compensating action**|
|Consistency|Strong (atomic)|Eventual|
|Availability|Blocking; coordinator failure can lock resources|High|
|Isolation|Yes|**No isolation** (intermediate states visible; need semantic locks, "pending" states)|
|Fit|Within one DB cluster / XA across few resources|Microservices, long-running business processes|

**Saga styles**

- **Choreography:** services react to each other's events. Decentralized; simple for few steps; hard to see/track the whole flow, cyclic dependencies risk.
- **Orchestration:** a central orchestrator (state machine; e.g. Temporal, AWS Step Functions, Camunda, or a custom saga table) commands each step. Clear visibility, easier error handling; orchestrator must be reliable.

```mermaid
sequenceDiagram
    participant O as Order Service (orchestrator)
    participant P as Payment
    participant I as Inventory
    participant S as Shipping
    O->>P: ChargeCard
    P-->>O: Charged
    O->>I: ReserveStock
    I-->>O: Failed (out of stock)
    Note over O: compensate in reverse order
    O->>P: RefundCard
    P-->>O: Refunded
    O->>O: mark order CANCELLED
```

**Saga design rules:** every step and compensation **idempotent** and **retryable**; compensations must be **commutative/safe if the original step never ran** (receive "cancel" before "charge"); persist saga state; use **timeouts**; handle **non-compensatable steps** last (e.g. sending an email, shipping) via the **pivot transaction** concept; surface "pending/cancelling" states.

---

## 6.6 CAP / PACELC, Consistency vs Availability, Distributed Locks

### 🔥 Q14. Explain CAP theorem correctly

**Answer** In the presence of a **network Partition (P)**, a distributed data store must choose between **Consistency (C: linearizability: every read sees the latest write)** and **Availability (A: every non-failing node answers)**. Partitions _will_ happen, so the real choice is **CP vs AP during a partition**; when there's no partition you can have both (the trade-off then becomes latency vs consistency: **PACELC**: _if Partition → A or C; Else → Latency or Consistency_).

|System|Typical behavior|
|---|---|
|ZooKeeper, etcd, Consul, HBase, Spanner, MongoDB (w/ majority concerns), PostgreSQL single-primary sync|**CP**: refuse/timeout minority-side requests|
|Cassandra, DynamoDB (default eventual), Riak, CouchDB|**AP** with tunable consistency (quorum `R + W > N` gives strong consistency)|

**Common mistakes:** "pick any two of three"; labeling a whole database as just CP or AP (it's per-operation and configuration-dependent); confusing CAP's **C** with ACID's **C**.

**Consistency spectrum:** linearizable → sequential → causal → read-your-writes / monotonic reads → eventual.

### 🔥 Q15. Distributed locks: how do you implement them and what are the dangers?

**Use cases:** ensure only one instance runs a cron job, serialize access to a shared external resource, prevent duplicate processing of a key. **Prefer avoiding locks** (idempotency, unique constraints, partitioned ownership via queues/Kafka partitions, DB row locks) when possible.

**Redis single-instance lock (correct form)**

```ts
const token = crypto.randomUUID();
const acquired = await redis.set(`lock:invoice:${id}`, token, 'PX', 30_000, 'NX');    // atomic set-if-absent with TTL
if (!acquired) return;                                                                // someone else holds it
try { await doWork(); }
finally {
  // Release only if I still own it (Lua is atomic)
  await redis.eval(`if redis.call("get",KEYS[1])==ARGV[1] then return redis.call("del",KEYS[1]) else return 0 end`, 1, `lock:invoice:${id}`, token);
}
```

**Dangers**

1. **TTL expiry while still working** (GC pause, slow I/O) → two holders. Mitigate: lock **renewal/watchdog**, keep critical sections short.
2. **Failover loses the lock** (async replication): replica promoted without the key. **Redlock** (majority of N independent Redis nodes) tries to address this, but Martin Kleppmann's critique argues it is unsafe under timing assumptions (clock jumps, process pauses), while antirez disputes parts of that critique; the takeaway: **don't use Redis locks for correctness-critical mutual exclusion** (efficiency-only locks are fine).
3. **Fencing tokens:** the lock service issues a monotonically increasing token; the **protected resource rejects writes with an older token**. This is the actually-safe approach (needs resource cooperation). Consensus systems (**etcd, ZooKeeper, Consul**) provide leases and ordering suited for this.
4. Alternatives: **Postgres advisory locks** (`pg_try_advisory_xact_lock`), row-level `SELECT ... FOR UPDATE`, **optimistic concurrency** (version column).

---

## 6.7 Fault Tolerance and Resilience Patterns

### 🔥 Q16. Explain Timeout, Retry, Circuit Breaker, Bulkhead, and friends: when and how?

|Pattern|Purpose|Key settings / gotchas|
|---|---|---|
|**Timeout**|Never wait forever. **Every** network call needs one (connect, request, overall deadline)|Budget timeouts along the call chain (downstream < upstream); propagate **deadlines**|
|**Retry**|Recover from **transient** faults|Only **idempotent** ops; **exponential backoff + jitter**; max attempts; **retry budgets** (≤10% extra load); retry only at **one layer** (retry storms multiply: 3 layers × 3 attempts = 27×)|
|**Circuit Breaker**|Stop calling a failing dependency; fail fast, give it time to recover|States: **Closed** → (failure rate > threshold) → **Open** (reject immediately) → after cooldown **Half-Open** (probe a few requests) → Closed/Open. Libraries: `opossum`|
|**Bulkhead**|Isolate resources so one failing dependency can't exhaust everything (like ship compartments)|Separate pools/semaphores/queues per dependency or per tenant; separate worker pools|
|**Rate limiter / Load shedding**|Protect self from overload|Prioritize critical requests; return 429/503 quickly|
|**Fallback / Graceful degradation**|Serve cached/default/partial response|Document the degraded mode; don't hide failures from monitoring|
|**Hedged requests**|Send a duplicate request after p95 latency to cut tail latency|Only for idempotent reads; adds load|
|**Backpressure**|Slow producers when consumers can't keep up|Bounded queues, streams, 429|
|**Idempotency**|Makes retries safe|See 4.9|
|**Health checks / self-healing**|Detect & replace unhealthy instances|Liveness vs readiness|
|**Redundancy / multi-AZ / multi-region**|Eliminate single points of failure|Failover testing, chaos engineering|

```mermaid
stateDiagram-v2
    [*] --> Closed
    Closed --> Open: failures ≥ threshold within window
    Open --> HalfOpen: after resetTimeout
    HalfOpen --> Closed: probe requests succeed
    HalfOpen --> Open: any probe fails
```

```ts
// Circuit breaker with opossum + timeout + fallback
import CircuitBreaker from 'opossum';
const breaker = new CircuitBreaker(callPaymentGateway, {
  timeout: 3000,                    // call considered failed after 3s
  errorThresholdPercentage: 50,     // open when ≥50% fail
  resetTimeout: 10_000,             // try half-open after 10s
  volumeThreshold: 10,              // min requests before evaluating
});
breaker.fallback(() => ({ status: 'PENDING', reason: 'gateway unavailable' }));
breaker.on('open', () => metrics.increment('breaker.payment.open'));
const result = await breaker.fire(order);
```

**Senior-Level Perspective:** cascading failure is a _capacity_ problem: slow dependency → threads/sockets/connections pile up → latency rises everywhere. In Node: pending promises hold memory, sockets exhaust, event loop gets busy with timeouts. **Timeouts + bulkheads + load shedding + breakers** together prevent it. Test with fault injection (latency/error injection, kill pods, game days).

---

<a id="ch7"></a>

