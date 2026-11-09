# Chapter 1 — JavaScript: Core to Advanced

## 1.1 Execution Context, Call Stack, Scope, Lexical Environment

### 🔥 Q1. What is an execution context, and what happens when JavaScript runs your code?

**Answer** An _execution context_ (EC) is the internal record the engine creates to evaluate a piece of code. There are three kinds: **global**, **function**, and **eval** (module code gets its own module context). Each EC has two phases: a **creation phase** (bindings are set up, `this` is determined, hoisting occurs) and an **execution phase** (code runs line by line). ECs are pushed onto the **call stack** when entered and popped when they finish.

**How It Works** Per the spec, every EC holds (simplified):

|Component|Purpose|
|---|---|
|**LexicalEnvironment**|Resolves `let`, `const`, `class`, function declarations in the current block/function scope|
|**VariableEnvironment**|Holds `var` bindings (function-scoped)|
|**ThisBinding**|Value of `this`|
|**Outer reference** (inside each environment)|Pointer to the parent environment, which forms the **scope chain**|

A **Lexical Environment** = _Environment Record_ (the actual name→value map) + _reference to outer Lexical Environment_. Scope is **lexical (static)**: the outer reference is decided by where a function is _written_, not where it is _called_. That is exactly why closures work.

```mermaid
flowchart TB
    subgraph Stack["Call Stack (top = currently running)"]
        direction TB
        C["c() Function EC"]
        B["b() Function EC"]
        A["a() Function EC"]
        G["Global EC"]
    end
    C --> B --> A --> G
```

**Code Example**

```js
const appName = 'billing';          // Global lexical env

function outer() {
  const tenant = 'acme';            // outer's env
  function inner() {
    const user = 'rahul';           // inner's env
    // Identifier resolution walks: inner -> outer -> global
    console.log(appName, tenant, user);
  }
  inner();
}
outer();
```

**Follow-up Questions**

- What is the difference between _scope_ and _context_? (Scope = where identifiers are visible; context = value of `this`.)
- What causes a "Maximum call stack size exceeded" error, and how do you avoid it? (Unbounded recursion; use iteration, trampolines or explicit stacks. JS engines do not guarantee tail-call optimization; only Safari implements it.)
- What is block scope, and how do `let`/`const` create separate environments per loop iteration?

**Senior-Level Perspective**

- Stack depth is limited by memory (~10k frames typically in V8, depends on frame size). Deep recursive JSON/tree traversal over untrusted input is a DoS vector. Use iterative algorithms and depth limits.
- Scope chain lookups are optimized by the engine (it resolves most to fixed slots at compile time), so "avoid deep scope chains for performance" is mostly a myth today.

---

## 1.2 Hoisting, Temporal Dead Zone, Closures

### 🔥 Q2. Explain hoisting and the Temporal Dead Zone.

**Answer** Hoisting is a consequence of the creation phase: declarations are registered in the environment _before_ execution. It does **not** move code.

|Declaration|Hoisted?|Initialized at hoist time?|Access before declaration|
|---|---|---|---|
|`var`|Yes|`undefined`|`undefined`|
|`let` / `const`|Yes (binding created)|**No** (uninitialized)|`ReferenceError` (TDZ)|
|`function f(){}`|Yes|**Yes, fully** (function object)|Works|
|`class C {}`|Yes (binding)|No|`ReferenceError` (TDZ)|
|function expression (`const f = function(){}`)|Follows the variable rule|||
|`import`|Hoisted; whole module graph is linked first|||

The **TDZ** is the time between entering the scope and executing the declaration line, during which the binding exists but is uninitialized.

**Code Example & Output Prediction** 🧪

```js
console.log(a);          // undefined
var a = 1;

console.log(typeof b);   // ReferenceError! (typeof is not safe in TDZ)
let b = 2;

hello();                 // "hi"  (declaration fully hoisted)
function hello() { console.log('hi'); }

sayBye();                // TypeError: sayBye is not a function
var sayBye = function () {};   // var hoisted as undefined; call fails
```

```js
let x = 'outer';
{
  console.log(x);  // ReferenceError — inner x shadows and is in TDZ
  let x = 'inner';
}
```

**Follow-up Questions**

- Why was TDZ introduced? (To catch use-before-define bugs and make `const` semantically sound.)
- Does a default parameter have a TDZ? (Yes: `function f(a = b, b = 1){}` throws on `f()`.)

### 🔥 Q3. What is a closure? Give real-world uses and pitfalls.

**Answer** A closure is a function bundled with a reference to the **lexical environment in which it was created**. The function keeps access to variables from outer scopes even after the outer function has returned.

**How It Works** When `inner` is created, its internal `[[Environment]]` slot points to the lexical environment of `outer`. Because that environment is still referenced, GC cannot free it. Engines optimize this: V8 only keeps variables that inner functions actually reference in a heap-allocated "context" object.

**Code Example**

```js
// 1) Encapsulation / private state
function createCounter() {
  let count = 0;                       // private
  return {
    inc: () => ++count,
    get value() { return count; },
  };
}

// 2) Memoization with a private cache
function memoize(fn) {
  const cache = new Map();
  return (...args) => {
    const key = JSON.stringify(args);
    if (cache.has(key)) return cache.get(key);
    const result = fn(...args);
    cache.set(key, result);
    return result;
  };
}

// 3) Configured factory — production flavour
function createRetryingFetcher({ retries, baseDelayMs }) {
  return async function fetcher(url) {
    for (let attempt = 0; ; attempt++) {
      try {
        const res = await fetch(url);
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      } catch (err) {
        if (attempt >= retries) throw err;
        await new Promise(r => setTimeout(r, baseDelayMs * 2 ** attempt));
      }
    }
  };
}
```

**The classic loop pitfall** 🧪

```js
for (var i = 0; i < 3; i++) setTimeout(() => console.log(i));       // 3 3 3
for (let i = 0; i < 3; i++) setTimeout(() => console.log(i));       // 0 1 2
```

`var` has one binding shared by all callbacks. `let` creates a **fresh binding per iteration** (the spec copies the environment each iteration).

**Real-World Use Case** Middleware factories (`rateLimit({ max: 100 })` returns a closure over config), dependency injection by partial application, per-request loggers (`const log = logger.child({ requestId })`), module pattern before ES modules.

