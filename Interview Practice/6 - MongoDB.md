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

| **Embed** (nested docs/arrays) | **Reference** (store `_id`, `$lookup` or app-level join)                                           |                                                                                                         |
| ------------------------------ | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| Use when                       | **1:1, 1:few**, child lifecycle tied to parent, read together, bounded growth                      | **1:many (large), many:many**, children accessed independently, unbounded growth, shared across parents |
| Pros                           | Single read, atomic single-document writes (no transaction needed)                                 | No duplication, smaller docs, flexible updates                                                          |
| Cons                           | **Unbounded arrays** → 16 MB limit, document growth/moves, index bloat; duplication on shared data | Multiple round trips / `$lookup` cost (not a true join; avoid across shards)                            |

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