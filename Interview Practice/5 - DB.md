# Chapter 5 — Databases and Data Management

> Examples use **PostgreSQL** syntax unless stated; MySQL/InnoDB differences are called out because both appear in interviews.

## 5.1 SQL: Normalization, Joins, Indexes, Query Optimization, Execution Plans

### 🔥 Q1. Normalization vs denormalization

**Answer** **Normalization** organizes data to remove redundancy and update anomalies (insert/update/delete anomalies).

|Normal form|Rule|Violation example|
|---|---|---|
|**1NF**|Atomic values, no repeating groups/arrays in columns|`phones = "123,456"`|
|**2NF**|1NF + no partial dependency on part of a composite key|`order_items(order_id, product_id, product_name)`: `product_name` depends only on `product_id`|
|**3NF**|2NF + no transitive dependency (non-key → non-key)|`orders(order_id, zip, city)`: `city` depends on `zip`|
|**BCNF**|Every determinant is a candidate key||

**Denormalization** deliberately duplicates data to avoid joins/aggregations on hot read paths: precomputed counters (`comment_count`), copying `customer_name` onto an invoice (**snapshotting**: a _correctness_ requirement, because the invoice must not change if the customer renames), materialized views, read models in CQRS, search indexes.

**Trade-off:** normalized = write-friendly, consistent, smaller; denormalized = read-optimized but must keep copies in sync (triggers, application logic, async projections) and risks drift. **Normalize first, denormalize with evidence** (measured slow query, read:write ratio).

### 🔥 Q2. SQL joins

|Join|Returns|
|---|---|
|`INNER JOIN`|rows with matches in both|
|`LEFT [OUTER] JOIN`|all left rows + matches (NULLs for no match)|
|`RIGHT JOIN`|mirror of left|
|`FULL OUTER JOIN`|all rows from both|
|`CROSS JOIN`|Cartesian product|
|`SELF JOIN`|table joined to itself (hierarchies)|
|`LATERAL` / `CROSS APPLY`|subquery referencing preceding tables (top-N per group)|
|Semi-join (`EXISTS`/`IN`)|filter without duplicating rows|
|Anti-join (`NOT EXISTS` / `LEFT JOIN ... WHERE r.id IS NULL`)|rows without a match. Prefer `NOT EXISTS` over `NOT IN` (NULL trap)|

**Join algorithms** (the planner picks): **Nested loop** (small outer + indexed inner), **Hash join** (build hash on smaller side; equality joins; large unsorted), **Merge join** (both sides sorted, e.g. by index).

```sql
-- Latest 3 orders per customer (top-N-per-group) with LATERAL
SELECT c.id, o.*
FROM customers c
CROSS JOIN LATERAL (
  SELECT * FROM orders o WHERE o.customer_id = c.id ORDER BY o.created_at DESC LIMIT 3
) o;

-- NOT IN trap: returns zero rows if the subquery contains a NULL
SELECT * FROM a WHERE id NOT IN (SELECT a_id FROM b);        -- dangerous
SELECT * FROM a WHERE NOT EXISTS (SELECT 1 FROM b WHERE b.a_id = a.id);  -- correct
```

### 🔥 Q3. How do indexes work? When do they help or hurt?

**Answer** An index is a separate data structure that lets the DB find rows without scanning the whole table. The default is a **B-tree** (balanced, sorted; supports `=`, `<`, `>`, `BETWEEN`, `ORDER BY`, prefix `LIKE 'abc%'`): lookups are O(log n) with high fan-out (~3–4 levels for millions of rows).

|Index type|Use|
|---|---|
|**B-tree**|General purpose|
|**Hash**|Equality only (Postgres; rarely better than B-tree)|
|**GIN** (Postgres)|Arrays, `jsonb`, full-text search (inverted index)|
|**GiST / SP-GiST**|Geometric, ranges, nearest neighbor|
|**BRIN**|Huge append-only, naturally ordered tables (tiny index)|
|**Full-text** (MySQL FULLTEXT / PG `tsvector`)|Text search|
|**Clustered index** (InnoDB: primary key _is_ the table; PG heap tables are unclustered)|Row data stored in PK order|

**Index design rules**