**Follow-up Questions**

- How can closures cause memory leaks? (A long-lived closure—e.g. an event listener or a cache entry—captures a large object that you no longer need. Fix: null out references, use `WeakMap`/`WeakRef`, remove listeners.)
- Closures vs classes for encapsulation? (Closures give true privacy; classes give prototype-shared methods = lower memory per instance. ES2022 `#private` fields give privacy in classes.)

**Senior-Level Perspective**

- V8 allocates a single shared context per scope; if _any_ closure in that scope references a big variable, _all_ closures from that scope keep it alive. This is a known source of subtle leaks.

---

## 1.3 `this`, `call`, `apply`, `bind`, Arrow Functions

### 🔥 Q4. How is `this` determined?

**Answer** `this` is determined by **how a function is called**, not where it's defined, except in arrow functions, where it's lexically captured. Priority order:

1. **`new` binding**: `new Foo()` → `this` is the newly created object.
2. **Explicit binding**: `call/apply/bind` → the object you passed.
3. **Implicit binding**: `obj.method()` → `obj` (the object left of the dot at call time).
4. **Default binding**: plain call `fn()` → `undefined` in strict mode / modules / classes; `globalThis` in sloppy mode.
5. **Arrow function**: no own `this`; uses the enclosing scope's `this`; cannot be rebound with `call/bind` and cannot be used with `new`.

**Code Example & Output Prediction** 🧪

```js
const user = {
  name: 'Asha',
  regular() { return this?.name; },
  arrow: () => this?.name,           // `this` is module/global scope here
  delayed() { setTimeout(function () { console.log(this?.name); }, 0); },
  delayedArrow() { setTimeout(() => console.log(this.name), 0); },
};

user.regular();        // 'Asha'
user.arrow();          // undefined  (arrow captures module `this`; {} in CJS, undefined in ESM)
user.delayed();        // undefined in browser sloppy -> window.name (''); in Node: Timeout object's name -> undefined
user.delayedArrow();   // 'Asha'

const fn = user.regular;
fn();                  // undefined — lost implicit binding!
```

