# Chapter 8 — Practical Coding and Problem-Solving

> **How to practice:** implement each function from a blank file, then write 3–4 tests (edge cases: empty input, errors, concurrency, `this`, cancellation). In interviews, **talk through** API, edge cases, complexity and trade-offs _before_ coding, and state what you are deliberately leaving out.

## 8.1 Debounce and Throttle 🔥

```js
// DEBOUNCE: run after `wait` ms of silence. Options: leading / trailing; cancel() and flush().
function debounce(fn, wait, { leading = false, trailing = true } = {}) {
  let timer = null, lastArgs, lastThis, result;

  const invoke = () => {
    const args = lastArgs, ctx = lastThis;
    lastArgs = lastThis = undefined;           // consumed
    result = fn.apply(ctx, args);
    return result;
  };

  function debounced(...args) {
    lastArgs = args; lastThis = this;
    const callNow = leading && timer === null;  // first call of a burst
    clearTimeout(timer);
    timer = setTimeout(() => {
      timer = null;
      if (trailing && lastArgs) invoke();       // lastArgs is undefined if the leading call consumed it
    }, wait);
    if (callNow) invoke();
    return result;                              // last computed result (like lodash)
  }
  debounced.cancel = () => { clearTimeout(timer); timer = null; lastArgs = lastThis = undefined; };
  debounced.flush = () => {
    if (timer === null) return result;
    clearTimeout(timer); timer = null;
    return lastArgs ? invoke() : result;
  };
  return debounced;
}

// THROTTLE: run at most once per `wait` ms (leading + trailing edges).
function throttle(fn, wait, { leading = true, trailing = true } = {}) {
  let last = 0, timer = null, lastArgs, lastThis;

  const invoke = (time) => {
    last = time;
    const args = lastArgs, ctx = lastThis;
    lastArgs = lastThis = undefined;
    fn.apply(ctx, args);
  };

  function throttled(...args) {
    const now = Date.now();
    if (!last && !leading) last = now;           // suppress first immediate call
    const remaining = wait - (now - last);
    lastArgs = args; lastThis = this;
    if (remaining <= 0 || remaining > wait) {    // window passed (or clock went backwards)
      if (timer) { clearTimeout(timer); timer = null; }
      invoke(now);
    } else if (!timer && trailing) {
      timer = setTimeout(() => {
        timer = null;
        if (lastArgs) invoke(leading ? Date.now() : 0);
      }, remaining);
    }
  }
  throttled.cancel = () => { clearTimeout(timer); timer = null; last = 0; lastArgs = lastThis = undefined; };
  return throttled;
}
```

**Discuss:** `this`/args preservation; trailing call uses **latest** args; `Date.now()` isn't monotonic (use `performance.now()`); on the server, debounce is used to coalesce file-watcher events or cache invalidations; throttle to respect third-party rate limits; for async functions you may want to return a promise for the trailing result.

---

## 8.2 Promise.all, Promise.race, Promise.allSettled, Promise.any 🔥

```js
const isThenable = (v) => v != null && typeof v.then === 'function';

function promiseAll(iterable) {
  return new Promise((resolve, reject) => {
    const items = Array.from(iterable);
    const results = new Array(items.length);       // preserve input ORDER, not completion order
    let remaining = items.length;
    if (remaining === 0) return resolve(results);  // empty → resolves immediately
    items.forEach((item, i) => {
      Promise.resolve(item).then(                  // Promise.resolve handles non-promises & thenables
        (value) => { results[i] = value; if (--remaining === 0) resolve(results); },
        reject,                                    // first rejection wins (later calls are no-ops)
      );
    });
  });
}

function promiseRace(iterable) {
  return new Promise((resolve, reject) => {
    for (const item of iterable) Promise.resolve(item).then(resolve, reject);   // empty iterable → forever pending
  });
}

function promiseAllSettled(iterable) {
  return promiseAll(Array.from(iterable, (item) =>
    Promise.resolve(item).then(
      (value) => ({ status: 'fulfilled', value }),
      (reason) => ({ status: 'rejected', reason }),
    )));
}

function promiseAny(iterable) {
  return new Promise((resolve, reject) => {
    const items = Array.from(iterable);
    const errors = new Array(items.length);
    let remaining = items.length;
    if (remaining === 0) return reject(new AggregateError([], 'All promises were rejected'));
    items.forEach((item, i) => {
      Promise.resolve(item).then(resolve, (err) => {
        errors[i] = err;
        if (--remaining === 0) reject(new AggregateError(errors, 'All promises were rejected'));
      });
    });
  });
}

// Timeout wrapper (race + cleanup of the timer)
function withTimeout(promise, ms, message = 'Timed out') {
  let timer;
  const timeout = new Promise((_, reject) => { timer = setTimeout(() => reject(new Error(message)), ms); });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}
```

