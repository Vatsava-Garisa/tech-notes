# Chapter 3 — Node.js: Runtime and Internals

## 3.1 Node.js Architecture and the V8 Engine

### 🔥 Q1. Describe Node.js architecture. Why is it good at I/O but bad at CPU-bound work?

**Answer** Node.js = **V8** (JS engine: parses, JIT-compiles, runs JS, GC) + **libuv** (cross-platform async I/O and the event loop) + **C++ bindings** + **core modules** (`fs`, `net`, `http`, `crypto`, `stream`, ...) + other libs (OpenSSL, zlib, llhttp, c-ares for DNS, ICU, nghttp2).

Your JavaScript runs on **one main thread**. Non-blocking I/O is delegated to the OS (epoll on Linux, kqueue on macOS/BSD, IOCP on Windows) or to libuv's **thread pool** for operations that lack async OS APIs. When results are ready, libuv queues callbacks that the event loop executes on the main thread.

```mermaid
flowchart TB
    JS["Your JS code (main thread)"] --> V8[V8: JIT + GC]
    JS --> API["Node core APIs (fs, net, http, crypto...)"]
    API --> BIND[C++ bindings]
    BIND --> UV[libuv]
    UV --> EL[Event Loop]
    UV --> OSA["OS async I/O (epoll/kqueue/IOCP): sockets, pipes, timers"]
    UV --> TP["Thread pool (default 4): fs, dns.lookup, crypto, zlib"]
    TP --> EL
    OSA --> EL
    EL -->|callbacks| JS
```

**Good at:** many concurrent, I/O-bound connections (APIs, proxies, streaming, WebSockets) with low memory per connection. **Bad at:** CPU-bound work on the main thread (image processing, big JSON transforms, crypto hashing in JS, complex regex). A 200 ms synchronous task freezes _every_ in-flight request for 200 ms.

**Follow-up Questions**

- "Node is single-threaded": is that true? (JS execution is, but the _process_ has multiple threads: V8 platform workers for GC/compilation, libuv thread pool, plus Worker Threads if you create them.)
- Why is Node efficient for I/O? (No thread-per-connection; connections are just file descriptors multiplexed by epoll; callbacks run when ready.)

---

## 3.2 The Event Loop, Its Phases, and `nextTick` / `setImmediate` / `setTimeout`

### 🔥 Q2. Explain the Node.js event loop phases.

**Answer** Each loop iteration ("tick") passes through these phases, each with a FIFO queue of callbacks:

```mermaid
flowchart TD
    T["1. timers<br/>setTimeout / setInterval callbacks whose threshold elapsed"] --> P["2. pending callbacks<br/>deferred system-level I/O callbacks (e.g. some TCP errors)"]
    P --> I["3. idle, prepare<br/>(internal)"]
    I --> PO["4. poll<br/>retrieve new I/O events, run I/O callbacks;<br/>may BLOCK waiting for I/O if nothing else scheduled"]
    PO --> C["5. check<br/>setImmediate callbacks"]
    C --> CL["6. close callbacks<br/>socket.on('close'), etc."]
    CL --> T
```

Between **every callback** (since Node 11) Node drains: **1) `process.nextTick` queue, then 2) the promise microtask queue**, until both are empty.

**Poll phase logic:**

- If poll queue is non-empty → run callbacks until empty or a system limit.
- If empty: if `setImmediate` callbacks are scheduled → proceed to _check_; else if timers are due → loop to _timers_; else block waiting for I/O (with a timeout up to the nearest timer).

### 🔥 Q3. `process.nextTick` vs `setImmediate` vs `setTimeout(fn, 0)` vs `Promise.then`

|API|Queue|Runs|Danger|
|---|---|---|---|
|`process.nextTick(fn)`|nextTick queue|**Right after the current operation completes, before promise microtasks and before the loop continues**|Recursive calls starve I/O|
|`Promise.then` / `queueMicrotask`|microtask queue|After nextTick queue drains, still before the loop moves on|Starvation if recursive|
|`setTimeout(fn, 0)`|timers phase|Next loop iteration when ≥1 ms has elapsed|Timing not guaranteed|
|`setImmediate(fn)`|check phase|After the poll phase of the current iteration|Safe for yielding|

**The classic ordering question** 🧪

