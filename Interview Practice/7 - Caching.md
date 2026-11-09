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