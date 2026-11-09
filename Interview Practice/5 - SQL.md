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