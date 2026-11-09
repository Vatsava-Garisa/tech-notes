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