```js
setTimeout(() => console.log('timeout'), 0);
setImmediate(() => console.log('immediate'));
// From the main module: ORDER IS NON-DETERMINISTIC (depends on process performance/startup time)

const fs = require('node:fs');
fs.readFile(__filename, () => {
  setTimeout(() => console.log('timeout'), 0);
  setImmediate(() => console.log('immediate'));
});
// Inside an I/O callback: ALWAYS "immediate" first, because after poll the loop goes to the check phase.
```

**When to use which**

- `nextTick`: make an API consistently async (emit events _after_ the caller attaches listeners) or clean up before anything else. Docs recommend `queueMicrotask`/promises or `setImmediate` in new code.
- `setImmediate`: break up CPU-heavy work and yield to I/O.
- `setTimeout`: real delays.

```js
// nextTick for consistent async API (Zalgo avoidance)
class Cache extends EventEmitter {
  load(key) {
    const hit = this.map.get(key);
    if (hit) process.nextTick(() => this.emit('ready', hit));   // always async
    else this.fetch(key).then(v => this.emit('ready', v));
  }
}
```

**Follow-up Questions**

- Does an unresolved timer keep the process alive? (Yes. `timer.unref()` lets the process exit if only unref'd timers remain.)
- Timer precision? (Timers are minimum thresholds, not guarantees; if the loop is busy the callback is delayed. Use `monitorEventLoopDelay` to observe.)
- How does the loop behave on Windows/macOS vs Linux? (Same phases, different OS multiplexers.)

---

## 3.3 libuv Thread Pool; Worker Threads vs Child Processes vs Cluster

### 🔥 Q4. What is the libuv thread pool, and what uses it?

**Answer** A pool of worker threads (default **4**, configurable up to 1024 via `UV_THREADPOOL_SIZE`, must be set before the pool is first used) used for work that cannot be done with non-blocking OS primitives.

|Uses the thread pool|Does **not** (uses OS async I/O)|
|---|---|
|Most `fs.*` async operations|TCP/UDP sockets, HTTP/HTTPS clients/servers|
|`dns.lookup()` (`getaddrinfo`)|Pipes, TTY|
|`crypto.pbkdf2`, `scrypt`, `randomBytes`, `randomFill`, (async) `bcrypt` native bindings|`dns.resolve*` (c-ares, own sockets)|
|`zlib` async|Timers|
|User-created native addon work via `uv_queue_work`||

**Production incident pattern:** many concurrent `bcrypt/pbkdf2` calls (login storm) saturate the 4 threads → **all** `fs` and `dns.lookup` operations queue behind them → unrelated endpoints become slow even though CPU is fine. Fixes: increase `UV_THREADPOOL_SIZE` (≈ core count), rate-limit login attempts, move hashing into Worker Threads or a dedicated service, use `dns` caching or `dns.resolve`.

### 🔥 Q5. Worker Threads vs Child Processes vs Cluster

||Worker Threads (`node:worker_threads`)|Child Process (`child_process`)|Cluster (`node:cluster`)|
|---|---|---|---|
|Isolation|Separate V8 isolate + event loop **in the same process**|**Separate OS process**|Separate processes (forked workers)|
|Memory|Own heap; can share memory via `SharedArrayBuffer` and transfer `ArrayBuffer`s|Fully separate|Fully separate|
|Communication|`postMessage` (structured clone), `MessageChannel`, `Atomics`|IPC channel, stdio pipes|IPC with primary; shared server handles|
|Startup cost|Low (ms, tens of MB)|Higher (a whole Node process, or any binary)|Higher|
|Crash impact|Unhandled exception in a worker terminates the worker (can be handled in main)|Child dies independently|Worker dies; primary can refork|
|Best for|**CPU-bound JS** (parsing, image/PDF, crypto, compression)|Running **external programs** (ffmpeg, git, python), sandboxing untrusted code, isolation|**Scaling an HTTP server across CPU cores** on one machine|
|Port sharing|n/a|n/a|Yes: primary distributes connections (round-robin on Linux)|

```js
// Worker thread pool pattern (use `piscina` in production)
// main.mjs
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';

export function runInWorker(payload) {
  return new Promise((resolve, reject) => {
    const w = new Worker(new URL('./hash-worker.mjs', import.meta.url), { workerData: payload });
    w.once('message', resolve);
    w.once('error', reject);
    w.once('exit', (code) => code !== 0 && reject(new Error(`worker exit ${code}`)));
  });
}

// hash-worker.mjs
import { parentPort, workerData } from 'node:worker_threads';
import { pbkdf2Sync } from 'node:crypto';
parentPort.postMessage(pbkdf2Sync(workerData.password, workerData.salt, 310_000, 32, 'sha256').toString('hex'));
```

```js
// Cluster
import cluster from 'node:cluster';
import { availableParallelism } from 'node:os';
if (cluster.isPrimary) {
  for (let i = 0; i < availableParallelism(); i++) cluster.fork();
  cluster.on('exit', (w, code) => { if (!w.exitedAfterDisconnect) cluster.fork(); });   // self-heal
} else {
  startHttpServer();
}
```

**Senior-Level Perspective**

- In containers/Kubernetes, **prefer one process per container and scale with replicas** instead of `cluster`; the orchestrator handles restarts, load balancing, resource limits. `cluster` remains useful on bare VMs or when sharing in-process state is impossible anyway.
- Stateful in-process data (in-memory cache, WebSocket rooms, rate-limit counters) is **per process**, so you need Redis (or sticky sessions + adapters) when running multiple processes.
- Worker threads don't make I/O faster; they are for CPU. Avoid spawning a Worker per request; use a **pool**.

---

## 3.4 Streams and Backpressure

### 🔥 Q6. What are streams, and what is backpressure?

**Answer** Streams process data **incrementally in chunks** instead of loading it fully into memory. Four types:

|Type|Example|
|---|---|
|**Readable**|`fs.createReadStream`, HTTP request (server), `process.stdin`|
|**Writable**|`fs.createWriteStream`, HTTP response, `process.stdout`|
|**Duplex**|TCP socket, WebSocket|
|**Transform**|`zlib.createGzip()`, CSV parser, crypto cipher|

Modes: **flowing/paused**, **byte mode vs object mode**. Streams are `EventEmitter`s and **async iterables**.

**Backpressure:** when the consumer is slower than the producer, buffered data accumulates in memory. Writable streams have an internal buffer limit, the `highWaterMark` (default 16 KiB for byte streams, 16 objects for object mode; `fs` streams use 64 KiB). `writable.write(chunk)` returns **`false`** when the buffer is above the mark, signaling the producer to **pause until `'drain'`** is emitted. `pipe()` and `pipeline()` implement this automatically.

```mermaid
sequenceDiagram
    participant R as Readable (fast disk)
    participant W as Writable (slow network)
    R->>W: write(chunk)
    W-->>R: false (buffer ≥ highWaterMark)
    Note over R: pause reading
    W-->>R: 'drain' event
    R->>W: resume writing
```

**Code Example: stream a large file with compression and proper error handling**

```js
import { createReadStream, createWriteStream } from 'node:fs';
import { createGzip } from 'node:zlib';
import { pipeline } from 'node:stream/promises';

await pipeline(
  createReadStream('huge.log'),
  createGzip(),
  createWriteStream('huge.log.gz'),
);   // handles backpressure, propagates errors, destroys all streams on failure

// HTTP: stream a file download without buffering it
app.get('/export', async (req, res, next) => {
  try {
    res.setHeader('Content-Type', 'application/gzip');
    await pipeline(createReadStream('big.csv'), createGzip(), res);
  } catch (e) { next(e); }
});

// Custom Transform in object mode: CSV line → parsed object, with async iteration
import { Transform } from 'node:stream';
import readline from 'node:readline';

const toJson = new Transform({
  objectMode: true,
  transform(line, _enc, cb) {
    const [id, email] = line.split(',');
    cb(null, { id, email });                  // push downstream
  },
});

// Async generator as a transform in pipeline
async function* parseLines(source) {
  let buffered = '';
  for await (const chunk of source) {
    buffered += chunk;
    const lines = buffered.split('\n');
    buffered = lines.pop();                   // keep partial last line
    for (const l of lines) yield l;
  }
  if (buffered) yield buffered;
}
```

**Common mistakes** ❌

- `readable.on('data', c => writable.write(c))` ignoring the `false` return → unbounded memory growth.
- `pipe()` without error handlers: errors in one stream don't destroy others → file descriptor leaks. Use `pipeline`.
- `fs.readFile` for multi-GB files → `ERR_FS_FILE_TOO_LARGE`/OOM.
- Forgetting to consume the HTTP response body in a client (`fetch`) → socket held open; call `res.text()`/`.body.cancel()`.

**Follow-up Questions**

- `pipe` vs `pipeline`? (`pipeline` forwards errors, cleans up, supports async generators and returns a promise.)
- Web Streams vs Node streams? (WHATWG `ReadableStream` is available globally and in `node:stream/web`; interoperate via `Readable.fromWeb/toWeb`. `fetch().body` is a Web stream.)
- How would you parse a 20 GB CSV and insert into Postgres? (Read stream → parse (`csv-parse`) → batch into e.g. 1000 rows → `COPY ... FROM STDIN` via `pg-copy-streams` for max throughput, with backpressure end to end.)

---

## 3.5 Buffers and Binary Data

### 📚 Q7. What is a `Buffer`, and what are common pitfalls?

**Answer** `Buffer` is a Node subclass of `Uint8Array` representing a fixed-length sequence of bytes, allocated **outside the V8 heap**. Used for file/network I/O, crypto, protocol parsing, and encoding conversion.

```js
const b1 = Buffer.from('héllo', 'utf8');      // bytes: strings are NOT bytes (é = 2 bytes in UTF-8)
b1.length;                                     // 6, not 5
b1.toString('hex'); b1.toString('base64'); b1.toString('base64url');

const b2 = Buffer.alloc(16);                   // zero-filled (safe)
const b3 = Buffer.allocUnsafe(16);             // NOT zeroed (faster, may leak old memory content!)
Buffer.concat([b1, b2]);
b1.equals(b2);                                 // content compare
crypto.timingSafeEqual(a, b);                  // constant-time compare for secrets/MACs

// Reading binary protocol: length-prefixed frames
function readFrame(buf, offset = 0) {
  const len = buf.readUInt32BE(offset);
  return buf.subarray(offset + 4, offset + 4 + len);    // subarray = view (no copy); slice is deprecated/alias
}
```

**Pitfalls**

- Concatenating chunks as strings splits multi-byte characters across chunk boundaries; use `StringDecoder`/`setEncoding('utf8')`, or collect `Buffer`s then `Buffer.concat`.
- `Buffer.allocUnsafe` and the shared pool (<4 KiB slices come from an 8 KiB pool): a small `subarray` can keep a large pooled allocation alive, and never use for secrets without zeroing.
- `new Buffer()` is deprecated (security).
- A `subarray` shares memory with the original: mutating one mutates the other.

---

## 3.6 EventEmitter

### 🔥 Q8. How does `EventEmitter` work? What are the common gotchas?

**Answer** Synchronous publish/subscribe core of Node (`http.Server`, streams, `process`). `emit` calls listeners **synchronously, in registration order**.

```js
import { EventEmitter, once, on } from 'node:events';

const bus = new EventEmitter();
bus.on('order', (o) => console.log('A', o));
bus.once('order', (o) => console.log('B', o));        // auto-removed after first call
bus.prependListener('order', (o) => console.log('first'));
bus.emit('order', { id: 1 });                         // sync: first, A, B
bus.off('order', handler);

// Await an event as a promise (with abort support)
const [data] = await once(bus, 'ready', { signal: AbortSignal.timeout(5000) });

// Async iteration over events
for await (const [msg] of on(bus, 'message')) { /* ... */ }
```

**Gotchas**

1. **`'error'` event with no listener throws** and (if uncaught) crashes the process. Always attach an `'error'` handler to emitters that can fail (streams, sockets, custom).
2. **Listeners run synchronously**; a slow or throwing listener blocks/aborts `emit` for the rest. A thrown exception propagates to the `emit` caller.
3. `async` listeners: rejections are **not** handled by the emitter (`captureRejections: true` option routes them to `'error'`).
4. **Memory leaks:** more than 10 listeners for one event prints `MaxListenersExceededWarning`, which usually indicates leaked listeners (adding in a loop/per request), not a number to blindly raise via `setMaxListeners`.
5. In-process only: not durable, not cross-process. For cross-service events use Redis Pub/Sub, Kafka, etc.
6. Ordering: reentrant `emit` within a listener runs nested immediately.

Custom implementation is in **Chapter 8**.

---


## 3.7 Error Handling and Unhandled Rejections

### 🔥 Q9. How should errors be classified and handled in Node.js?

**Answer** Distinguish two classes:

|**Operational errors**|**Programmer errors**|
|---|---|---|
|Examples|DB timeout, `ECONNREFUSED`, invalid user input, 3rd-party 503|`TypeError: x is undefined`, wrong argument, logic bug|
|Strategy|**Handle**: retry, fallback, return 4xx/5xx, log|**Fail fast**: log, crash, restart (state may be corrupt)|

**Mechanisms**

|Mechanism|Behavior|
|---|---|
|Sync `try/catch`|Doesn't catch async errors thrown later in callbacks|
|Callback `(err, data)`|Error-first convention; always check `err`|
|Promises/async|`.catch` / `try/await/catch`|
|`EventEmitter`|`'error'` event; unhandled → throws|
|`process.on('uncaughtException')`|Last resort. After it fires, process state is undefined: log and **exit**|
|`process.on('unhandledRejection')`|Since Node 15 default `--unhandled-rejections=throw` → becomes uncaught exception|

```js
class AppError extends Error {
  constructor(message, { status = 500, code = 'INTERNAL', isOperational = true, cause } = {}) {
    super(message, { cause });
    this.name = new.target.name;
    this.status = status; this.code = code; this.isOperational = isOperational;
    Error.captureStackTrace?.(this, new.target);
  }
}
class NotFoundError extends AppError { constructor(m) { super(m, { status: 404, code: 'NOT_FOUND' }); } }
class ValidationError extends AppError { constructor(m, details) { super(m, { status: 422, code: 'VALIDATION' }); this.details = details; } }

// Last-resort handlers
process.on('unhandledRejection', (reason) => { logger.fatal({ reason }, 'unhandledRejection'); throw reason; });
process.on('uncaughtException', (err, origin) => {
  logger.fatal({ err, origin }, 'uncaughtException');
  shutdown({ exitCode: 1 });         // graceful drain with a hard timeout, then exit
});
```

**Senior-Level Perspective**

- Never swallow errors with empty `catch`. Preserve context with `new Error('msg', { cause })`.
- Don't leak stack traces/internal messages to clients; return a stable `code` + `requestId`.
- Crash-only design: with a supervisor (K8s, systemd, PM2) restarting is safer than limping on in unknown state. Keep startup fast and stateless to make this viable.
- Use `Error` subclasses (not strings), check with `instanceof` or a `code` property; across realms/serialization boundaries prefer `code`.
- Wrap retries/timeouts around operational errors only. Never retry non-idempotent operations blindly.

---

## 3.8 Memory Management and Performance

### 🔥 Q10. What are the main Node.js performance levers and pitfalls?

| Area                  | Technique                                                                                                                                                                                                     |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Event loop health** | Never block: no sync fs/crypto/zip in request path, offload CPU to workers, chunk work. Monitor **event loop delay/lag** (`perf_hooks.monitorEventLoopDelay`) and ELU (`performance.eventLoopUtilization()`). |
| **I/O concurrency**   | Reuse connections: HTTP keep-alive `Agent` (global agent keeps alive by default since Node 19), DB pools, `undici` for HTTP clients. Bounded concurrency.                                                     |
| **Serialization**     | Avoid giant `JSON.stringify`; stream NDJSON; schema-based stringifiers; compress responses at the proxy (nginx/CDN), not in Node, if possible.                                                                |
| **Memory**            | Streams for large data; LRU with caps; avoid retaining request objects; tune `--max-old-space-size`; prefer `Buffer` pooling carefully.                                                                       |
| **GC pauses**         | Reduce allocation rate in hot paths; large young generation (`--max-semi-space-size`) can lower GC frequency for allocation-heavy services.                                                                   |
| **Startup**           | Lazy-require heavy modules, snapshot/`node:sea` options, avoid huge dependency trees.                                                                                                                         |
| **Caching**           | Memoize, HTTP caching, Redis; cache DB prepared statements.                                                                                                                                                   |
| **Scaling**           | Horizontal replicas > cluster in containers; keep services stateless.                                                                                                                                         |

```js
// Observe event loop health in production
import { monitorEventLoopDelay, performance } from 'node:perf_hooks';
const h = monitorEventLoopDelay({ resolution: 20 }); h.enable();
let lastElu = performance.eventLoopUtilization();
setInterval(() => {
  const elu = performance.eventLoopUtilization(lastElu); lastElu = performance.eventLoopUtilization();
  metrics.gauge('eventloop_delay_p99_ms', h.percentile(99) / 1e6);
  metrics.gauge('eventloop_utilization', elu.utilization);
  h.reset();
}, 10_000).unref();
```

**Rules of thumb**

- p99 event-loop delay > ~100 ms → something blocks. ELU persistently > 0.9 → you are CPU-saturated; scale out or offload.
- RSS growth with flat heap → Buffers/native/fragmentation; use `--max-old-space-size` + container limit headroom.

---

## 3.9 Node.js Security Best Practices

### 🔥 Q11. List key Node.js security practices

|Area|Practices|
|---|---|
|**Input**|Validate and sanitize all input with schemas; limit body sizes (`express.json({ limit })`); reject unknown keys; parameterized queries (never string-concat SQL/Mongo filters).|
|**Injection**|**NoSQL injection**: `{ "$gt": "" }` in login bodies → use schema validation to enforce primitives, `mongo-sanitize`. **Command injection**: avoid `exec(userInput)`; use `execFile`/`spawn` with arg arrays, no shell. **SSRF**: allow-list outbound hosts, block private IP ranges, resolve DNS then validate. **Path traversal**: `path.resolve` + prefix check; never join raw user paths. **Prototype pollution**: guard merges, schema validation. **ReDoS**: avoid nested quantifiers; use `re2` or timeouts.|
|**Auth**|Strong password hashing (**argon2id**, bcrypt, scrypt) off the main thread; short-lived access tokens; rotate refresh tokens; rate limit login; MFA; `timingSafeEqual` for secrets.|
|**Transport**|TLS everywhere, HSTS, secure cookies (`HttpOnly; Secure; SameSite`).|
|**Headers**|`helmet` (CSP, X-Content-Type-Options, frame protections), CORS allow-list (never `*` with credentials).|
|**Dependencies / supply chain**|`npm ci`, lockfiles, `npm audit`, Dependabot/Renovate, avoid typosquats, `--ignore-scripts` for untrusted installs, pin and review, SBOM, provenance (`npm publish --provenance`), minimal dependency count.|
|**Secrets**|Env vars via secret manager (Vault, AWS Secrets Manager); never commit; rotate; scrub logs (`pino` redact).|
|**Runtime**|Run as non-root in Docker, read-only filesystem, drop capabilities, minimal base image (distroless/alpine caveats), resource limits; Node **permission model** (`--permission`, Node 20+) to restrict fs/child_process/worker access (hardening layer, not a sandbox for hostile code).|
|**DoS**|Rate limiting, request/body timeouts (`server.headersTimeout`, `requestTimeout`), payload limits, pagination caps, circuit breakers, don't use `eval`/`vm` for untrusted code (`vm` isn't a security boundary).|
|**Errors/Logs**|No stack traces to clients; avoid logging PII/tokens.|