**Fixing "lost this"** (the #1 real-world `this` bug):

```js
class UserService {
  constructor(repo) { this.repo = repo; }
  async getAll() { return this.repo.findAll(); }
}

const svc = new UserService(repo);
app.get('/users', svc.getAll);                   // BUG: `this` is undefined
app.get('/users', svc.getAll.bind(svc));         // fix 1: bind
app.get('/users', (req, res) => svc.getAll());   // fix 2: wrapper
// fix 3: class field arrow (per-instance function; costs memory, hurts prototype sharing/mocking)
// getAll = async () => this.repo.findAll();
```

### 🔥 Q5. Difference between `call`, `apply`, `bind`?

|Method|Invokes immediately?|Args|Returns|
|---|---|---|---|
|`fn.call(ctx, a, b)`|Yes|comma-separated|result|
|`fn.apply(ctx, [a, b])`|Yes|array|result|
|`fn.bind(ctx, a)`|**No**|partially applied|**new bound function**|

```js
function greet(greeting, punct) { return `${greeting}, ${this.name}${punct}`; }
greet.call({ name: 'Li' }, 'Hello', '!');
greet.apply({ name: 'Li' }, ['Hello', '!']);
const hi = greet.bind({ name: 'Li' }, 'Hi');
hi('?');                         // "Hi, Li?"
```

**Senior-Level Perspective**

- `bind` creates a _new_ function each time; a bound function's `this` cannot be overridden by later `call`, only `new` can override it.
- Arrow functions are not a drop-in replacement: no `arguments`, no `new.target`, no `prototype`, can't be generators, and they make stack traces/mocking harder when used as class fields.
- Implementation of `bind` polyfill is in Chapter 8.

---

## 1.4 Prototypes, Prototypal Inheritance, Classes

### 🔥 Q6. Explain the prototype chain.

**Answer** Every object has an internal `[[Prototype]]` link (exposed via `Object.getPrototypeOf(obj)`; legacy `__proto__`). Property lookup walks this chain until found or `null` is reached. Functions additionally have a `.prototype` property: the object that becomes `[[Prototype]]` of instances created with `new`.

**How It Works: what `new Foo(args)` does**

1. Creates an empty object `o`.
2. Sets `o.[[Prototype]] = Foo.prototype`.
3. Calls `Foo` with `this = o`.
4. If `Foo` returns an object, that is the result; otherwise returns `o`.

```mermaid
flowchart LR
    inst["instance {name:'x'}"] -->|"[[Prototype]]"| P["Foo.prototype { greet() }"]
    P -->|"[[Prototype]]"| OP["Object.prototype { toString, hasOwnProperty ... }"]
    OP -->|"[[Prototype]]"| N[null]
```

```js
function Animal(name) { this.name = name; }
Animal.prototype.speak = function () { return `${this.name} makes a noise`; };

function Dog(name) { Animal.call(this, name); }
Dog.prototype = Object.create(Animal.prototype);
Dog.prototype.constructor = Dog;
Dog.prototype.speak = function () { return `${this.name} barks`; };

// Equivalent modern syntax (sugar over the same mechanism)
class Animal2 {
  #secret = 42;                              // truly private
  static registry = new Map();               // static field
  constructor(name) { this.name = name; }
  speak() { return `${this.name} makes a noise`; }
}
class Dog2 extends Animal2 {
  speak() { return `${super.speak()} — woof`; }
}
```

**Common Misconceptions**

- `class` is **not** a new inheritance model; it is syntax over prototypes (with differences: not hoisted usable, always strict, non-callable without `new`, methods non-enumerable).
- `obj.hasOwnProperty` can be shadowed/null-prototype objects lack it → use `Object.hasOwn(obj, key)`.
- Assigning to an inherited property creates an _own_ property (shadowing); it does not modify the prototype. Mutating a shared **object** on the prototype (`Foo.prototype.items = []`) is shared across all instances. Classic bug.

**Follow-up Questions**

- `Object.create(null)` use case? (Safe dictionaries: no prototype pollution via `__proto__`/`constructor`.)
- What is **prototype pollution**? (Attacker-controlled keys like `__proto__` in a merge/set function modify `Object.prototype` affecting the whole process. Mitigate with key blocking, `Object.create(null)`, `Map`, schema validation, `--disable-proto=delete`, freezing prototypes.)
- Composition vs inheritance? (Prefer composition; deep hierarchies make coupling and testing harder. Mixins and decorators are alternatives.)
- Difference between `instanceof` and checking `constructor`? (`instanceof` walks the chain, checks `Foo.prototype`; can be customized by `Symbol.hasInstance`; fails across realms/iframes/vm contexts.)

**Senior-Level Perspective**

- Methods on prototype are shared (memory-efficient); arrow-function class fields are per instance (more memory, faster `this` binding, harder to spy).
- Changing an object's prototype after creation (`Object.setPrototypeOf`) deoptimizes code in V8. Avoid.

---

## 1.5 Event Loop, Microtasks and Macrotasks

### 🔥 Q7. Explain the event loop.

**Answer** JavaScript runs on a single thread with a **call stack**. Asynchronous operations (timers, I/O, network) are handled by the host (browser Web APIs or Node's libuv) and, when ready, their callbacks are queued. The **event loop** takes the next task only when the call stack is empty. After each task, **all microtasks** are drained before the next macrotask.

|Queue|Examples|Priority|
|---|---|---|
|**Call stack**|currently running sync code|runs to completion|
|**Microtask queue**|`Promise.then/catch/finally`, `await` continuations, `queueMicrotask`, `MutationObserver`|Drained fully after the current task _and_ after each callback|
|**Macrotask (task) queues**|`setTimeout`, `setInterval`, I/O callbacks, `setImmediate` (Node), UI events, `MessageChannel`|One per loop iteration (browser) / per phase (Node)|
|**Node only:** `process.nextTick` queue||Runs _before_ promise microtasks|

```mermaid
flowchart TD
    A[Run script / current task to completion] --> B{Microtasks pending?}
    B -- yes --> C[Run ALL microtasks<br/>including newly queued ones] --> B
    B -- no --> D[Render in browser / next phase in Node]
    D --> E[Pick next macrotask] --> A
```

**Output Prediction** 🧪 _(most-asked JS interview question)_

```js
console.log('1');
setTimeout(() => console.log('2'), 0);
Promise.resolve().then(() => console.log('3'));
process.nextTick(() => console.log('4'));    // Node only
(async () => {
  console.log('5');
  await null;
  console.log('6');
})();
queueMicrotask(() => console.log('7'));
console.log('8');
```

Output (Node): `1 5 8 4 3 6 7 2`

Reasoning:

- Sync: `1`, `5` (async function runs synchronously until first `await`), `8`.
- `nextTick` queue first → `4`.
- Promise microtasks in FIFO order of enqueue: `.then` → `3`, `await` continuation → `6`, `queueMicrotask` → `7`.
- Then macrotask `setTimeout` → `2`.

> ⚠️ **Gotcha:** this order is for a **CommonJS** entry file. In an **ES module** the top-level code itself runs inside a promise job, so the microtask queue drains _before_ the `nextTick` queue and you would see `3 6 7 4` instead of `4 3 6 7`. Mentioning this in an interview signals real depth.

**Starvation** Recursive microtasks (or `nextTick`) never let the loop proceed to I/O or timers:

```js
function loop() { Promise.resolve().then(loop); }  // I/O callbacks and timers never run
```

**Follow-up Questions**

- Is `setTimeout(fn, 0)` really 0 ms? (No: minimum ~1 ms in Node, ≥4 ms nested clamp in browsers, and it fires only when the stack is clear and the timers phase is reached.)
- Why does a CPU-heavy loop make your HTTP server unresponsive? (The thread is busy, so no callbacks run; health-checks time out.)
- How do you keep the loop responsive in long computations? (Chunk work with `setImmediate`, offload to Worker Threads, move to a job queue.)

**Senior-Level Perspective** Know the difference between **concurrency** (interleaving tasks on one thread via the loop) and **parallelism** (Workers, multiple processes). Node gives you concurrent I/O, not parallel JS execution unless you opt in. Detailed Node phases are in Chapter 3.

---

## 1.6 Promises, Chaining, async/await, Error Handling

### 🔥 Q8. How do Promises work, and what does chaining really do?

**Answer** A Promise is an object representing the eventual result of an async operation, with states **pending → fulfilled | rejected** (settled states are final, a promise settles at most once). `.then(onFulfilled, onRejected)` always returns a **new promise**, whose state depends on what the handler returns or throws:

|Handler outcome|Derived promise|
|---|---|
|returns a value|fulfilled with that value|
|returns a promise/thenable|adopts its state (flattening)|
|throws|rejected with the error|
|no handler for that state|passes through the value/error unchanged|

Handlers are always invoked **asynchronously** as microtasks (even if the promise is already resolved), guaranteeing consistent ordering.

```js
fetchUser(1)
  .then(user => fetchOrders(user.id))      // returns promise → flattened
  .then(orders => orders.filter(o => o.paid))
  .catch(err => { logger.error(err); return []; }) // recovers: chain continues fulfilled
  .finally(() => metrics.increment('done'));       // no arg, passes value through, can't change it unless it throws
```

**Combinators** 🔥

|Method|Resolves when|Rejects when|Use case|
|---|---|---|---|
|`Promise.all`|all fulfill → array|**first** rejection (fail-fast)|Independent calls that must all succeed|
|`Promise.allSettled`|all settle → `{status, value/reason}[]`|never|Batch ops; report partial failures|
|`Promise.race`|first settles (fulfill _or_ reject)|first settles|Timeouts|
|`Promise.any`|first **fulfills**|all reject → `AggregateError`|Hedged requests, mirrors/fallback|

Note: `Promise.all` does **not cancel** the other operations when one rejects; they keep running. Use `AbortController` for cancellation.

### 🔥 Q9. `async/await`: how does it work, and what are the common mistakes?

**Answer** `async` functions return a promise. `await x` suspends the function (it is compiled into a state machine/generator-like coroutine), schedules the continuation as a microtask when `x` settles, and lets the event loop run other work. It is syntax over promises, not threads.

**Common mistakes**

```js
// ❌ 1. Sequential when parallel is possible
const user = await getUser(id);
const orders = await getOrders(id);              // waits unnecessarily
// ✅
const [user2, orders2] = await Promise.all([getUser(id), getOrders(id)]);

// ❌ 2. forEach does not await
items.forEach(async (item) => { await save(item); });   // fire-and-forget, errors unhandled
// ✅ sequential
for (const item of items) await save(item);
// ✅ parallel (unbounded; careful with 10k items)
await Promise.all(items.map(save));
// ✅ bounded concurrency → Chapter 8 concurrency limiter

// ❌ 3. try/catch without return await — error escapes the try block
async function bad() {
  try { return fetchData(); }            // rejection NOT caught here
  catch (e) { handle(e); }
}
async function good() {
  try { return await fetchData(); }      // caught
  catch (e) { handle(e); }
}

// ❌ 4. Creating a promise inside a promise (explicit construction antipattern)
function getData() {
  return new Promise(async (resolve, reject) => {   // async executor swallows errors
    resolve(await fetchData());
  });
}
```

**Error handling patterns**

```js
// Wrap async route handlers (Express 4 doesn't catch async errors; Express 5 does)
const asyncHandler = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

// Timeouts with AbortSignal (Node 17.3+/18+)
const res = await fetch(url, { signal: AbortSignal.timeout(3000) });

// Go-style tuple to avoid nested try/catch
async function to(promise) {
  try { return [null, await promise]; } catch (e) { return [e, null]; }
}
```

**Output Prediction** 🧪

```js
async function a() { console.log('a1'); await b(); console.log('a2'); }
async function b() { console.log('b'); }
console.log('start');
a();
Promise.resolve().then(() => console.log('p'));
console.log('end');
// start, a1, b, end, a2, p
```

`await b()` – `b()` returns an already-resolved native promise; the continuation `a2` is queued as a microtask _before_ `p` was queued (since `a()` ran first). Modern V8 takes **1 microtask tick** for `await` on a native promise (older engines took 3), which is why `a2` precedes `p`.

```js
async function f() { return Promise.resolve('x'); }   // returning a promise from async fn costs extra ticks
f().then(() => console.log('f'));
Promise.resolve().then(() => console.log('1')).then(() => console.log('2')).then(() => console.log('3'));
// 1, 2, f, 3   (the extra ticks for promise-flattening in async return)
```

**Follow-up Questions**

- What happens with an unhandled rejection in Node? (Since Node 15, default mode `throw`: it raises an `uncaughtException`, which terminates the process unless handled. Always handle or add a global `unhandledRejection` handler that logs and shuts down.)
- Promise vs callback vs observable? (Promise is one value, eager, not cancellable; observable is multi-value, lazy, cancellable.)
- How do you implement a timeout for a promise that does not accept an abort signal? (`Promise.race` with a timer: but the underlying work still continues; mention that.)
- `Promise.withResolvers()` (Node 22+): returns `{ promise, resolve, reject }`, handy for deferred patterns.

**Senior-Level Perspective**

- **Unbounded `Promise.all`** on large inputs is a classic production incident (socket exhaustion, DB pool exhaustion, memory). Always limit concurrency.
- Always attach `.catch`/`await` in the same tick if possible; a promise rejected with no handler attached by the end of the microtask drain triggers `unhandledRejection`.
- Don't mix `await` in hot loops where batch APIs (`WHERE id IN (...)`) exist: N+1 async calls.
- Cancellation is cooperative: pass `AbortSignal` all the way down (fetch, streams, `timers/promises`, DB drivers that support it).

---

## 1.7 Memory Management, Garbage Collection, Memory Leaks

### 🔥 Q10. How does garbage collection work in V8?

**Answer** JS memory is managed automatically via **reachability**: an object is garbage when it cannot be reached from any **root** (global object, active stack frames, registers, handles). V8 uses a **generational, mostly-concurrent** collector (Orinoco).

**How It Works**

|Space|Contents|Algorithm|Cost|
|---|---|---|---|
|**Young generation** (new space, ~1–16 MB semi-spaces)|newly allocated objects|**Scavenge** (copying, Cheney-style): live objects copied from _from-space_ to _to-space_; survivors of two scavenges promoted|Very fast, frequent, short pauses|
|**Old generation**|long-lived objects|**Mark-Sweep-Compact** with incremental marking, concurrent marking, lazy/concurrent sweeping|Larger, less frequent; mostly off the main thread|
|Large object space, code space, map space|big arrays/buffers, JIT code, hidden classes|||

Reference counting is **not** used, so circular references are collected fine.

```mermaid
flowchart LR
    A[new Object] --> Y[Young gen: From-space]
    Y -- "Scavenge: live survives" --> T[To-space]
    T -- "survived twice" --> O[Old generation]
    O -- "Mark → Sweep → (Compact)" --> O
```

**Important Node facts**

- Default old-space limit depends on Node version and system memory (roughly up to 2–4 GB on 64-bit; newer versions size it relative to available memory/cgroup limits). Set explicitly in containers: `node --max-old-space-size=1536` (MB) and keep it **below** the container limit (leave headroom for off-heap: Buffers, native modules, stack).
- `Buffer` memory is **off-heap** (external); watch `process.memoryUsage()`: `rss`, `heapTotal`, `heapUsed`, `external`, `arrayBuffers`.

### 🔥 Q11. What are the common causes of memory leaks in Node.js and how do you find them?

**Answer** A leak is memory that remains _reachable_ but is no longer _useful_. Typical causes:

|Cause|Example|Fix|
|---|---|---|
|Unbounded in-process cache/Map|`const cache = {}` keyed by userId forever|LRU with max size/TTL, or Redis|
|Event listeners never removed|`emitter.on()` in each request|`once`, `off`, `AbortSignal`, check `MaxListenersExceededWarning`|
|Timers never cleared|`setInterval` referencing big objects|`clearInterval`, `unref()`|
|Closures capturing large objects|callback keeps `req`/payload|restructure, null references|
|Global variables / singletons accumulating|request-scoped data pushed to a module array|request-scoped storage|
|Unconsumed streams / unresolved promises|pending promises hold their closures|ensure streams are consumed/destroyed|
|Large string slices / concatenation retention|sliced strings retaining parent (older V8)|copy if long-lived|
|Native/addon leaks, Buffer pooling|`Buffer.allocUnsafe` slices kept|`Buffer.from(slice)` copies|

```js
// Leaky: unbounded Map + listener per request
const sessions = new Map();
app.use((req, res, next) => {
  sessions.set(req.id, { req, res, start: Date.now() });   // ❌ never deleted, holds req/res (and their buffers)
  eventBus.on('config', () => reload(req));                // ❌ listener added per request
  next();
});

// Fixed
res.on('close', () => sessions.delete(req.id));
const onConfig = () => reload(req);
eventBus.on('config', onConfig);
res.on('close', () => eventBus.off('config', onConfig));
```

**Finding a leak: step-by-step process**

1. Confirm: graph `process.memoryUsage().heapUsed` over time; sawtooth that trends upward after GC = leak. If `rss` grows but `heapUsed` is flat → native/Buffer/fragmentation issue.
2. Reproduce with load (`autocannon`, `k6`).
3. Take **heap snapshots** (`node --inspect` → Chrome DevTools Memory tab, `v8.writeHeapSnapshot()`, or `--heapsnapshot-signal=SIGUSR2`). Take 3: baseline, after load, after more load.
4. Use **Comparison view** between snapshots; sort by _Delta_ / _Retained Size_; inspect **retainers** chain to the GC root.
5. Alternative: **allocation sampling/timeline** (`--heap-prof`), `clinic heapprofiler`.
6. Fix, redeploy, re-verify.

> ⚠️ Taking a heap snapshot in production **pauses the process** and temporarily needs ~2× heap memory. Do it on one instance drained from the load balancer.

**Follow-up Questions**

- `WeakMap` vs `Map` for metadata caches? (WeakMap keys don't prevent GC; not iterable; keys must be objects/non-registered symbols.)
- What are `WeakRef` and `FinalizationRegistry`? (Non-deterministic; don't rely on them for correctness; use for optional caches only.)
- Why might memory usage not decrease after GC? (V8 may keep heap pages for reuse; RSS reflects OS-level retention. Fragmentation.)

---

## 1.8 Shallow Copy vs Deep Copy

### 🔥 Q12. Shallow vs deep copy: what are the options and their limitations?

**Answer** A **shallow copy** duplicates the top level; nested objects remain shared references. A **deep copy** recursively duplicates everything.

|Technique|Depth|Preserves|Fails/Loses|
|---|---|---|---|
|`{...obj}`, `Object.assign({}, obj)`, `arr.slice()`, `[...arr]`|shallow|own enumerable props|nested refs shared|
|`JSON.parse(JSON.stringify(x))`|deep|plain data|`Date`→string, `undefined`/functions/symbols dropped, `NaN`/`Infinity`→`null`, `Map/Set`→`{}`, `BigInt` throws, circular refs throw|
|`structuredClone(x)` (Node 17+)|deep|`Date`, `Map`, `Set`, `RegExp`, typed arrays, circular refs, errors|**functions throw** `DataCloneError`, class prototypes lost (becomes plain object), getters evaluated, non-enumerable & symbol keys dropped|
|`lodash.cloneDeep`|deep|many types, circular refs, optionally prototypes|slower, dependency|
|Custom recursive|deep|whatever you implement|edge cases (see Chapter 8)|

```js
const original = { name: 'x', tags: ['a'], meta: { at: new Date() } };
const shallow = { ...original };
shallow.tags.push('b');
console.log(original.tags);       // ['a','b']  ← shared!

const deep = structuredClone(original);
deep.tags.push('c');
console.log(original.tags);       // ['a','b']  unaffected
```

**Real-World Use Case** Redux/immer-style updates, cloning config before mutation, test fixtures, avoiding accidental mutation of cached objects (a very common bug: mutating an object returned from an in-memory cache).

**Senior-Level Perspective**

- Deep copy is expensive. Prefer **immutable updates with structural sharing** (copy only the path that changes) or libraries like Immer.
- `structuredClone` is also how data crosses `postMessage`/Worker boundaries: that's the same algorithm (with `transfer` for `ArrayBuffer`s to avoid copying).

---

## 1.9 Equality, Type Coercion, Type Conversion

### 🔥 Q13. `==` vs `===` vs `Object.is`; how does coercion work?

**Answer**

- `===` (strict): no coercion; types must match; `NaN !== NaN`, `+0 === -0`.
- `==` (loose): applies the **Abstract Equality** algorithm with coercion.
- `Object.is`: like `===` but `Object.is(NaN, NaN) === true` and `Object.is(+0, -0) === false`.

**Loose equality rules (simplified)**

1. Same type → same as `===`.
2. `null == undefined` is `true` (and they equal nothing else).
3. Number vs string → string → number.
4. Boolean → number first (`true`→1).
5. Object vs primitive → object `ToPrimitive` (calls `Symbol.toPrimitive`, then `valueOf`/`toString`).

**Output Prediction** 🧪

```js
[] == false          // true   ([] → '' → 0; false → 0)
[] == ![]            // true   (![] is false → 0; [] → '' → 0)
null == 0            // false  (null only equals undefined)
null >= 0            // true   (relational operators convert null → 0)
'1' + 1              // '11'   (+ prefers string concatenation)
'3' - 1              // 2      (- forces numbers)
[] + {}              // '[object Object]'
{} + []              // 0 in a console statement context (block + unary +[]), '[object Object]' as an expression
typeof null          // 'object'   (historic bug)
typeof NaN           // 'number'
0.1 + 0.2 === 0.3    // false  (IEEE-754) → compare with Number.EPSILON, or use integers/cents
[10, 9, 1].sort()    // [1, 10, 9]  (default sort is lexicographic!)
['1','2','3'].map(parseInt) // [1, NaN, NaN]  (map passes index as radix)
```

**Truthiness**: falsy values are `false, 0, -0, 0n, '', null, undefined, NaN` (and `document.all`). Everything else, including `'0'`, `'false'`, `[]`, `{}`, is truthy.

**Custom conversion**

```js
const money = {
  amount: 12.5,
  [Symbol.toPrimitive](hint) {         // 'number' | 'string' | 'default'
    return hint === 'string' ? `$${this.amount}` : this.amount;
  },
};
console.log(+money, `${money}`, money + 1);   // 12.5 "$12.5" 13.5
```

**Senior-Level Perspective**

- Use `===` by default. The one accepted `==` idiom is `x == null` (checks null _or_ undefined).
- **Money:** never use floats. Use integer minor units, `BigInt`, or decimal libraries (`decimal.js`, `big.js`), or DB `NUMERIC/DECIMAL`.
- Prefer `??` over `||` for defaults when `0`/`''`/`false` are valid values: `port ?? 3000`.

---

## 1.10 Debounce, Throttle, Currying

### 🔥 Q14. Debounce vs throttle

|             | Debounce                                 | Throttle                                                            |
| ----------- | ---------------------------------------- | ------------------------------------------------------------------- |
| Behavior    | Executes **after** events stop for N ms  | Executes **at most once per** N ms                                  |
| Typical use | search-as-you-type, autosave, resize end | scroll handlers, rate-limit API calls from UI, logging noisy events |
| Variants    | leading / trailing                       | leading / trailing                                                  |

Backend analogues: debounce → _coalescing_ bursts of file-watcher events or cache-invalidation signals before rebuilding; throttle → protecting a downstream API with a minimum interval between calls. Implementations are in **Chapter 8**.

### 🔥 Q15. What is currying vs partial application?

**Answer**

- **Currying**: transforms `f(a, b, c)` into `f(a)(b)(c)`: always unary functions chained.
- **Partial application**: fixes _some_ arguments now, returns a function that takes the rest (any number).

```js
const curry = (fn) =>
  function curried(...args) {
    return args.length >= fn.length
      ? fn.apply(this, args)
      : (...next) => curried.apply(this, [...args, ...next]);
  };

const add = (a, b, c) => a + b + c;
const cAdd = curry(add);
cAdd(1)(2)(3); cAdd(1, 2)(3); cAdd(1)(2, 3);

// Real-world: building reusable query/predicate factories
const hasRole = (role) => (user) => user.roles.includes(role);
const admins = users.filter(hasRole('admin'));
```

`fn.length` ignores default and rest parameters: a known limitation.

---

## 1.11 Higher-Order Functions and Functional Programming

### 🔥 Q16. What are higher-order functions, pure functions, and composition? How does `reduce` work?

**Answer** A **higher-order function (HOF)** takes functions as arguments and/or returns a function (`map`, `filter`, `reduce`, middleware factories, decorators). A **pure function** returns the same output for the same input and has no side effects. **Composition** builds complex behavior by chaining small functions.

```js
const pipe = (...fns) => (x) => fns.reduce((acc, fn) => fn(acc), x);
const compose = (...fns) => (x) => fns.reduceRight((acc, fn) => fn(acc), x);

const normalizeEmail = pipe(
  (s) => s.trim(),
  (s) => s.toLowerCase(),
  (s) => s.replace(/\+.*@/, '@'),
);

// Async pipeline (sequential)
const pipeAsync = (...fns) => (x) => fns.reduce((p, fn) => p.then(fn), Promise.resolve(x));

// reduce: group + count in one pass
const stats = orders.reduce((acc, o) => {
  (acc[o.status] ??= { count: 0, total: 0 });
  acc[o.status].count++;
  acc[o.status].total += o.amount;
  return acc;
}, {});
// Modern: Object.groupBy(orders, o => o.status)   // Node 21+
```

**Real-World Use Case** Express/Koa middleware chain = composition of `(req, res, next)` functions; Redux reducers; decorators wrapping handlers for auth/logging/metrics: `withAuth(withMetrics(handler))`.

**Senior-Level Perspective**

- Pure core / impure shell: keep business rules pure (easy to test), push I/O to the edges (hexagonal architecture is this idea at system scale).
- `reduce` with object spread in the accumulator (`{...acc, [k]: v}`) is O(n²). Mutate a local accumulator instead.
- Method chaining `.filter().map().reduce()` creates intermediate arrays. For hot paths use a single loop or iterator helpers (`Iterator.prototype.map/filter/take`, Node 22+).

---

## 1.12 Iterators, Generators, Symbols

### 🔥 Q17. Explain the iterator protocol, generators, and async iterators.

**Answer**

- **Iterable**: object with `[Symbol.iterator]()` returning an **iterator**.
- **Iterator**: object with `next()` returning `{ value, done }`. Optional `return()` (called on early exit, e.g. `break`) for cleanup.
- **Generator** (`function*`): a function that can pause with `yield` and resume, producing an iterator. Lazy: values are produced on demand.
- **Async iterator / generator** (`async function*`, `Symbol.asyncIterator`): `next()` returns a promise; consumed with `for await...of`. Node **streams are async iterables**.

```js
// Lazy pagination over a REST API: consumer pulls pages only as needed
async function* fetchAllPages(baseUrl, pageSize = 100) {
  let cursor = null;
  do {
    const url = new URL(baseUrl);
    url.searchParams.set('limit', pageSize);
    if (cursor) url.searchParams.set('cursor', cursor);
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const { items, nextCursor } = await res.json();
    yield* items;                       // delegate to an iterable
    cursor = nextCursor;
  } while (cursor);
}

for await (const user of fetchAllPages('https://api.example.com/users')) {
  if (await isInactive(user)) break;    // `return()` is called → generator's finally runs
}

// Infinite lazy sequence
function* ids() { let n = 1; while (true) yield n++; }

// Two-way communication
function* conversation() {
  const name = yield 'What is your name?';
  yield `Hello ${name}`;
}
```

**How It Works** A generator object keeps its own execution context (frozen on `yield`). `gen.next(v)` resumes it and `v` becomes the result of the `yield` expression. `async/await` was historically implemented on top of generators plus promises (the `co` library pattern).

**Symbols** Unique, immutable primitives used as collision-free property keys and as hooks into language behavior (**well-known symbols**): `Symbol.iterator`, `Symbol.asyncIterator`, `Symbol.toPrimitive`, `Symbol.hasInstance`, `Symbol.toStringTag`, `Symbol.species`. `Symbol.for('key')` uses a global registry. Symbols are skipped by `for...in`, `Object.keys` and `JSON.stringify`.

**Senior-Level Perspective**

- Async generators give natural **backpressure**: the producer only continues when the consumer asks for the next value.
- Always release resources in `finally` inside generators; `break` triggers `return()`.
- Streams: prefer `stream.pipeline` / `for await` over manually wiring `'data'` events.

---

## 1.13 Modules: ES Modules and CommonJS

### 🔥 Q18. ESM vs CommonJS

|Aspect|CommonJS (CJS)|ES Modules (ESM)|
|---|---|---|
|Syntax|`require()`, `module.exports`|`import`/`export`|
|Loading|**Synchronous**, at runtime, dynamic path allowed|**Asynchronous**, statically analyzable (3 phases: _parse → link → evaluate_)|
|Bindings|Copy of exported value at require time (objects by reference)|**Live bindings** (importers see updates)|
|`this` at top|`module.exports`|`undefined`|
|`__dirname`, `__filename`|Available|Not available → `import.meta.dirname` / `import.meta.filename` (Node 20.11+) or `fileURLToPath(import.meta.url)`|
|Top-level `await`|No|Yes|
|Tree-shaking|Hard|Natural|
|Cache|`require.cache` (keyed by resolved filename)|Module map (keyed by URL)|
|Selecting in Node|`.cjs`, or `.js` w/ `"type": "commonjs"` (default)|`.mjs`, or `.js` with `"type": "module"`|
|Interop|`import cjs from './x.cjs'` works (default = `module.exports`)|`require(esm)`: supported in recent Node versions (22.12+ without a flag, for modules without top-level await); older versions use dynamic `import()`|

```js
// Live binding demonstration (ESM)
// counter.mjs
export let count = 0;
export const inc = () => { count++; };
// main.mjs
import { count, inc } from './counter.mjs';
inc();
console.log(count);   // 1  (live view); in CJS you'd get a stale copy of a primitive
```

**Circular dependencies**: CJS returns a _partially populated_ `module.exports` for the cycle; ESM binds in TDZ and can throw `ReferenceError` if accessed before evaluation. Fix by restructuring (extract shared module), lazy access, or dependency injection.

**Senior-Level Perspective**

- Library authors: use `"exports"` in `package.json` with conditional exports (`import`/`require`/`types`) and beware of the **dual-package hazard** (two copies of a module loaded, breaking `instanceof` and singletons).
- With TypeScript, set `"module": "NodeNext"` and `"moduleResolution": "NodeNext"` so TS matches Node's real resolution, and use explicit `.js` extensions in relative imports.
- Singleton "modules" rely on the module cache: in tests with `jest.resetModules()` that cache is cleared.

---

## 1.14 Map, Set, WeakMap, WeakSet, WeakRef

### 🔥 Q19. When would you use `Map` over a plain object, and what are WeakMap/WeakSet for?

|Feature|`Object`|`Map`|`WeakMap`|
|---|---|---|---|
|Key types|string / symbol|**any** (objects, functions, NaN)|**objects / non-registered symbols only**|
|Order|Integer keys ascending, then insertion for strings|**Insertion order**|n/a|
|Size|`Object.keys(o).length` O(n)|`.size` O(1)|none|
|Prototype keys risk (`__proto__`, `toString`)|Yes|**No**|No|
|Iterable|via `Object.keys/entries`|directly|**No**|
|GC of keys|n/a|Strong refs|**Weak: entries vanish when key is unreachable**|
|Frequent add/delete performance|slower (dictionary mode)|optimized||
|JSON serialization|native|manual||

`Set` stores unique values (SameValueZero equality); `WeakSet` stores objects weakly (membership tags).

```js
// WeakMap: attach private/derived metadata without leaking
const metadata = new WeakMap();
function track(conn) { metadata.set(conn, { openedAt: Date.now() }); }  // vanishes with `conn`

// Set: de-duplicate, membership in O(1), set algebra
const a = new Set([1, 2, 3]), b = new Set([2, 3, 4]);
a.intersection(b);   // Node 22+ → Set {2,3}; also union, difference, symmetricDifference, isSubsetOf ...

// LRU building block: Map preserves insertion order
```

**Senior-Level Perspective**

- Use `Map` for dynamic dictionaries (user-keyed data), `Object` for fixed-shape records.
- WeakMap enables private-data patterns and caches keyed by object identity (e.g. memoizing per-request computations).
- `WeakRef` + `FinalizationRegistry`: GC timing is unspecified, so use only as an optimization.

---

## 1.15 Immutability and Object Destructuring

### 📚 Q20. How do you achieve immutability in JS? What are the limits of `Object.freeze`?

**Answer**

- `Object.freeze(obj)`: **shallow**: prevents add/delete/modify of own props, but nested objects are mutable. In strict mode violations throw `TypeError`; in sloppy mode they silently fail.
- `Object.seal` (no add/delete, can modify), `Object.preventExtensions` (no add).
- `const` prevents **rebinding**, not mutation.
- Deep freeze = recursive freeze (cost + cycles). TypeScript's `readonly`/`as const`/`Readonly<T>` gives compile-time immutability only.
- Non-mutating array methods (ES2023, Node 20+): `toSorted`, `toReversed`, `toSpliced`, `with`.

```js
const config = Object.freeze({ db: { host: 'x' }, retries: 3 });
config.retries = 5;          // ignored/throws
config.db.host = 'y';        // WORKS — shallow!

// Immutable update with structural sharing
const next = { ...state, user: { ...state.user, name: 'New' } };   // only changed path is copied
```

### 📚 Q21. Destructuring pitfalls

```js
const { a = 10, b: renamed, ...rest } = obj;      // default, alias, rest
const { x: { y } = {} } = config;                  // safe nested default
const [first, , third = 0, ...others] = arr;
function connect({ host = 'localhost', port = 5432, ...opts } = {}) {}   // options-object pattern

const { name } = null;     // ❌ TypeError — defaults apply only to `undefined`, not null
const [p, q] = [q, p];     // swap needs ; before [ if previous line lacks semicolon (ASI hazard)
```

- Defaults trigger only for `undefined`.
- Destructuring a function parameter without a default throws if the argument is omitted: always add `= {}`.

---

## 1.16 JavaScript Performance Optimization

### 🔥 Q22. How does V8 optimize JavaScript, and what coding patterns help or hurt?

**Answer** V8's pipeline: **Ignition** (bytecode interpreter) → **Sparkplug** (baseline compiler) → **Maglev** (mid-tier optimizing compiler, newer versions) → **TurboFan** (optimizing compiler, speculative). Optimizations are based on **type feedback** collected at runtime; if assumptions break, the code **deoptimizes**.

**Key mechanisms**

- **Hidden classes (Shapes/Maps)**: objects with the same property order share a shape → fast property access via **inline caches** (monomorphic > polymorphic > megamorphic).
- **Elements kinds**: arrays specialize (`PACKED_SMI`, `PACKED_DOUBLE`, `HOLEY_*`, generic). Transitions only go one way (more general).

|✅ Do|❌ Avoid|
|---|---|
|Initialize all properties in the constructor in the same order|Adding properties conditionally/in different orders|
|Keep functions monomorphic (same argument shapes/types)|Passing varied shapes to the same hot function (megamorphic ICs)|
|Use typed arrays / `Buffer` for binary or numeric-heavy work|`delete obj.prop` (dictionary mode); set to `undefined` or use `Map`|
|Pre-size & fill arrays; avoid holes: `new Array(n)` creates HOLEY|Mixing types in arrays|
|Use `Map`/`Set` for dynamic keys|Using objects as large hash maps|
|Avoid `arguments` leaking, use rest params|`try/catch` is _no longer_ a deopt problem in modern V8 (a common outdated claim)|
|Batch I/O, reduce allocations in hot paths|Creating closures/objects in tight loops needlessly|
|Use `for` loops/`for...of` in verified hot paths; measure first|Premature micro-optimization|

**Algorithmic & system-level performance (what interviewers actually care about)**

1. **Measure first**: `--cpu-prof`, flame graphs, `perf_hooks`, `autocannon` benchmarks.
2. Avoid **blocking the event loop**: `JSON.parse/stringify` on multi-MB payloads, sync crypto, `fs.*Sync`, heavy regex (**ReDoS**: catastrophic backtracking such as `/(a+)+$/`), big sorts/loops.
3. Reduce **serialization cost**: schema-based serializers (`fast-json-stringify`), Fastify's approach, avoid double parse.
4. **Batching & caching**: DataLoader to solve N+1; memoize pure computations; HTTP keep-alive agents; connection pooling.
5. **String building**: `+=` is optimized with ropes; arrays + `join` rarely needed. Template literals are fine.
6. **Concurrency control**: bounded parallelism instead of unbounded `Promise.all`.
7. Prefer streams over buffering whole files into memory.

```js
// Event-loop-friendly chunking for CPU-bound loops
async function processLargeArray(items, handle, chunk = 1000) {
  for (let i = 0; i < items.length; i += chunk) {
    for (const item of items.slice(i, i + chunk)) handle(item);
    await new Promise(setImmediate);       // yield to I/O between chunks
  }
}
```

---

## 1.17 Commonly Misunderstood Behaviours and Modern Features

### 🧪 Q23. Rapid-fire "gotchas" (be able to explain _why_)

```js
// 1. Arrays are objects; length/holes
const a = [1, 2, 3]; a[10] = 11; a.length;         // 11 (holes)
[ , ].length; // 1
Array(3).map((_, i) => i);                          // [ <3 empty items> ] (map skips holes)
Array.from({ length: 3 }, (_, i) => i);             // [0,1,2]

// 2. Object key ordering
Object.keys({ b: 1, 2: 1, a: 1, 1: 1 });            // ['1','2','b','a']

// 3. Floating point & BigInt
9007199254740993 === 9007199254740992;              // true (> Number.MAX_SAFE_INTEGER)
2n ** 64n;                                          // 18446744073709551616n; can't mix BigInt and Number

// 4. Default param scope & evaluation at call time
function f(x, arr = []) { arr.push(x); return arr; }
f(1); f(2);                                         // each call gets a fresh []  (unlike Python!)

// 5. Closures and var in async loops → see 1.2

// 6. Getter/setter & Object.defineProperty
const o = { _v: 1, get v() { return this._v; }, set v(x) { this._v = x; } };

// 7. Labeled blocks, comma operator, void
// 8. `NaN` checks
Number.isNaN('abc');    // false  (no coercion)   isNaN('abc'); // true (coerces)

// 9. Date: months are 0-indexed; `new Date('2024-01-01')` is UTC but `new Date('2024-01-01T00:00')` is local
// 10. `parseInt('08')` ok in modern engines; always pass radix: parseInt(x, 10)
// 11. `typeof` of class is 'function'; `class` bodies are strict
// 12. Optional chaining short-circuits the whole chain: a?.b.c.d
// 13. `||=`, `&&=`, `??=` logical assignment
// 14. Tagged templates; String.raw
// 15. Sort stability: guaranteed stable since ES2019
// 16. `JSON.stringify` ignores undefined/functions/symbols in objects, turns them into null in arrays
// 17. `Array.prototype.sort` without comparator → string order
// 18. Spread of a string splits by code points: [...'👍'].length === 1, '👍'.length === 2
// 19. `for...in` iterates inherited enumerable keys; use Object.keys/entries or for...of
// 20. Setters on `__proto__` — prototype pollution risk
```

### 📚 Q24. Modern features worth naming (verify against your Node version)

|Feature|Notes|
|---|---|
|`structuredClone`|Node 17+|
|`Array.prototype.at`, `Object.hasOwn`, `Error.cause`|Node 16.9+/16.14+|
|`findLast`, `toSorted`, `toReversed`, `with`, `toSpliced`|Node 18–20|
|`Object.groupBy`, `Map.groupBy`|Node 21+|
|`Promise.withResolvers`, Set methods (`union`, ...), `Array.fromAsync`|Node 22|
|Iterator helpers (`.map/.filter/.take/.toArray` on iterators)|Node 22|
|Explicit resource management (`using`, `await using`)|TS 5.2 supports downlevel; native engine support is rolling out; verify|
|`fetch`, `AbortSignal.timeout`, `FormData`, `Blob`, Web Streams|Built-in in Node 18+|
|`node:test`, `--watch`, `--env-file`|Node 18–20+|
|`import.meta.dirname`|Node 20.11+|
|Native TypeScript execution (type stripping)|Recent Node versions (22.x/23+/24) for _erasable_ syntax only (no enums/namespaces/param properties without extra flags)|

```js
// Error.cause: preserving causal chains
try { await db.query(sql); }
catch (err) { throw new Error('Failed to load user', { cause: err }); }
```

---