- **Composite index leftmost-prefix rule:** index `(a, b, c)` serves filters on `a`, `a,b`, `a,b,c` — **not** `b` alone. Order columns: **equality columns first, then range/sort column last** (ESR-like thinking).
- **Selectivity:** index columns that narrow results; low-cardinality columns (boolean) alone are poor candidates (but **partial indexes** like `WHERE status='pending'` are great).
- **Covering index** (`INCLUDE` in PG, or all selected columns in the index) → **index-only scan**, no table lookup.
- **Partial index:** `CREATE INDEX ON orders (customer_id) WHERE deleted_at IS NULL;`
- **Expression index:** `CREATE INDEX ON users (lower(email));` to serve `WHERE lower(email)=...`.
- **Costs:** every index slows `INSERT/UPDATE/DELETE`, uses disk/RAM, increases vacuum work. Drop unused indexes (`pg_stat_user_indexes.idx_scan = 0`).
- **Things that prevent index use (non-sargable):** functions on the column (`WHERE DATE(created_at)=...`, `WHERE lower(email)=...` without expression index), implicit type casts (`varchar_col = 123`), leading wildcard `LIKE '%abc'`, `OR` across different columns, `!=`, low selectivity (planner prefers a seq scan), stale statistics.
- Build in production safely: `CREATE INDEX CONCURRENTLY` (PG), `ALGORITHM=INPLACE, LOCK=NONE` / online DDL (MySQL).

### 🔥 Q4. How do you read a query execution plan and optimize a slow query?

```sql
EXPLAIN (ANALYZE, BUFFERS) SELECT o.id, c.name
FROM orders o JOIN customers c ON c.id = o.customer_id
WHERE o.status = 'paid' AND o.created_at > now() - interval '7 days'
ORDER BY o.created_at DESC LIMIT 50;
```

**What to look at**

|Plan signal|Meaning / action|
|---|---|
|`Seq Scan` on a big table with a selective filter|Missing/unusable index|
|`Index Scan` vs `Index Only Scan` vs `Bitmap Heap Scan`|Index-only avoids heap fetches (needs visibility map vacuumed)|
|**Estimated rows vs actual rows** wildly different|Stale/insufficient statistics: `ANALYZE`, increase statistics target, extended statistics|
|`Sort` with `Sort Method: external merge Disk`|`work_mem` too small, or add an index matching `ORDER BY`|
|`Nested Loop` with huge outer × loops|Missing index on inner join key, or bad estimates|
|`Rows Removed by Filter` very high|Filter not served by index|
|`Buffers: shared read` high|Cold cache / too much data touched|
|Many `loops`|N+1 inside the DB|

**Optimization workflow:** capture the slow query (`pg_stat_statements`, slow query log, MySQL `performance_schema`) → `EXPLAIN ANALYZE` → fix with index/rewrite → re-measure. **Rewrites:** select only needed columns (not `SELECT *`), avoid correlated subqueries (use joins/`EXISTS`), keyset pagination instead of `OFFSET`, batch operations, avoid `COUNT(*)` on huge tables (approximate counts / counters), push filters before joins, use CTEs knowing PG ≥12 inlines non-recursive CTEs unless `MATERIALIZED`.

**ORM pitfall: the N+1 problem**

```ts
// ❌ 1 query for orders + N queries for customers
const orders = await Order.findAll();
for (const o of orders) o.customer = await Customer.findByPk(o.customerId);
// ✅ 2 queries (eager load / join / DataLoader batching)
const orders2 = await Order.findAll({ include: Customer });
// ✅ with DataLoader (GraphQL resolvers): batch + cache per request
const customerLoader = new DataLoader(async (ids) => {
  const rows = await db.query('SELECT * FROM customers WHERE id = ANY($1)', [ids]);
  const byId = new Map(rows.rows.map(r => [r.id, r]));
  return ids.map(id => byId.get(id) ?? null);
});
```

---

## 5.2 SQL: Transactions, ACID, Isolation Levels, Concurrency, Locks, Deadlocks

### 🔥 Q5. Explain ACID

|Property|Meaning|Mechanism|
|---|---|---|
|**Atomicity**|All-or-nothing|Undo log / rollback; WAL|
|**Consistency**|Transaction moves DB from one valid state to another (constraints/invariants hold)|Constraints, triggers + application logic|
|**Isolation**|Concurrent transactions don't see each other's intermediate states (to a degree)|MVCC / locking|
|**Durability**|Committed data survives crashes|**WAL** (write-ahead log) fsync'd before commit ack; replication|