```js
// Safe command execution
import { execFile } from 'node:child_process';
execFile('convert', [inputPath, '-resize', '200x200', outputPath], { timeout: 10_000 }, cb);  // no shell, args are not parsed

// Path traversal guard
import path from 'node:path';
const ROOT = path.resolve('/srv/uploads');
function safePath(userPath) {
  const p = path.resolve(ROOT, userPath);
  if (!p.startsWith(ROOT + path.sep)) throw new AppError('Invalid path', { status: 400 });
  return p;
}
```

---

## 3.10 Graceful Shutdown and Process Management

### 🔥 Q12. How do you implement graceful shutdown in Node.js (Docker/Kubernetes)?

**Answer** On `SIGTERM` (sent by Kubernetes/Docker/systemd before `SIGKILL`) you must: (1) **stop accepting new work** (fail readiness), (2) **finish in-flight requests/jobs**, (3) **close resources** (DB pools, Redis, queues, Kafka consumers), (4) **exit** within the grace period (K8s default 30 s), forcing exit if it takes too long.

```mermaid
sequenceDiagram
    participant K as Kubernetes
    participant LB as Service/Ingress
    participant P as Node Pod
    K->>P: preStop hook (sleep ~5-10s) / mark Terminating
    K->>LB: remove Pod from endpoints (async; may lag)
    K->>P: SIGTERM
    P->>P: readiness=fail, server.close() (stop accepting), drain in-flight
    P->>P: stop consumers, finish jobs, close DB/Redis
    P-->>K: exit(0)
    Note over K,P: after terminationGracePeriodSeconds → SIGKILL
```