**Discuss:** order preservation, non-promise values, empty iterables, why not `forEach(async …)`, what `withTimeout` does _not_ do (it doesn't cancel the underlying work: pair with `AbortController`).

---

## 8.3 Deep Clone 🔥

```js
function deepClone(value, seen = new WeakMap()) {
  if (value === null || typeof value !== 'object') return value;   // primitives & functions returned as-is
  if (seen.has(value)) return seen.get(value);                     // circular references

  if (value instanceof Date) return new Date(value.getTime());
  if (value instanceof RegExp) return new RegExp(value.source, value.flags);

  if (value instanceof Map) {
    const m = new Map(); seen.set(value, m);
    value.forEach((v, k) => m.set(deepClone(k, seen), deepClone(v, seen)));
    return m;
  }
  if (value instanceof Set) {
    const s = new Set(); seen.set(value, s);
    value.forEach((v) => s.add(deepClone(v, seen)));
    return s;
  }
  if (ArrayBuffer.isView(value)) return value.slice ? value.slice() : new value.constructor(value);   // typed arrays
  if (value instanceof ArrayBuffer) return value.slice(0);

  // Arrays and plain/class objects: preserve prototype, include symbol keys and non-enumerable? (own enumerable only here)
  const copy = Array.isArray(value) ? [] : Object.create(Object.getPrototypeOf(value));
  seen.set(value, copy);                                           // register BEFORE recursing
  for (const key of Reflect.ownKeys(value)) {
    const desc = Object.getOwnPropertyDescriptor(value, key);
    if (!desc.enumerable) continue;
    if ('value' in desc) desc.value = deepClone(desc.value, seen);
    Object.defineProperty(copy, key, desc);                        // keeps getters/setters as-is
  }
  return copy;
}

// Test
const a = { n: 1, d: new Date(), arr: [1, { x: 2 }], m: new Map([[1, { y: 1 }]]) };
a.self = a;
const b = deepClone(a);
console.log(b.self === b, b.arr[1] !== a.arr[1], b.d !== a.d);   // true true true
```

**Discuss:** what `structuredClone` does vs this (functions throw in structuredClone; prototypes lost); recursion depth (stack overflow on deeply nested data → iterative with explicit stack); cost (prefer immutable updates with structural sharing); `WeakMap` for cycles.

---

## 8.4 Custom EventEmitter 🔥

```js
class EventEmitter {
  #listeners = new Map();                              // event → Array<{ fn, once }>

  on(event, fn) { return this.#add(event, fn, false); }
  once(event, fn) { return this.#add(event, fn, true); }
  prependListener(event, fn) { return this.#add(event, fn, false, true); }

  #add(event, fn, once, prepend = false) {
    if (typeof fn !== 'function') throw new TypeError('listener must be a function');
    const list = this.#listeners.get(event) ?? [];
    const entry = { fn, once };
    prepend ? list.unshift(entry) : list.push(entry);
    this.#listeners.set(event, list);
    return this;                                       // chainable
  }

  off(event, fn) {
    const list = this.#listeners.get(event);
    if (!list) return this;
    const idx = list.findIndex((e) => e.fn === fn);
    if (idx !== -1) list.splice(idx, 1);
    if (list.length === 0) this.#listeners.delete(event);
    return this;
  }

  emit(event, ...args) {
    const list = this.#listeners.get(event);
    if (!list || list.length === 0) {
      if (event === 'error') throw args[0] instanceof Error ? args[0] : new Error(`Unhandled error: ${args[0]}`);
      return false;
    }
    for (const entry of [...list]) {                   // iterate a COPY: listeners may add/remove during emit
      if (entry.once) this.off(event, entry.fn);       // remove BEFORE calling (prevents re-entrancy double-fire)
      entry.fn.apply(this, args);
    }
    return true;
  }

  listenerCount(event) { return this.#listeners.get(event)?.length ?? 0; }
  removeAllListeners(event) { event ? this.#listeners.delete(event) : this.#listeners.clear(); return this; }
}
```

**Discuss:** sync execution semantics, `'error'` special case, copy-on-iterate, `once` wrapper vs flag and `off(fn)` for once-listeners, max-listeners warning, memory leaks, async listeners.

---

## 8.5 LRU Cache 🔥

**Version 1: idiomatic JS using `Map` insertion order (O(1) get/set)**

```js
class LRUCache {
  #max; #map = new Map();
  constructor(max) { if (max <= 0) throw new RangeError('max must be > 0'); this.#max = max; }

  get(key) {
    if (!this.#map.has(key)) return undefined;
    const value = this.#map.get(key);
    this.#map.delete(key); this.#map.set(key, value);          // move to "most recent"
    return value;
  }
  set(key, value) {
    if (this.#map.has(key)) this.#map.delete(key);
    else if (this.#map.size >= this.#max) this.#map.delete(this.#map.keys().next().value);   // evict least recent (first key)
    this.#map.set(key, value);
    return this;
  }
  has(key) { return this.#map.has(key); }
  get size() { return this.#map.size; }
}
```

**Version 2: classic Doubly Linked List + HashMap (what interviewers often ask for)**

```js
class Node { constructor(key, value) { this.key = key; this.value = value; this.prev = this.next = null; } }

class LRUCacheDLL {
  constructor(capacity) {
    this.capacity = capacity; this.map = new Map();
    this.head = new Node(null, null); this.tail = new Node(null, null);   // sentinels remove edge cases
    this.head.next = this.tail; this.tail.prev = this.head;
  }
  #remove(n) { n.prev.next = n.next; n.next.prev = n.prev; }
  #addFront(n) { n.next = this.head.next; n.prev = this.head; this.head.next.prev = n; this.head.next = n; }

  get(key) {
    const n = this.map.get(key);
    if (!n) return -1;
    this.#remove(n); this.#addFront(n);
    return n.value;
  }
  put(key, value) {
    let n = this.map.get(key);
    if (n) { n.value = value; this.#remove(n); this.#addFront(n); return; }
    if (this.map.size === this.capacity) {
      const lru = this.tail.prev;
      this.#remove(lru); this.map.delete(lru.key);
    }
    n = new Node(key, value);
    this.map.set(key, n); this.#addFront(n);
  }
}
```

**Extensions interviewers ask:** **TTL** (store `expiresAt`, lazy expiry on `get` + periodic sweep), **async loader with single-flight** (cache the promise), **size-based eviction** (sum of weights), LFU vs LRU, thread-safety (n/a in single-threaded JS, but relevant across Worker Threads/processes → Redis), memory cap, metrics (hit ratio).

```js
// TTL + stampede-safe async loading (cache the in-flight promise)
class AsyncTTLCache {
  #store = new Map();
  constructor(ttlMs, loader) { this.ttlMs = ttlMs; this.loader = loader; }
  async get(key) {
    const hit = this.#store.get(key);
    if (hit && hit.expiresAt > Date.now()) return hit.promise;
    const promise = this.loader(key).catch((e) => { this.#store.delete(key); throw e; });  // don't cache failures
    this.#store.set(key, { promise, expiresAt: Date.now() + this.ttlMs });
    return promise;
  }
}
```

---

## 8.6 Concurrency Limiter and Controlled Concurrency 🔥

```js
// (a) Worker-pool style: process items with at most `limit` in flight; results keep input order
async function mapLimit(items, limit, fn, { signal } = {}) {
  const results = new Array(items.length);
  let next = 0;
  async function worker() {
    while (true) {
      signal?.throwIfAborted();
      const i = next++;                                   // safe: JS is single-threaded between awaits
      if (i >= items.length) return;
      results[i] = await fn(items[i], i);
    }
  }
  const workers = Array.from({ length: Math.min(limit, items.length) }, worker);
  await Promise.all(workers);                             // first rejection rejects (workers already running continue; use AbortSignal to stop)
  return results;
}

// (b) p-limit style: wrap any function call
function pLimit(concurrency) {
  if (!(concurrency >= 1)) throw new RangeError('concurrency must be >= 1');
  const queue = []; let active = 0;
  const next = () => {
    if (active >= concurrency || queue.length === 0) return;
    active++;
    const { fn, resolve, reject } = queue.shift();
    Promise.resolve().then(fn).then(resolve, reject).finally(() => { active--; next(); });   // `.then(fn)` converts sync throws into rejections
  };
  return (fn) => new Promise((resolve, reject) => { queue.push({ fn, resolve, reject }); next(); });
}

// Usage
const limit = pLimit(5);
const users = await Promise.all(ids.map((id) => limit(() => fetchUser(id))));   // all scheduled, max 5 run concurrently

// (c) Collect all outcomes (don't fail fast)
async function mapLimitSettled(items, limit, fn) {
  return mapLimit(items, limit, (item, i) => fn(item, i).then(
    (value) => ({ status: 'fulfilled', value }), (reason) => ({ status: 'rejected', reason })));
}

// (d) Batch-based (simpler but less efficient: slowest item in each batch stalls the batch)
async function inBatches(items, size, fn) {
  const out = [];
  for (let i = 0; i < items.length; i += size) out.push(...await Promise.all(items.slice(i, i + size).map(fn)));
  return out;
}
```

**Discuss:** why `Promise.all(items.map(...))` over 100k items is dangerous (socket/DB pool/memory exhaustion, rate limits); pool vs batch efficiency; error policy (fail-fast vs settle-all); cancellation; fairness; choosing the limit (downstream capacity, pool size, rate limit; not "as high as possible"); `p-limit`, `p-queue`, `async.queue`, `bottleneck` in production.

---

## 8.7 Retry with Exponential Backoff and Jitter 🔥

```js
const sleep = (ms, signal) => new Promise((resolve, reject) => {
  const t = setTimeout(resolve, ms);
  signal?.addEventListener('abort', () => { clearTimeout(t); reject(signal.reason); }, { once: true });
});

async function retry(fn, {
  retries = 5, baseDelayMs = 100, maxDelayMs = 10_000, factor = 2,
  jitter = 'full',                                     // 'full' | 'equal' | 'none'
  shouldRetry = (err) => true, onRetry, signal,
} = {}) {
  for (let attempt = 0; ; attempt++) {
    try {
      signal?.throwIfAborted();
      return await fn({ attempt, signal });
    } catch (err) {
      if (attempt >= retries || !shouldRetry(err, attempt)) throw err;
      const exp = Math.min(maxDelayMs, baseDelayMs * factor ** attempt);
      const delay = jitter === 'full' ? Math.random() * exp
                  : jitter === 'equal' ? exp / 2 + Math.random() * (exp / 2)
                  : exp;
      onRetry?.(err, attempt + 1, delay);
      await sleep(delay, signal);
    }
  }
}

// Usage: retry only transient failures, honor Retry-After
const data = await retry(async ({ signal }) => {
  const res = await fetch(url, { signal: AbortSignal.any([signal, AbortSignal.timeout(2000)]) });
  if (res.status === 429 || res.status >= 500) throw Object.assign(new Error(`HTTP ${res.status}`), { retryable: true, status: res.status });
  if (!res.ok) throw Object.assign(new Error(`HTTP ${res.status}`), { retryable: false });
  return res.json();
}, { retries: 4, shouldRetry: (e) => e.retryable ?? (e.name === 'TimeoutError' || ['ECONNRESET', 'ETIMEDOUT'].includes(e.code)) });
```

**Discuss:** **why jitter** (without it, clients retry in lockstep → thundering herd; "full jitter" gives best spread), only retry **idempotent** requests or use idempotency keys, cap total time with an overall deadline, retry budgets and avoiding retries at multiple layers, honoring `Retry-After`, metrics for retries, circuit breaker to stop retrying when the dependency is down.

---

## 8.8 Rate Limiter Implementations 🔥

### In-memory token bucket (single process)

```js
class TokenBucket {
  constructor({ capacity, refillPerSec }) {
    this.capacity = capacity; this.refillPerSec = refillPerSec;
    this.tokens = capacity; this.last = performance.now();
  }
  #refill() {
    const now = performance.now();
    this.tokens = Math.min(this.capacity, this.tokens + ((now - this.last) / 1000) * this.refillPerSec);
    this.last = now;
  }
  tryRemove(n = 1) {
    this.#refill();
    if (this.tokens >= n) { this.tokens -= n; return { allowed: true, remaining: Math.floor(this.tokens) }; }
    const retryAfterSec = (n - this.tokens) / this.refillPerSec;
    return { allowed: false, remaining: 0, retryAfterSec };
  }
}

// Per-key limiter middleware. NOTE: must evict idle keys or the Map grows forever (a memory leak)
const buckets = new Map();
function rateLimit({ capacity = 20, refillPerSec = 5, keyFn = (req) => req.ip } = {}) {
  setInterval(() => { for (const [k, b] of buckets) if (b.tokens >= b.capacity) buckets.delete(k); }, 60_000).unref();
  return (req, res, next) => {
    const key = keyFn(req);
    let b = buckets.get(key); if (!b) buckets.set(key, b = new TokenBucket({ capacity, refillPerSec }));
    const r = b.tryRemove();
    res.set('RateLimit-Remaining', String(r.remaining));
    if (r.allowed) return next();
    res.set('Retry-After', String(Math.ceil(r.retryAfterSec)));
    res.status(429).json({ error: 'RATE_LIMITED' });
  };
}
```

### Distributed token bucket on Redis (atomic via Lua)

```ts
const TOKEN_BUCKET_LUA = `
local key       = KEYS[1]
local capacity  = tonumber(ARGV[1])
local refill    = tonumber(ARGV[2])          -- tokens per second
local requested = tonumber(ARGV[3])
local t   = redis.call('TIME')
local now = t[1] * 1000 + math.floor(t[2] / 1000)       -- use Redis clock: avoids app-server clock skew
local d      = redis.call('HMGET', key, 'tokens', 'ts')
local tokens = tonumber(d[1]); if tokens == nil then tokens = capacity end
local ts     = tonumber(d[2]); if ts == nil then ts = now end
tokens = math.min(capacity, tokens + math.max(0, now - ts) / 1000 * refill)
local allowed = 0
if tokens >= requested then tokens = tokens - requested; allowed = 1 end
redis.call('HSET', key, 'tokens', tokens, 'ts', now)
redis.call('PEXPIRE', key, math.ceil(capacity / refill * 1000) * 2)
return { allowed, tostring(tokens) }
`;
const sha = await redis.script('LOAD', TOKEN_BUCKET_LUA);
export async function allow(key: string, capacity = 20, refillPerSec = 5) {
  const [allowed, tokens] = await redis.evalsha(sha as string, 1, `rl:${key}`, capacity, refillPerSec, 1) as [number, string];
  return { allowed: allowed === 1, remaining: Math.floor(Number(tokens)) };
}
```

### Sliding window log (accurate; memory ∝ limit) and fixed window (cheapest)

```ts
// Sliding window log with ZSET (atomic Lua)
const SLIDING_LUA = `
local key, window, limit = KEYS[1], tonumber(ARGV[1]), tonumber(ARGV[2])
local t = redis.call('TIME'); local now = t[1] * 1000 + math.floor(t[2] / 1000)
redis.call('ZREMRANGEBYSCORE', key, 0, now - window)
local count = redis.call('ZCARD', key)
if count < limit then
  redis.call('ZADD', key, now, ARGV[3]); redis.call('PEXPIRE', key, window)
  return { 1, limit - count - 1 }
end
return { 0, 0 }`;
// ARGV[3] = unique member (e.g. uuid) so concurrent requests in the same ms don't collide

// Fixed window: INCR + EXPIRE (atomic enough via pipeline; boundary-burst weakness)
async function fixedWindow(key: string, limit: number, windowSec: number) {
  const bucket = `${key}:${Math.floor(Date.now() / 1000 / windowSec)}`;
  const n = await redis.incr(bucket);
  if (n === 1) await redis.expire(bucket, windowSec);       // race: crash between INCR and EXPIRE leaves immortal key → use Lua/SET NX EX first
  return n <= limit;
}
```

**Discuss:** algorithm choice (see 4.6), **fail-open vs fail-closed** when Redis is down (usually fail-open with local fallback limiter), identifying clients behind proxies (`trust proxy`, `X-Forwarded-For` spoofing), multi-dimension limits (per IP + per user + per route), returning `429` + `Retry-After`, race conditions that Lua solves, hot-key cost, clock source.

---

## 8.9 Polyfills: map / filter / reduce / bind / call / new 🔥

```js
Array.prototype.myMap = function (cb, thisArg) {
  if (typeof cb !== 'function') throw new TypeError(`${cb} is not a function`);
  const O = Object(this), len = O.length >>> 0, out = new Array(len);
  for (let i = 0; i < len; i++) if (i in O) out[i] = cb.call(thisArg, O[i], i, O);   // `i in O` skips holes like native map
  return out;
};

Array.prototype.myFilter = function (cb, thisArg) {
  if (typeof cb !== 'function') throw new TypeError(`${cb} is not a function`);
  const O = Object(this), len = O.length >>> 0, out = [];
  for (let i = 0; i < len; i++) if (i in O && cb.call(thisArg, O[i], i, O)) out.push(O[i]);
  return out;
};

Array.prototype.myReduce = function (cb, ...init) {
  if (typeof cb !== 'function') throw new TypeError(`${cb} is not a function`);
  const O = Object(this), len = O.length >>> 0;
  let i = 0, acc;
  if (init.length) acc = init[0];                          // checks presence, not value (initial undefined is valid)
  else {
    while (i < len && !(i in O)) i++;
    if (i >= len) throw new TypeError('Reduce of empty array with no initial value');
    acc = O[i++];
  }
  for (; i < len; i++) if (i in O) acc = cb(acc, O[i], i, O);
  return acc;
};

// call / apply via temporarily attaching the function to the context
Function.prototype.myCall = function (ctx, ...args) {
  ctx = ctx == null ? globalThis : Object(ctx);
  const key = Symbol('fn');                                // Symbol avoids property collisions
  ctx[key] = this;
  try { return ctx[key](...args); } finally { delete ctx[key]; }
};
Function.prototype.myApply = function (ctx, args = []) { return this.myCall(ctx, ...args); };

// bind with partial application AND `new` support
Function.prototype.myBind = function (ctx, ...preset) {
  const target = this;
  if (typeof target !== 'function') throw new TypeError('Bind must be called on a function');
  function bound(...args) {
    // when invoked with `new`, `this` is an instance of bound → ignore ctx
    return target.apply(this instanceof bound ? this : ctx, [...preset, ...args]);
  }
  if (target.prototype) bound.prototype = Object.create(target.prototype);
  return bound;
};

// `new` operator
function myNew(Ctor, ...args) {
  const obj = Object.create(Ctor.prototype);
  const result = Ctor.apply(obj, args);
  return (result !== null && (typeof result === 'object' || typeof result === 'function')) ? result : obj;
}

// instanceof
function myInstanceOf(obj, Ctor) {
  if (obj === null || (typeof obj !== 'object' && typeof obj !== 'function')) return false;
  for (let p = Object.getPrototypeOf(obj); p; p = Object.getPrototypeOf(p)) if (p === Ctor.prototype) return true;
  return false;
}
```

---

## 8.10 Utility Functions Frequently Asked 🔥

```js
// memoize with custom key resolver, TTL-less, supports async (caches the promise; evicts on rejection)
function memoize(fn, resolver = (...a) => JSON.stringify(a)) {
  const cache = new Map();
  const memoized = function (...args) {
    const key = resolver(...args);
    if (cache.has(key)) return cache.get(key);
    const result = fn.apply(this, args);
    cache.set(key, result);
    if (result instanceof Promise) result.catch(() => cache.delete(key));
    return result;
  };
  memoized.cache = cache;
  return memoized;
}

const once = (fn) => { let called = false, value; return function (...a) { if (!called) { called = true; value = fn.apply(this, a); } return value; }; };

const promisify = (fn) => (...args) => new Promise((resolve, reject) =>
  fn(...args, (err, ...values) => (err ? reject(err) : resolve(values.length > 1 ? values : values[0]))));

// flatten (recursive / iterative / depth-limited)
const flatten = (arr, depth = Infinity) => depth < 1 ? arr.slice()
  : arr.reduce((acc, x) => Array.isArray(x) ? acc.push(...flatten(x, depth - 1)) && acc : (acc.push(x), acc), []);
function flattenIter(arr) {
  const stack = [...arr], out = [];
  while (stack.length) { const x = stack.pop(); Array.isArray(x) ? stack.push(...x) : out.push(x); }
  return out.reverse();
}

// groupBy
const groupBy = (arr, keyFn) => arr.reduce((acc, x) => { (acc[keyFn(x)] ??= []).push(x); return acc; }, Object.create(null));

// deepEqual (handles cycles via WeakMap-less simple version; add `seen` for cycles)
function deepEqual(a, b) {
  if (Object.is(a, b)) return true;
  if (typeof a !== 'object' || typeof b !== 'object' || a === null || b === null) return false;
  if (Object.getPrototypeOf(a) !== Object.getPrototypeOf(b)) return false;
  if (a instanceof Date) return a.getTime() === b.getTime();
  if (a instanceof Map || a instanceof Set) return a.size === b.size && deepEqual([...a], [...b]);
  const ka = Reflect.ownKeys(a), kb = Reflect.ownKeys(b);
  return ka.length === kb.length && ka.every((k) => Object.hasOwn(b, k) && deepEqual(a[k], b[k]));
}

// get / set by path ("a.b[0].c") — lodash-style, prototype-pollution-safe set
const toPath = (p) => p.replace(/\[(\w+)\]/g, '.$1').split('.').filter(Boolean);
const get = (obj, path, def) => toPath(path).reduce((o, k) => o?.[k], obj) ?? def;
function set(obj, path, value) {
  const keys = toPath(path);
  if (keys.some((k) => ['__proto__', 'constructor', 'prototype'].includes(k))) throw new Error('Unsafe path');
  keys.reduce((o, k, i) => (o[k] = i === keys.length - 1 ? value : (o[k] ?? (/^\d+$/.test(keys[i + 1]) ? [] : {}))), obj);
  return obj;
}

// pipe / compose / chunk / uniqBy / sleep
const chunk = (arr, n) => Array.from({ length: Math.ceil(arr.length / n) }, (_, i) => arr.slice(i * n, i * n + n));
const uniqBy = (arr, fn) => [...new Map(arr.map((x) => [fn(x), x])).values()];   // keeps LAST occurrence; iterate reversed to keep first
```

---

## 8.11 Process Large Files Using Streams 🔥

```js
import { createReadStream, createWriteStream } from 'node:fs';
import { createInterface } from 'node:readline';
import { pipeline } from 'node:stream/promises';
import { Transform } from 'node:stream';

// (1) Aggregate a multi-GB access log with constant memory
async function countStatusCodes(file) {
  const counts = new Map();
  const rl = createInterface({ input: createReadStream(file, { encoding: 'utf8' }), crlfDelay: Infinity });
  for await (const line of rl) {                          // one line at a time; backpressure automatic
    const status = line.split(' ')[8];
    counts.set(status, (counts.get(status) ?? 0) + 1);
  }
  return counts;
}

// (2) NDJSON → filter/transform → NDJSON, with backpressure and error propagation
const parseLines = new Transform({
  readableObjectMode: true,
  transform(chunk, _enc, cb) {
    this.buf = (this.buf ?? '') + chunk;
    const lines = this.buf.split('\n'); this.buf = lines.pop();
    try { for (const l of lines) if (l) this.push(JSON.parse(l)); cb(); } catch (e) { cb(e); }
  },
  flush(cb) { try { if (this.buf) this.push(JSON.parse(this.buf)); cb(); } catch (e) { cb(e); } },
});
const toNdjson = new Transform({
  writableObjectMode: true,
  transform(obj, _e, cb) { cb(null, JSON.stringify(obj) + '\n'); },
});
await pipeline(
  createReadStream('events.ndjson'),
  parseLines,
  async function* (source) { for await (const evt of source) if (evt.type === 'purchase') yield { ...evt, processedAt: Date.now() }; },
  toNdjson,
  createWriteStream('purchases.ndjson'),
);

// (3) Bulk-load into the DB in batches (bounded memory, backpressure through async iteration)
async function* batches(iterable, size) {
  let batch = [];
  for await (const item of iterable) { batch.push(item); if (batch.length >= size) { yield batch; batch = []; } }
  if (batch.length) yield batch;
}
for await (const batch of batches(rowStream, 1000)) await db.insertMany(batch);   // slow DB slows the reader automatically
```

**Discuss:** what happens if the consumer is slow (backpressure; `highWaterMark`), partial lines across chunks, error handling/cleanup (`pipeline`), file descriptor leaks, big-JSON-array files need a streaming parser (`stream-json`), compare with `readFile` memory cost, `COPY` for PG bulk load.

---

## 8.12 Find and Fix a Memory Leak (Exercise) 🚑

```js
// Symptom: RSS grows ~50MB/hour under steady load; heapUsed trends up after each GC
const requestLog = [];                                        // ❶ unbounded global array
const cache = {};                                             // ❷ unbounded object cache keyed by user input

app.get('/profile/:id', async (req, res) => {
  requestLog.push({ req, time: Date.now() });                 // retains req (and its socket/buffers)
  if (!cache[req.params.id]) cache[req.params.id] = await loadProfile(req.params.id);
  process.on('SIGUSR2', () => dump(req.params.id));           // ❸ listener added per request
  setInterval(() => refresh(req.params.id), 60_000);          // ❹ timer per request, never cleared
  res.json(cache[req.params.id]);
});
```

**Diagnosis:** `MaxListenersExceededWarning` (❸); heap snapshot comparison shows growth in `Array`, `IncomingMessage`, `Timeout`, and closures; retainers: `requestLog` → `req`; `cache` object keys; `Timeout` list. **Fixes:** remove ❶ (log metrics, not objects); replace ❷ with an LRU/TTL cache (or Redis); register process listeners **once** at startup; schedule refresh in one place (one timer, not per request) and `unref()`/clear on shutdown; validate `req.params.id` to avoid unbounded key space (attack surface).

---

## 8.13 Array, String, Object and Recursion Problems

```js
// Two Sum — O(n) time, O(n) space using a Map of value → index
const twoSum = (nums, target) => { const seen = new Map(); for (let i = 0; i < nums.length; i++) { const j = seen.get(target - nums[i]); if (j !== undefined) return [j, i]; seen.set(nums[i], i); } return []; };

// Group anagrams — O(n·k log k); alternative key: 26-count signature for O(n·k)
const groupAnagrams = (words) => Object.values(words.reduce((m, w) => { const k = [...w].sort().join(''); (m[k] ??= []).push(w); return m; }, {}));

// Valid parentheses — stack
function isValid(s) {
  const pairs = { ')': '(', ']': '[', '}': '{' }, st = [];
  for (const ch of s) { if (ch in pairs) { if (st.pop() !== pairs[ch]) return false; } else st.push(ch); }
  return st.length === 0;
}

// Longest substring without repeating characters — sliding window O(n)
function lengthOfLongestSubstring(s) {
  const last = new Map(); let start = 0, best = 0;
  for (let i = 0; i < s.length; i++) {
    if (last.has(s[i]) && last.get(s[i]) >= start) start = last.get(s[i]) + 1;
    last.set(s[i], i); best = Math.max(best, i - start + 1);
  }
  return best;
}

// Merge intervals — sort then sweep, O(n log n)
function mergeIntervals(iv) {
  const out = [];
  for (const cur of [...iv].sort((a, b) => a[0] - b[0])) {
    const last = out.at(-1);
    if (last && cur[0] <= last[1]) last[1] = Math.max(last[1], cur[1]); else out.push([...cur]);
  }
  return out;
}

// Top K frequent — bucket sort O(n)
function topKFrequent(nums, k) {
  const freq = new Map(); for (const n of nums) freq.set(n, (freq.get(n) ?? 0) + 1);
  const buckets = Array.from({ length: nums.length + 1 }, () => []);
  for (const [n, f] of freq) buckets[f].push(n);
  return buckets.flat().reverse().slice(0, k);
}

// Binary search — O(log n); beware overflow in other languages; `mid = lo + ((hi - lo) >> 1)`
function bsearch(a, x) { let lo = 0, hi = a.length - 1; while (lo <= hi) { const mid = lo + ((hi - lo) >> 1); if (a[mid] === x) return mid; a[mid] < x ? (lo = mid + 1) : (hi = mid - 1); } return -1; }

// Flatten nested object keys: { a: { b: 1 }, c: [1,2] } → { 'a.b': 1, 'c.0': 1, 'c.1': 2 }
function flattenObject(obj, prefix = '', out = {}) {
  for (const [k, v] of Object.entries(obj)) {
    const key = prefix ? `${prefix}.${k}` : k;
    v !== null && typeof v === 'object' ? flattenObject(v, key, out) : (out[key] = v);
  }
  return out;
}

// Permutations & subsets (backtracking)
function permutations(a) { if (a.length <= 1) return [a]; return a.flatMap((x, i) => permutations([...a.slice(0, i), ...a.slice(i + 1)]).map((p) => [x, ...p])); }
function subsets(a) { return a.reduce((acc, x) => acc.concat(acc.map((s) => [...s, x])), [[]]); }

// Fibonacci: naive O(2^n) → memoized O(n) → iterative O(1) space
const fib = memoize((n) => (n < 2 ? n : fib(n - 1) + fib(n - 2)));

// Find first non-repeating character, reverse words, palindrome (ignore non-alphanumerics)
const firstUnique = (s) => [...s].find((c) => s.indexOf(c) === s.lastIndexOf(c)) ?? null;
const reverseWords = (s) => s.trim().split(/\s+/).reverse().join(' ');
const isPalindrome = (s) => { const t = s.toLowerCase().replace(/[^a-z0-9]/g, ''); return t === [...t].reverse().join(''); };

// Sleep sort of tasks / async queue with sequential execution
const runSequentially = (tasks) => tasks.reduce((p, t) => p.then(async (acc) => [...acc, await t()]), Promise.resolve([]));
```

**What interviewers look for:** clarifying input constraints; complexity analysis (time **and** space); edge cases (empty, duplicates, negatives, Unicode, huge input); choosing the right data structure (`Map`/`Set` for O(1) lookup); avoiding mutation of inputs; test cases before declaring done.

---

## 8.14 Output-Prediction Questions 🧪

Try each before reading the answer.

```js
// 1
console.log(typeof typeof 1);                                   // "string"   (typeof 1 → "number"; typeof "number" → "string")

// 2
var a = 1; function f() { console.log(a); var a = 2; } f();     // undefined  (local var hoisted & shadows global)

// 3 (CommonJS)
const o = { a: 1, get b() { return this.a + 1; }, c: () => this.a };
console.log(o.b, o.c());                                        // 2 undefined  (arrow's this = module.exports = {})

// 4
console.log([1, 2, 3].map(parseInt));                           // [1, NaN, NaN]  parseInt('2',1) NaN; parseInt('3',2) NaN

// 5
setTimeout(() => console.log('t'), 0);
Promise.resolve().then(() => console.log('p'));
console.log('s');                                               // s p t

// 6
let x = 1; (function () { console.log(x); let x = 2; })();      // ReferenceError (TDZ; inner x shadows)

// 7
function Foo() { this.a = 1; return { b: 2 }; }
console.log(new Foo());                                         // { b: 2 }  (returned object overrides `this`)

// 8
console.log(0.1 + 0.2 == 0.3, 0.5 + 0.25 === 0.75);             // false true  (binary fractions)

// 9
async function a1() { console.log(1); await a2(); console.log(2); }
async function a2() { console.log(3); }
console.log(4); setTimeout(() => console.log(5), 0); a1();
new Promise((r) => { console.log(6); r(); }).then(() => console.log(7));
console.log(8);                                                 // 4 1 3 6 8 2 7 5

// 10
console.log([] + [], [] + {}, 1 + '2' - 1);                     // "" "[object Object]" 11

// 11
const k1 = { x: 1 }, k2 = { y: 2 }, m = {};
m[k1] = 'a'; m[k2] = 'b';
console.log(Object.keys(m), m[k1]);                             // ['[object Object]'] 'b'  (keys coerce to string; use Map)

// 12
console.log(Number(''), Number(' 12 '), Number('12px'), +[], +{}, +null, +undefined);   // 0 12 NaN 0 NaN 0 NaN

// 13
function g() { try { return 'try'; } finally { console.log('finally'); } }
console.log(g());                                               // finally, then try

// 14
Promise.reject(new Error('x')).catch(() => console.log('caught')).then(() => console.log('then'));   // caught, then (catch recovers)

// 15
const fns = [];
for (var i = 0; i < 3; i++) fns.push(() => i);
console.log(fns.map((f) => f()));                               // [3, 3, 3]  (one shared `var i`; with `let` → [0, 1, 2])
```

```js
// 16 — Node event loop ordering (CommonJS)
const fs = require('node:fs');
fs.readFile(__filename, () => {
  setTimeout(() => console.log('timeout'), 0);
  setImmediate(() => console.log('immediate'));
  process.nextTick(() => console.log('tick'));
  Promise.resolve().then(() => console.log('promise'));
});
// tick, promise, immediate, timeout
```

### 🚑 Debugging questions

**D1. Lost update**

```js
let balance = 100;
async function withdraw(n) { const b = balance; await audit(); balance = b - n; }   // read → await → write
await Promise.all([withdraw(10), withdraw(20)]);                                    // balance = 80 or 90, not 70
```

_Fix:_ never hold read-modify-write state across an `await` in shared memory; make the update atomic (`balance -= n` synchronously), serialize with a mutex/queue, or push to the DB (`UPDATE ... SET balance = balance - $1 WHERE ...`) with proper constraints.

**D2. Silent failures**

```js
emitter.on('data', async (d) => { await save(d); });        // rejection is unhandled → process may crash
```

_Fix:_ `try/catch` inside the listener, `new EventEmitter({ captureRejections: true })`, or use a queue.

**D3. API slow only under load**

```js
app.get('/report', async (req, res) => {
  const rows = await db.all();                               // 200k rows
  res.json(rows.map(transform).sort(byDate));                // sync CPU + giant JSON.stringify blocks event loop
});
```

_Fix:_ paginate/stream (NDJSON), push sort/aggregate into SQL, precompute, move heavy work to a worker/job, add timeouts and limits.

**D4. Hanging requests**

```js
app.use(async (req, res, next) => { const user = await getUser(req); if (!user) res.status(401).send(); next(); });
// Bug: missing `return` → next() runs after response was sent → "Cannot set headers after they are sent"
```

---