### 🔥 Q6. Isolation levels and anomalies

|Anomaly|Description|
|---|---|
|**Dirty read**|Reading uncommitted data|
|**Non-repeatable read**|Same row read twice yields different values (concurrent update committed)|
|**Phantom read**|Same range query returns different **sets** of rows (concurrent insert)|
|**Lost update**|Two read-modify-write cycles overwrite each other|
|**Write skew**|Two transactions read overlapping data, make disjoint writes that jointly violate an invariant (e.g. two doctors both go off-call)|

|Level|Dirty|Non-repeatable|Phantom|Notes|
|---|---|---|---|---|
|Read Uncommitted|possible|possible|possible|PG treats as Read Committed|
|**Read Committed** (**PG default**)|❌|possible|possible|Each _statement_ sees a fresh snapshot|
|**Repeatable Read** (**MySQL InnoDB default**)|❌|❌|PG: ❌ (snapshot isolation); InnoDB: mostly prevented via next-key locks|PG: write skew possible; serialization failures `40001` on concurrent update|
|**Serializable**|❌|❌|❌|PG uses **SSI** (detects dangerous structures, aborts one transaction → **you must retry**); InnoDB uses locking reads|

**MVCC (Multi-Version Concurrency Control):** readers don't block writers and writers don't block readers; each transaction sees a snapshot. PG stores multiple row versions (old ones cleaned by **VACUUM**; bloat if autovacuum can't keep up or long-running transactions hold back cleanup); InnoDB keeps old versions in the **undo log**.

**Preventing lost updates / enforcing invariants**

```sql
-- 1) Atomic update (best)
UPDATE accounts SET balance = balance - 100 WHERE id = 1 AND balance >= 100;   -- check rows affected = 1

-- 2) Pessimistic lock
BEGIN;
SELECT balance FROM accounts WHERE id = 1 FOR UPDATE;      -- row lock until commit
UPDATE accounts SET balance = balance - 100 WHERE id = 1;
COMMIT;

-- 3) Optimistic concurrency with a version column
UPDATE products SET stock = stock - 1, version = version + 1
WHERE id = 7 AND version = 12;                              -- 0 rows → conflict → re-read & retry

-- 4) Serializable + retry on 40001
```

```ts
// Transaction helper with retry on serialization failure/deadlock (Postgres, node-postgres)
async function withTx<T>(fn: (c: PoolClient) => Promise<T>, retries = 3): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    const client = await pool.connect();
    try {
      await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (e: any) {
      await client.query('ROLLBACK').catch(() => {});
      if (['40001', '40P01'].includes(e.code) && attempt < retries) {         // serialization_failure, deadlock_detected
        await new Promise(r => setTimeout(r, 2 ** attempt * 50 + Math.random() * 50));
        continue;
      }
      throw e;
    } finally { client.release(); }          // ALWAYS release, or the pool leaks
  }
}
```

### 🔥 Q7. Locks and deadlocks

**Lock types:** row-level (`FOR UPDATE`, `FOR NO KEY UPDATE`, `FOR SHARE`), table-level (DDL takes `ACCESS EXCLUSIVE`), advisory locks (application-defined), gap/next-key locks (InnoDB, protect ranges under Repeatable Read).

**Deadlock:** T1 locks row A then wants B; T2 locks B then wants A. The DB detects the cycle and aborts one (PG: after `deadlock_timeout` ~1 s; InnoDB: immediate detection). **Prevention:** acquire locks in a **consistent order** (e.g. sort IDs before updating), keep transactions **short**, avoid user interaction inside transactions, use lower isolation where acceptable, add indexes so statements lock fewer rows, retry on deadlock.

**`SKIP LOCKED` job-queue pattern** (a DB-backed queue without double-processing):

```sql
WITH next AS (
  SELECT id FROM jobs WHERE status = 'queued' ORDER BY id
  FOR UPDATE SKIP LOCKED LIMIT 10
)
UPDATE jobs SET status = 'running', started_at = now()
FROM next WHERE jobs.id = next.id RETURNING jobs.*;
```

**Schema migration locks (production incident class):** `ALTER TABLE ... ADD COLUMN ... DEFAULT` rewrote the table in old PG (<11); `ADD CONSTRAINT`/`CREATE INDEX` without `CONCURRENTLY` blocks writes; a long-running transaction can make an `ALTER` wait, and queries behind the `ALTER` queue behind it, causing an **outage**. Use `lock_timeout`, `NOT VALID` constraints + `VALIDATE` later, expand/contract migrations.

---

## 5.3 SQL: Keys, Constraints, Connection Pooling

### 🔥 Q8. Primary keys, foreign keys, constraints

|Item|Notes|
|---|---|
|**Primary key**|Unique, not null; defines row identity; InnoDB clusters by it (**random UUIDv4 PKs cause page splits/fragmentation → prefer UUIDv7/ULID/auto-increment for InnoDB**)|
|Surrogate vs natural key|Surrogate (ID) is stable; natural may change. Use `UNIQUE` on natural keys|
|**Foreign key**|Referential integrity; `ON DELETE CASCADE/SET NULL/RESTRICT`; **index FK columns** (PG doesn't auto-index them → slow deletes/joins)|
|`UNIQUE`, `NOT NULL`, `CHECK`, `EXCLUDE` (PG)|Push invariants into the DB: _the last line of defense against race conditions_|
|`DEFAULT`, generated columns||
|Soft delete (`deleted_at`)|Complicates uniqueness (use partial unique index `WHERE deleted_at IS NULL`) and every query|
|Sequences/identity|Gaps are normal (rollbacks); don't use for business numbering without care|

**Interview trap:** "Check-then-insert" in application code (`if (!exists) insert`) is a **race condition**. Use a `UNIQUE` constraint + handle the violation (`INSERT ... ON CONFLICT DO NOTHING/UPDATE`).

### 🔥 Q9. Connection pooling: why, how big, and what goes wrong?

**Answer** Each DB connection is expensive (PG: a **process** per connection ~5–10 MB; handshake/TLS/auth cost). A **pool** keeps a bounded set of reusable connections. The **application pool** (e.g. `pg.Pool`, `mysql2` pool, Prisma/Knex pool) limits per-process connections; an **external pooler** (PgBouncer, RDS Proxy, ProxySQL) multiplexes many app connections onto few DB connections.

**Sizing:** total connections = `pods × pool.max` must be < DB `max_connections` (leave room for admin/migrations). A good starting point: pool size ≈ `(core_count × 2) + effective_spindle_count` on the DB side (the HikariCP "pool sizing" heuristic); more connections ≠ more throughput (context switching, lock contention). Throughput is bounded by DB CPU/IO, so **queueing in the app pool is better than overloading the DB**.

```ts
const pool = new Pool({
  max: 10,                       // per process
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 2_000, // fail fast when pool is exhausted instead of hanging forever
  statement_timeout: 5_000,       // kill runaway queries
  query_timeout: 6_000,
  application_name: 'orders-api',
});
pool.on('error', (err) => logger.error({ err }, 'idle client error'));    // otherwise crashes the process
```

**PgBouncer modes:** _session_ (safe, little multiplexing), **transaction** (best multiplexing; **breaks** session state: `SET`, session advisory locks, `LISTEN/NOTIFY`, prepared statements in older versions), _statement_.

**Pool exhaustion symptoms & causes:** requests hang then time out, `timeout exceeded when trying to connect`. Causes: **leaked connections** (forgot `client.release()` on error paths), long transactions, slow queries holding connections, a burst beyond pool capacity, holding a connection while doing external HTTP calls (**never do slow I/O inside a transaction**), pool per request by mistake, too many pods × pool size. Fix → Chapter 9 scenario.

**Serverless note:** Lambda/edge functions multiply connections → use RDS Proxy/PgBouncer/HTTP-based drivers.

---

## 5.4 MongoDB: Architecture, Document Modeling, Embedding vs Referencing, Indexing

### 🔥 Q10. Describe MongoDB's architecture

**Answer** MongoDB is a **document database** storing BSON (binary JSON) documents in **collections** (max doc size 16 MB). Default storage engine **WiredTiger** (document-level concurrency control, MVCC-style snapshots, compression (snappy/zstd), an internal cache sized by default ~50% of (RAM − 1 GB), journal/WAL + checkpoints every ~60 s).

```mermaid
flowchart TB
    APP[App / driver] --> R1[mongos router]
    APP --> R2[mongos router]
    R1 & R2 --> CFG["Config servers (replica set): shard metadata"]
    R1 --> S1
    R1 --> S2
    R2 --> S1
    R2 --> S2
    subgraph S1["Shard 1 (replica set)"]
      P1[(Primary)] --> A1[(Secondary)]
      P1 --> B1[(Secondary)]
    end
    subgraph S2["Shard 2 (replica set)"]
      P2[(Primary)] --> A2[(Secondary)]
      P2 --> B2[(Secondary)]
    end
```

- **Replica set:** 1 primary (writes) + secondaries (replicate via **oplog**) + optional arbiter; automatic **election** on primary failure (Raft-like protocol; typically seconds). Odd member count.
- **Sharded cluster:** `mongos` routers + config server replica set + shards (each a replica set). Collections are partitioned by a **shard key** into chunks distributed by the balancer.

### 🔥 Q11. Embedding vs referencing: how do you model data?

**Answer** Model by **access patterns**, not by entity-relationship purity. "Data that is accessed together should be stored together."

|          | **Embed** (nested docs/arrays)                                                                     | **Reference** (store `_id`, `$lookup` or app-level join)                                                |
| -------- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| Use when | **1:1, 1:few**, child lifecycle tied to parent, read together, bounded growth                      | **1:many (large), many:many**, children accessed independently, unbounded growth, shared across parents |
| Pros     | Single read, atomic single-document writes (no transaction needed)                                 | No duplication, smaller docs, flexible updates                                                          |
| Cons     | **Unbounded arrays** → 16 MB limit, document growth/moves, index bloat; duplication on shared data | Multiple round trips / `$lookup` cost (not a true join; avoid across shards)                            |

```js
// Embedded: order with its line items (bounded, always read together)
{ _id: ObjectId(), customerId, status: 'paid',
  items: [{ sku: 'A1', name: 'Mug', price: 9.5, qty: 2 }],       // snapshot of name/price at purchase time
  shipping: { city: 'Pune', zip: '411001' }, total: 19 }

// Referenced: blog post and comments (unbounded) → separate collection
{ _id, postId, authorId, text, createdAt }       // index { postId: 1, createdAt: -1 }
```

**Schema design patterns** (MongoDB "Building with Patterns")

|Pattern|Problem it solves|
|---|---|
|**Subset**|Embed only the hot subset (latest 10 reviews) with the rest in another collection → working set fits in RAM|
|**Bucket**|Time-series/IoT: group many readings into one doc per hour/device → fewer docs/index entries (or use native **time series collections**)|
|**Computed**|Precompute aggregates (counts, sums) on write|
|**Extended reference**|Copy a few frequently needed fields (`customerName`) from the referenced doc to avoid joins|
|**Outlier**|Handle few huge documents (celebrity with 10M followers) separately|
|**Schema versioning**|`schemaVersion` field + lazy migration on read|
|**Polymorphic**|Different shapes in one collection with a `type` discriminator|
|**Approximation**|Counters updated every N events|

**Anti-patterns:** unbounded arrays; massive documents; too many collections; unneeded indexes; `$lookup`-heavy relational modeling; storing large blobs in docs (use GridFS/object storage); using ObjectId timestamps as the only date.

**Follow-up Questions**

- Schema-less ≠ schema-free: how do you enforce structure? (**JSON Schema validation** on collections (`validator`), app-level Mongoose/Zod schemas, versioning.)
- Why `$lookup` isn't a drop-in for SQL joins? (Runs per input document, limited index usage in sharded setups; cost scales with the pipeline; prefer modeling to avoid it.)

### 🔥 Q12. MongoDB indexing strategies

|Index|Notes|
|---|---|
|Single field, **compound** (`{ status:1, createdAt:-1 }`)|Prefix rule applies; direction matters for multi-field sorts|
|**Multikey**|Index over array fields (one entry per element); at most one array field per compound index|
|**Text**, **Geospatial (2dsphere)**, **Wildcard**, **Hashed** (equality, shard keys), **TTL** (auto-expire docs by date), **Partial**, **Sparse**, **Unique**, **Clustered** (newer), **Atlas Search/Vector**||
|**Covered query**|All fields in the filter + projection are in the index, and `_id` excluded/in index → no document fetch|

**The ESR rule for compound indexes:** order keys as **E**quality → **S**ort → **R**ange.

```js
// Query: status = 'paid' AND createdAt > X ORDER BY amount DESC
db.orders.createIndex({ status: 1, amount: -1, createdAt: 1 });   // E, S, R
db.orders.find({ status: 'paid', createdAt: { $gt: X } }).sort({ amount: -1 })
  .explain('executionStats');
// Look for: winningPlan.stage = IXSCAN (not COLLSCAN), totalKeysExamined ≈ nReturned,
// totalDocsExamined ≈ nReturned, no in-memory SORT stage (SORT = blocking; 100MB limit w/o allowDiskUse)
```

**Operational rules:** every index costs RAM and write throughput; keep the **working set + indexes in RAM**; remove unused indexes (`$indexStats`); build indexes on large collections with rolling builds on replica sets; use `hint()` sparingly; avoid regex without anchored prefix; avoid `$ne/$nin`/`$where`/negations that can't use indexes well; case-insensitive search needs **collation** indexes.

---

## 5.5 MongoDB: Aggregation, Transactions, Replication, Sharding, Concerns, Performance

### 🔥 Q13. Aggregation pipeline

A pipeline is an ordered series of stages; each transforms the stream of documents. Key stages: `$match`, `$project`/`$addFields`, `$group`, `$sort`, `$limit`/`$skip`, `$unwind`, `$lookup`, `$facet`, `$bucket`, `$setWindowFields`, `$merge`/`$out`, `$count`, `$search`.

```js
// Top 5 customers by revenue in the last 30 days, with their names
db.orders.aggregate([
  { $match: { status: 'paid', createdAt: { $gte: new Date(Date.now() - 30*864e5) } } },   // 1) filter FIRST (uses index)
  { $group: { _id: '$customerId', revenue: { $sum: '$total' }, orders: { $sum: 1 } } },
  { $sort: { revenue: -1 } },
  { $limit: 5 },                                                                          // $sort+$limit coalesce into top-k
  { $lookup: { from: 'customers', localField: '_id', foreignField: '_id', as: 'customer' } },
  { $unwind: '$customer' },
  { $project: { _id: 0, name: '$customer.name', revenue: 1, orders: 1 } },
]);
```

**Optimization:** put `$match`/`$sort`/`$limit` early (so indexes are used; the optimizer reorders some); `$project` to drop fields; avoid `$unwind` on big arrays before `$match`; `$group` has a **100 MB per-stage memory limit** (use `allowDiskUse` (default in recent versions for some stages)); `$lookup` against an indexed foreign field; precompute with `$merge` into summary collections (materialized views) for heavy reporting; use `explain("executionStats")`.

### 🔥 Q14. MongoDB transactions

- Single-document operations are **atomic** (including nested arrays), which is why embedding reduces the need for transactions.
- **Multi-document ACID transactions** (replica sets since 4.0, sharded clusters since 4.2) use snapshot isolation. They have a **60 s default lifetime** (`transactionLifetimeLimit`), performance cost, and increase WiredTiger cache pressure; design to need them rarely.

```js
const session = client.startSession();
try {
  await session.withTransaction(async () => {                // withTransaction retries on TransientTransactionError / UnknownTransactionCommitResult
    const accounts = client.db('bank').collection('accounts');
    const res = await accounts.updateOne({ _id: from, balance: { $gte: amt } }, { $inc: { balance: -amt } }, { session });
    if (res.modifiedCount !== 1) throw new Error('Insufficient funds');
    await accounts.updateOne({ _id: to }, { $inc: { balance: amt } }, { session });
  }, { readConcern: { level: 'snapshot' }, writeConcern: { w: 'majority' } });
} finally { await session.endSession(); }
```

### 🔥 Q15. Replication, read/write concerns, read preference

|Setting|Options|Meaning|
|---|---|---|
|**Write concern** `w`|`1` (primary ack), `majority` (**durable across failover**; default in modern versions), number, `j: true` (journaled)|Controls how many nodes acknowledge before the write returns|
|**Read concern**|`local` (default), `available`, `majority` (only majority-committed data → no rollbacks), `linearizable` (strongest, slow), `snapshot` (transactions)|Consistency of data read|
|**Read preference**|`primary` (default), `primaryPreferred`, `secondary`, `secondaryPreferred`, `nearest`|Where reads go; secondaries can be **stale** (replication lag)|

**Failover behavior:** writes with `w:1` can be **rolled back** if the primary fails before replication, so use `w: majority` for important data. Use **retryable writes** (`retryWrites=true`) and handle `NotWritablePrimary`; set sensible `serverSelectionTimeoutMS`. **Causal consistency** sessions give read-your-writes on secondaries.

**Replication lag causes:** heavy writes, slow secondaries, network, long-running index builds. Monitor `rs.printSecondaryReplicationInfo()`/oplog window; size the oplog for maintenance windows.

### 🔥 Q16. Sharding and choosing a shard key

**When to shard:** data/working set exceeds a single replica set's RAM/disk, or write throughput exceeds one primary. _Vertical scaling, indexes, archiving and read replicas come first._ Sharding adds complexity.

|Shard key type|Behavior|Risk|
|---|---|---|
|**Ranged** (e.g. `{ tenantId:1, createdAt:1 }`)|Contiguous ranges → efficient range queries / targeted ops|**Hotspots** with monotonically increasing keys (`_id`, timestamp): all inserts hit the last chunk|
|**Hashed** (`{ userId: 'hashed' }`)|Even distribution of writes|Range queries scatter to all shards|
|**Compound**|Balance targeting + distribution|Need careful cardinality|
|**Zone sharding**|Pin ranges to regions/hardware|Data residency/tiering|

**A good shard key has:** high **cardinality**, good **frequency** distribution (no dominant value → jumbo chunks), **non-monotonic** insertion pattern, and appears in **most queries** (**targeted** vs **scatter-gather** queries). Since 5.0 you can **reshard** a collection (and refine the key); earlier it was effectively permanent.

### 🔥 Q17. MongoDB performance best practices

1. Model for access patterns; keep documents small; avoid unbounded arrays.
2. Index to support queries (ESR), verify with `explain`, remove unused/duplicate indexes. Keep **indexes in RAM**.
3. Use **projection** (return only needed fields) and **pagination** by range (`_id`/`createdAt` cursor) not `skip(n)` on large offsets.
4. **Slow query diagnosis:** database profiler (`db.setProfilingLevel(1, { slowms: 100 })`), `currentOp`, `$indexStats`, Atlas Performance Advisor, `mongostat`/`mongotop`.
5. Use **bulk operations** (`bulkWrite`, `insertMany` with `ordered:false`) to batch.
6. **Connection pooling:** reuse a single `MongoClient` per process (it manages a pool; `maxPoolSize` default 100); never create a client per request.
7. **TTL indexes** for expiring data; time-series collections for metrics; **archive** old data (online archive/tiering).
8. Write concern/read preference tuned per operation; avoid reading from secondaries when you need fresh data.
9. Avoid `$where`/JS execution; avoid large `$in` lists; avoid collection scans.
10. **Schema validation** + migrations with `schemaVersion`; **change streams** for CDC/event-driven integration (resumable via resume tokens).
11. Security: enable auth/TLS, least-privilege roles, network isolation, field-level/queryable encryption where needed, **NoSQL injection** protection (reject objects where strings are expected).

---

## 5.6 SQL vs NoSQL Decision Framework

### 🏗️ Q18. How do you choose between PostgreSQL/MySQL and MongoDB (and others)?

|Factor|Prefer **SQL** (PostgreSQL/MySQL)|Prefer **MongoDB / document**|
|---|---|---|
|Data shape|Highly relational, many-to-many, strict schema|Hierarchical, varied/evolving shapes, aggregate-oriented (read a whole "thing")|
|Integrity|Strong constraints, FKs, multi-row ACID in the core design|Aggregate-level atomicity is enough|
|Query flexibility|Ad-hoc joins, reporting, analytics|Known access patterns, key/document lookups|
|Scale|Vertical + read replicas goes a long way; sharding via Citus/Vitess|Native horizontal sharding|
|Team/ecosystem|SQL skills, mature tooling|JSON-native developer experience|
|Consistency|Strong by default|Tunable|

Other stores: **Redis** (cache/ephemeral), **Elasticsearch/OpenSearch** (search), **Cassandra/DynamoDB** (huge write throughput, predictable key access, tunable consistency), **ClickHouse/BigQuery** (analytics/OLAP), **Neo4j** (graph), **S3** (blobs), **Time-series DBs**. **Polyglot persistence** is common, but each added datastore is operational cost: default to **PostgreSQL** (JSONB gives flexible docs inside relational) until a workload clearly demands otherwise.

> **Interview tip:** "It depends" is only a good answer if followed by _what it depends on_ and a concrete recommendation for the scenario given.

---