```ts
import http from 'node:http';

const server = http.createServer(app);
let shuttingDown = false;

app.get('/healthz', (_req, res) => res.sendStatus(200));                       // liveness
app.get('/readyz', (_req, res) => res.sendStatus(shuttingDown ? 503 : 200));   // readiness

async function shutdown(signal: string, exitCode = 0) {
  if (shuttingDown) return;
  shuttingDown = true;
  logger.info({ signal }, 'shutdown started');

  const forceTimer = setTimeout(() => { logger.error('forced exit'); process.exit(1); }, 25_000);
  forceTimer.unref();

  try {
    await new Promise((r) => setTimeout(r, 5_000));              // let LB/endpoints propagate removal
    await new Promise<void>((resolve, reject) =>
      server.close((err) => (err ? reject(err) : resolve())));    // stops new connections; waits for existing to finish
    server.closeIdleConnections?.();                              // Node 18.2+: drop idle keep-alive sockets
    await Promise.allSettled([worker.close(), kafkaConsumer.disconnect(), redis.quit(), pgPool.end()]);
    process.exit(exitCode);
  } catch (e) {
    logger.error({ e }, 'shutdown error'); process.exit(1);
  }
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
```

**Details interviewers probe**

- `server.close()` stops accepting new connections but **keep-alive connections stay open** and may keep the server from closing: use `closeIdleConnections()`, and set `Connection: close` on responses during shutdown; `closeAllConnections()` as a last resort after the deadline.
- **Race with the load balancer:** Kubernetes removes endpoints asynchronously; requests can still arrive after SIGTERM. Use a `preStop` sleep and readiness flipping.
- **PID 1 problem in Docker:** Node as PID 1 doesn't get default signal handling and doesn't reap zombies. Use `docker run --init`, `tini`, or `dumb-init`, and `CMD ["node","server.js"]` (exec form) so signals reach Node, **not** `npm start` (npm doesn't forward signals reliably).
- Workers/queues: stop fetching new jobs, wait for active jobs (BullMQ `worker.close()`), nack/requeue unfinished messages, commit Kafka offsets deliberately.
- WebSockets: send close frame, tell clients to reconnect with backoff (and jitter) to avoid thundering herd on another instance.
- Set `terminationGracePeriodSeconds` ≥ your drain time + preStop.

### 🔥 Q13. Process management in production

|Option|Notes|
|---|---|
|**Kubernetes / ECS** (preferred)|1 process per container, liveness/readiness/startup probes, HPA, resource limits|
|**systemd**|`Restart=on-failure`, `KillSignal=SIGTERM`, `TimeoutStopSec`, journald logs|
|**PM2**|Cluster mode, zero-downtime reload (`pm2 reload`), log rotation. Fine on VMs; redundant in K8s|
|**Docker restart policies**|`--restart unless-stopped`: basic supervision|
|Blue/green or rolling deployments|Combined with graceful shutdown for zero downtime|

Probes: **startup** (slow boot), **readiness** (can take traffic; depends on dependencies _carefully_: don't fail readiness for a non-critical dependency or you cause cascading outages), **liveness** (should I be restarted; keep it trivial: don't check DB in liveness).

---

## 3.11 Performance Profiling and Debugging

### 🔥 Q14. How do you profile and debug a Node.js app (including in production)?

|Symptom|Tool/Technique|
|---|---|
|High CPU|`node --cpu-prof` → `.cpuprofile` in Chrome DevTools; `0x` / `clinic flame` flamegraphs; `--prof` + `--prof-process`; Linux `perf`. Look for wide bars (self time)|
|Event loop blocked|`clinic doctor`, `monitorEventLoopDelay`, `blocked-at`; check for sync calls, big JSON, regex|
|Memory growth|Heap snapshots (`--inspect`, `v8.writeHeapSnapshot()`, `--heapsnapshot-signal`), `--heap-prof`, `clinic heapprofiler`, `process.memoryUsage()`|
|Slow requests|Distributed tracing (OpenTelemetry), per-span timings, `AsyncLocalStorage` request IDs, DB slow query logs|
|Crash|`--report-on-fatalerror`, `process.report.writeReport()` (diagnostic report), core dumps, `--abort-on-uncaught-exception`|
|Live debugging|`node --inspect=0.0.0.0:9229` (never expose publicly; use SSH tunnel/`kubectl port-forward`), `SIGUSR1` enables inspector on a running process|
|Async stack traces|Built in with `async/await`; `--stack-trace-limit`; `--enable-source-maps` for TS|
|Benchmarking|`autocannon`, `wrk`, `k6`, `tinybench`; test with realistic payloads and concurrency|
|Native/system|`strace -f -p`, `lsof -p` (FD leaks), `ss -tanp`, `top -H` (per-thread CPU: libuv pool vs main)|

```bash
# CPU profile for 30s under load
node --cpu-prof --cpu-prof-dir=./prof dist/server.js
autocannon -c 200 -d 30 http://localhost:3000/orders
# Open ./prof/*.cpuprofile in Chrome DevTools → Performance/JavaScript Profiler

# Heap snapshot on demand in a running container
node --heapsnapshot-signal=SIGUSR2 dist/server.js
kill -USR2 <pid>

# Check file descriptors / sockets for leaks
ls /proc/<pid>/fd | wc -l
ss -tan state established '( sport = :3000 )' | wc -l
```

**Debugging methodology (say this out loud in interviews):** reproduce → form hypothesis from metrics (RED/USE) → isolate layer (client, LB, app, DB, downstream) → profile → fix → verify with the same load → add alert/regression test.

---

## 3.12 AsyncLocalStorage and Modern Node APIs

### 🔥 Q15. How do you carry request context (request ID, user, tenant) without passing it everywhere?

**Answer** `AsyncLocalStorage` (`node:async_hooks`) keeps a store that follows the async call chain (like thread-local storage), across `await`, timers, promises, and callbacks.

```js
import { AsyncLocalStorage } from 'node:async_hooks';
import { randomUUID } from 'node:crypto';

export const als = new AsyncLocalStorage();

app.use((req, res, next) => {
  const ctx = { requestId: req.headers['x-request-id'] ?? randomUUID(), userId: null };
  res.setHeader('x-request-id', ctx.requestId);
  als.run(ctx, next);                          // everything downstream shares ctx
});

// Anywhere, without parameter drilling:
export const log = (msg, extra) => logger.info({ ...extra, requestId: als.getStore()?.requestId }, msg);
```

**Caveats:** small overhead; context can be lost with some callback-based libraries/connection pools (use `AsyncResource.bind`/`AsyncResource.runInAsyncScope`); stores should hold small objects.

### 📚 Q16. Modern built-ins worth knowing

- **`fetch`/`undici`** built in (Node 18+): connection pooling, `Agent`/`Pool` config, timeouts via `AbortSignal.timeout`.
- **`node:test`** runner + `assert`, mocking and coverage built in; `--watch`.
- **`--env-file`** (Node 20.6+) loading `.env` natively.
- **`node:sea`** single executable applications; **permission model**; **`node:sqlite`** (recent, experimental/stable status depends on version).
- **`timers/promises`** (`setTimeout`, `setImmediate`, `scheduler.wait`) with abort signals.
- **`stream/promises`** `pipeline`, `finished`.
- **`util.parseArgs`**, **`util.promisify`**, **`util.styleText`**.
- **`AbortController`/`AbortSignal.any`** for cooperative cancellation.
- **`crypto.randomUUID`**, `crypto.subtle` (WebCrypto).
- **`structuredClone`**, **`BroadcastChannel`**, **`Blob`**.

```js
import { setTimeout as sleep } from 'node:timers/promises';
const ac = new AbortController();
const p = sleep(10_000, null, { signal: ac.signal });
ac.abort();                                    // rejects with AbortError immediately
```

---