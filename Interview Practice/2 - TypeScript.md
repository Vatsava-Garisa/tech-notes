# Chapter 2 — TypeScript: Fundamentals to Advanced

> TypeScript is a **compile-time-only** layer. Types are **erased**; nothing in `type`/`interface` exists at runtime. Every question about "validating input" is therefore a _runtime_ problem that needs a runtime tool (Zod, Valibot, TypeBox, JSON Schema, class-validator).

## 2.1 Static Typing, Type Inference, Type Annotations

### 🔥 Q1. What does TypeScript give you over JavaScript, and when do you annotate vs infer?

**Answer** TS adds a **static, structural type system** on top of JS: errors are caught at compile time, refactoring is safe, editors get precise IntelliSense, and types act as living documentation. TS performs **inference** from initializers, return statements and context (contextual typing), so you annotate at **boundaries** and let inference work inside.

|Annotate|Let TS infer|
|---|---|
|Public function parameters and exported function return types (stable API, faster compile, prevents accidental return-type changes)|Local variables initialized with a value|
|Empty arrays/objects `const xs: User[] = []`|Callback parameters (`arr.map(x => ...)`)|
|Class members, interface contracts|Return types of private/internal helpers|
|When you want to _widen_ or _narrow_ deliberately|Generic type arguments in most calls|

```ts
const n = 5;                    // type: 5 (literal, because const)
let m = 5;                      // type: number (widened because let)
const user = { id: 1, tags: ['a'] };   // { id: number; tags: string[] }
const cfg = { mode: 'dark' } as const; // { readonly mode: 'dark' }: literal preservation

// satisfies (TS 4.9): validate against a type WITHOUT widening
type Routes = Record<string, { path: string; auth: boolean }>;
const routes = {
  home: { path: '/', auth: false },
  admin: { path: '/admin', auth: true },
} satisfies Routes;
routes.home.path;   // still typed precisely; typos in keys/values are still caught
```

**Follow-up Questions**

- `as const` vs `readonly` vs `Object.freeze`? (`as const` = compile-time literal + readonly; `Object.freeze` = runtime shallow freeze; they are complementary.)
- Explain **type widening**/**narrowing**.

---

## 2.2 `type` vs `interface`

### 🔥 Q2. `type` vs `interface`: when to use which?

|Feature|`interface`|`type` alias|
|---|---|---|
|Object shapes|✅|✅|
|Unions, tuples, primitives, mapped/conditional types|❌|✅|
|**Declaration merging** (same name declared twice merges)|✅|❌ (error: duplicate identifier)|
|Extension|`extends` (error messages are clearer; checked for compatibility)|`&` intersection (conflicting props become `never`)|
|`implements` by class|✅|✅ (if it's an object type)|
|Performance on large hierarchies|Slightly better caching|Fine|

```ts
interface Repository<T> { findById(id: string): Promise<T | null>; }

// Declaration merging: the reason library authors use interfaces
declare global {
  namespace Express {
    interface Request { user?: { id: string; roles: string[] } }
  }
}

type Id = string | number;                // unions need `type`
type ApiResult<T> = { ok: true; data: T } | { ok: false; error: string };
```

**Senior-Level Perspective** Common guidance: use `interface` for public, extendable object contracts (and when merging is desired), `type` for everything else (unions, utilities, function types). Consistency within a codebase beats dogma. Intersections with conflicting property types silently produce `never` properties; `interface extends` reports an error immediately.

---

## 2.3 Union Types, Intersection Types, Discriminated Unions

### 🔥 Q3. Union vs intersection, and what is a discriminated union?

**Answer**

- **Union** `A | B`: a value is _either_; you can only access members common to all until you narrow.
- **Intersection** `A & B`: a value has _all_ members of both (combining object types).
- **Discriminated (tagged) union**: a union of object types sharing a **literal-typed discriminant property**. Checking that property lets TS narrow to the exact member. This is the idiomatic way to model state machines, API results, events and commands.

```ts
type PaymentEvent =
  | { type: 'payment.succeeded'; paymentId: string; amount: number }
  | { type: 'payment.failed'; paymentId: string; reason: string }
  | { type: 'payment.refunded'; paymentId: string; refundId: string };

function handle(e: PaymentEvent): string {
  switch (e.type) {
    case 'payment.succeeded': return `ok ${e.amount}`;
    case 'payment.failed':    return `fail ${e.reason}`;
    case 'payment.refunded':  return `refund ${e.refundId}`;
    default: {
      const _exhaustive: never = e;              // compile error if a new variant is added but not handled
      throw new Error(`Unhandled event ${JSON.stringify(_exhaustive)}`);
    }
  }
}
```

**Real-World Use Case** Message handlers for Kafka/SQS events, `Result<T, E>` return types (instead of exceptions for expected failures), reducer actions, WebSocket protocol messages, polymorphic API payloads.

**Follow-up Questions**

- How do you make `switch` exhaustive? (`never` assignment trick or `satisfies never`.)
- What does `{a: string} & {a: number}` produce? (`a: never`, effectively an unusable object type.)

---

## 2.4 Generics and Generic Constraints

### 🔥 Q4. What are generics and constraints? Why not just use `any`?

**Answer** Generics let you write code parameterized by _types_, preserving the relationship between input and output types. `any` throws type information away; generics **retain** it.

```ts
// Preserves relationship: T in → T out
function first<T>(xs: readonly T[]): T | undefined { return xs[0]; }

// Constraint: T must have an id
function indexBy<T extends { id: string }>(items: T[]): Map<string, T> {
  return new Map(items.map(i => [i.id, i]));
}

// Constraint using keyof: K must be a key of T
function pluck<T, K extends keyof T>(items: T[], key: K): T[K][] {
  return items.map(i => i[key]);
}
const names = pluck([{ name: 'a', age: 3 }], 'name');   // string[]

// Defaults
interface Page<T, Cursor = string> { items: T[]; next: Cursor | null }

// Generic repository: reusable, type-safe data layer
interface Entity { id: string }
class InMemoryRepo<T extends Entity> {
  private store = new Map<string, T>();
  save(e: T): T { this.store.set(e.id, e); return e; }
  get(id: string): T | undefined { return this.store.get(id); }
}
```

**Common mistakes**

- Unused type parameters (`function f<T>(): void`): no benefit.
- Over-constraining or making APIs where callers must pass explicit type arguments (the inference should do it).
- Using `T extends any` hoping it means "anything": use `unknown`.

---

## 2.5 Utility Types

### 🔥 Q5. Name and use the built-in utility types.

|Utility|Effect|Example use|
|---|---|---|
|`Partial<T>`|all props optional|PATCH body, update DTO|
|`Required<T>`|all props required|after applying defaults|
|`Readonly<T>`|all props readonly|immutable config|
|`Pick<T, K>`|keep only keys `K`|public user projection|
|`Omit<T, K>`|remove keys `K`|create DTO without `id`, `createdAt`|
|`Record<K, V>`|object with keys `K` and values `V`|lookup tables, handler maps|
|`Exclude<U, X>` / `Extract<U, X>`|filter union members|remove `null` / keep strings|
|`NonNullable<T>`|remove `null`/`undefined`||
|`ReturnType<F>` / `Parameters<F>` / `ConstructorParameters<C>` / `InstanceType<C>`|derive from functions/classes|wrap/decorate functions|
|`Awaited<T>`|unwrap promises recursively|typing `await` results|
|`NoInfer<T>` (5.4)|block inference at a site||
|`ThisType<T>`, `Uppercase/Lowercase/Capitalize/Uncapitalize`||string manipulation types|

```ts
interface User { id: string; email: string; passwordHash: string; createdAt: Date; role: 'admin' | 'user' }

type CreateUserDto = Omit<User, 'id' | 'createdAt' | 'passwordHash'> & { password: string };
type UpdateUserDto = Partial<Pick<User, 'email' | 'role'>>;
type PublicUser = Omit<User, 'passwordHash'>;

type Handlers = Record<User['role'], (u: User) => void>;

type UserRepoResult = Awaited<ReturnType<typeof userRepo.findById>>;   // User | null
```

**Gotcha:** `Omit<A | B, 'x'>` is **not distributive** (collapses union members into common keys). Write a distributive omit when needed:

```ts
type DistributiveOmit<T, K extends PropertyKey> = T extends unknown ? Omit<T, K> : never;
```

---

## 2.6 Conditional Types, Mapped Types, `keyof`, `typeof`, `infer`, Template Literal Types

### 🔥 Q6. Explain conditional types, mapped types and `infer` with practical examples.

**Answer & Code**

```ts
// keyof / typeof / indexed access
const defaults = { port: 3000, host: 'localhost' };
type Defaults = typeof defaults;                 // { port: number; host: string }
type DefaultKey = keyof Defaults;                // 'port' | 'host'
type PortType = Defaults['port'];                // number

// Conditional type:  T extends U ? X : Y   (distributes over naked union type parameters)
type ElementOf<T> = T extends readonly (infer E)[] ? E : never;
type A = ElementOf<string[]>;                    // string
type B = ElementOf<string | number[]>;           // never | number → number  (distribution)

// infer: capture a type from a pattern
type UnwrapPromise<T> = T extends Promise<infer R> ? UnwrapPromise<R> : T;
type FnReturn<F> = F extends (...args: any[]) => infer R ? R : never;   // ReturnType reimplemented

// Mapped type
type Nullable<T> = { [K in keyof T]: T[K] | null };
type Mutable<T> = { -readonly [K in keyof T]: T[K] };         // remove readonly
type Getters<T> = { [K in keyof T as `get${Capitalize<string & K>}``]: () => T[K] };  // key remapping

type G = Getters<{ name: string; age: number }>;
// { getName: () => string; getAge: () => number }

// Template literal types: typed event names / route params
type Resource = 'user' | 'order';
type EventName = `${Resource}.${'created' | 'updated' | 'deleted'}`;   // 6 combos

type PathParams<P extends string> =
  P extends `${string}:${infer Param}/${infer Rest}` ? Param | PathParams<`/${Rest}`> :
  P extends `${string}:${infer Param}` ? Param : never;
type Params = PathParams<'/users/:userId/orders/:orderId'>;       // 'userId' | 'orderId'

// Preventing distribution: wrap in a tuple
type IsNever<T> = [T] extends [never] ? true : false;
```

**Real-World Use Case** Typed event buses (`on<K extends keyof Events>(event: K, cb: (payload: Events[K]) => void)`), typed API clients derived from route tables, ORMs deriving result types from selected columns, typed i18n keys.

**Follow-up Questions**

- What is _distributive_ conditional behavior and how do you turn it off? (naked type parameter distributes over unions; wrap in `[T]`.)
- Why does recursion depth matter in type-level programming? (compiler limits; "Type instantiation is excessively deep"; complex types slow down compile and IDE.)

**Senior-Level Perspective** Type-level cleverness has a maintenance and compile-time cost. Prefer simple, readable types in application code; reserve advanced types for library/infrastructure layers with good tests (`expectTypeOf`, `tsd`).

---

## 2.7 Type Narrowing and Type Guards

### 🔥 Q7. How does narrowing work? How do you write custom type guards?

**Answer** TS uses **control-flow analysis** to refine a value's type within branches. Narrowing constructs: `typeof`, `instanceof`, `in`, equality, truthiness, discriminant checks, assignment, and user-defined guards.

```ts
function f(x: string | number | null | Date | string[]) {
  if (x === null) return;                       // equality
  if (typeof x === 'string') return x.toUpperCase();   // typeof
  if (x instanceof Date) return x.getTime();           // instanceof
  if (Array.isArray(x)) return x.length;               // built-in guard
  return x.toFixed(2);                                 // number
}

// User-defined type guard (predicate)
interface ApiError { code: string; message: string }
function isApiError(e: unknown): e is ApiError {
  return typeof e === 'object' && e !== null
      && typeof (e as Record<string, unknown>).code === 'string'
      && typeof (e as Record<string, unknown>).message === 'string';
}

// Assertion function: throws or narrows
function assertDefined<T>(v: T | null | undefined, msg: string): asserts v is T {
  if (v == null) throw new Error(msg);
}

// TS 5.5: inferred type predicates
const nums = [1, null, 2].filter(x => x !== null);   // number[] in TS 5.5+, (number|null)[] before
```

**Pitfall:** a type guard is a _promise you make to the compiler_; if the implementation lies, you get runtime bugs without a compile error. For external data use a runtime validator whose output type is inferred (Zod's `z.infer`).

---

## 2.8 `unknown` vs `any` vs `never` vs `void`

### 🔥 Q8. Differences between `unknown`, `any`, `never`, `void`

|Type|Meaning|Assignable **to** it|Assignable **from** it|Use|
|---|---|---|---|---|
|`any`|Opt-out of type checking|anything|to anything|Migration escape hatch (avoid)|
|`unknown`|Type-safe "anything"|anything|only to `unknown`/`any` until narrowed|`catch` variables, JSON input, untrusted data|
|`never`|No possible value|nothing|to anything|functions that never return/throw, exhaustiveness, impossible branches|
|`void`|"Return value not meaningful"|`undefined`||function return types (callbacks may return values and still be assignable to `() => void`)|

```ts
function parse(json: string): unknown { return JSON.parse(json); }
const data = parse('{"a":1}');
// data.a;                        // ❌ error: must narrow first
if (typeof data === 'object' && data && 'a' in data) { /* ok */ }

function fail(msg: string): never { throw new Error(msg); }

try { /* ... */ } catch (e: unknown) {     // with `useUnknownInCatchVariables` (part of strict)
  if (e instanceof Error) console.error(e.message);
}

const cb: () => void = () => 42;           // allowed: void return type is a contract for callers to ignore, not for implementers
```

**Senior-Level Perspective** `any` is contagious: it silently disables checking downstream. Enable `@typescript-eslint/no-explicit-any` and `no-unsafe-*` rules. `JSON.parse` returns `any`: wrap it.

---

## 2.9 Enums vs Union Types

### 🔥 Q9. Should you use `enum`?

|                                               | `enum` (regular)                                         | `const enum`                                            | String literal union | `as const` object  |
| --------------------------------------------- | -------------------------------------------------------- | ------------------------------------------------------- | -------------------- | ------------------ |
| Runtime artifact                              | Yes (object, IIFE)                                       | Inlined (problems with `isolatedModules`/Babel/esbuild) | None                 | Yes (plain object) |
| Reverse mapping                               | Numeric only                                             | No                                                      | n/a                  | manual             |
| Type-safety                                   | Numeric enums accept any number (before TS 5.0 loophole) |                                                         | Strong               | Strong             |
| Tree-shakeable                                | Poor                                                     | n/a                                                     | ✅                    | ✅                  |
| Works with Node type-stripping (no transform) | ❌ (needs transformation)                                 | ❌                                                       | ✅                    | ✅                  |
| Iterate values                                | `Object.values` (watch reverse maps)                     | ❌                                                       | ❌ (needs array)      | ✅                  |

```ts
// Recommended pattern: runtime values + derived union type
export const OrderStatus = {
  Pending: 'pending',
  Paid: 'paid',
  Shipped: 'shipped',
} as const;
export type OrderStatus = typeof OrderStatus[keyof typeof OrderStatus];   // 'pending' | 'paid' | 'shipped'

Object.values(OrderStatus);    // iterate for validation / dropdowns
```

**Senior-Level Perspective** Prefer string unions or `as const` objects: they serialize cleanly to JSON/DB, debug well, and need no compiler transform. Numeric enums have reverse mappings that confuse `Object.keys`. The `erasableSyntaxOnly` flag (TS 5.8) bans enums/namespaces/parameter properties to keep code compatible with Node's type stripping.

---

## 2.10 Function Overloading, Structural Typing, Type Assertions

### 🔥 Q10. What is structural typing, and how does it differ from nominal typing?

**Answer** TS compares types by **shape**, not by declared name. If a value has all the required members with compatible types, it is assignable ("duck typing" at compile time). Consequences: two unrelated interfaces with the same shape are interchangeable; and you can pass an object literal from anywhere that fits.

```ts
interface Point { x: number; y: number }
class Vec { constructor(public x: number, public y: number) {} }
const p: Point = new Vec(1, 2);          // ✅ same shape

// Excess property check applies only to fresh object LITERALS
const a: Point = { x: 1, y: 2, z: 3 };   // ❌ error (literal)
const tmp = { x: 1, y: 2, z: 3 };
const b: Point = tmp;                    // ✅ (not fresh)
```

**Nominal-ish typing via branding** (prevents mixing `UserId` and `OrderId`, both strings):

```ts
type Brand<T, B extends string> = T & { readonly __brand: B };
type UserId = Brand<string, 'UserId'>;
type OrderId = Brand<string, 'OrderId'>;

const asUserId = (s: string) => s as UserId;
function getUser(id: UserId) {}
declare const oid: OrderId;
// getUser(oid);        // ❌ compile error: prevented a real class of bugs
```

Private/protected members make classes behave nominally: two classes with the same private field declarations are _not_ interchangeable.

### 📚 Q11. Function overloading

```ts
// Overload signatures (visible) + one implementation signature (hidden)
function getUser(id: string): Promise<User>;
function getUser(ids: string[]): Promise<User[]>;
function getUser(input: string | string[]): Promise<User | User[]> {
  return Array.isArray(input) ? repo.findMany(input) : repo.findOne(input);
}
```

Overload resolution is **top to bottom**, so put specific signatures first. Often a **generic with a conditional type** or **separate named functions** (`getUser`, `getUsers`) is clearer.

### 🔥 Q12. Type assertions vs casting

TS has **assertions** (`x as T`, `<T>x`), not runtime casts. They don't convert or validate; they only tell the compiler to trust you.

```ts
const el = document.getElementById('x') as HTMLInputElement;     // you assert
const n = '5' as unknown as number;                              // double assertion = red flag: lying to the compiler
const v = obj!.prop;                                             // non-null assertion: runtime crash if wrong
```

Assertions are allowed only when types sufficiently overlap, otherwise use `as unknown as T` (avoid). Prefer **narrowing**, **type guards**, `satisfies`, and runtime validation.

---

## 2.11 Index Signatures, Readonly, Optional Properties, Template Literal Types

```ts
// Index signature
interface Dict { [key: string]: number }          // all props must be number
const d: Dict = { a: 1 };
d.zzz;                                            // typed number (but may be undefined at runtime!)
// With "noUncheckedIndexedAccess": true → number | undefined, which is the safe setting

// Prefer Record<string, number> or Map for dynamic keys.

// Optional vs `| undefined`
interface A { x?: number }              // property may be absent
interface B { x: number | undefined }   // property must be present (can be undefined)
// "exactOptionalPropertyTypes": distinguishes absent from explicitly undefined

// Readonly
interface Config { readonly url: string; readonly retries: readonly number[] }
const arr: readonly string[] = ['a'];   // no push/pop at type level (ReadonlyArray<T>)
// Readonly is compile-time only, shallow, and does not stop mutation via an alias with a mutable type.

// Template literal key types with index signatures
type Headers = { [K: `x-${string}`]: string };
```

---

## 2.12 Declaration Files (.d.ts), Modules, Namespaces

### 📚 Q13. What is a `.d.ts` file and when do you write one?

**Answer** A declaration file contains **type information only** (no implementation) describing JS code. Sources: bundled (`"types": "dist/index.d.ts"` generated with `declaration: true`), **DefinitelyTyped** (`@types/*`), or your own for untyped JS or global augmentations.

```ts
// types/express.d.ts: module augmentation (this file must be included by tsconfig "include")
import 'express-serve-static-core';
declare module 'express-serve-static-core' {
  interface Request {
    user?: { id: string; roles: string[] };
    requestId: string;
  }
}

// Ambient module for a package without types
declare module 'legacy-lib' {
  export function doThing(input: string): number;
}

// Environment variables typing
declare global {
  namespace NodeJS {
    interface ProcessEnv { NODE_ENV: 'development' | 'production' | 'test'; DATABASE_URL: string }
  }
}
export {};   // makes the file a module so `declare global` is valid
```

**Modules vs namespaces** Use **ES modules** (`import/export`). **Namespaces** (`namespace Foo {}`) are legacy internal modules; use them only in `.d.ts` for globals or declaration merging. They emit runtime code and are not erasable (incompatible with `erasableSyntaxOnly`).

**Senior-Level Perspective**

- Type-only imports: `import type { X } from './x'` / `verbatimModuleSyntax` ensure imports that are only types are erased, avoiding accidental runtime imports and circular dependency problems.
- Publishing a library: generate declarations, validate with `arethetypeswrong` (attw) for correct ESM/CJS resolution.

---

## 2.13 Advanced Generic Patterns

### 🔥 Q14. Show advanced generic patterns you would use in a backend codebase.

```ts
// 1) Typed event emitter
type Events = {
  'user.created': { id: string; email: string };
  'order.paid': { orderId: string; amount: number };
};

class TypedEmitter<E extends Record<string, unknown>> {
  private handlers: { [K in keyof E]?: Array<(payload: E[K]) => void> } = {};
  on<K extends keyof E>(event: K, handler: (payload: E[K]) => void): void {
    (this.handlers[event] ??= []).push(handler);
  }
  emit<K extends keyof E>(event: K, payload: E[K]): void {
    this.handlers[event]?.forEach(h => h(payload));
  }
}
const bus = new TypedEmitter<Events>();
bus.on('order.paid', ({ orderId, amount }) => {});
// bus.emit('order.paid', { orderId: 1 });   // ❌ compile error

// 2) Result type: expected failures as values
type Ok<T> = { ok: true; value: T };
type Err<E> = { ok: false; error: E };
type Result<T, E = Error> = Ok<T> | Err<E>;
const ok = <T>(value: T): Ok<T> => ({ ok: true, value });
const err = <E>(error: E): Err<E> => ({ ok: false, error });

async function chargeCard(amount: number): Promise<Result<{ chargeId: string }, 'CARD_DECLINED' | 'GATEWAY_DOWN'>> {
  /* ... */ return ok({ chargeId: 'ch_1' });
}

// 3) Generic service layer with constraints
interface Repo<T, ID = string> {
  findById(id: ID): Promise<T | null>;
  save(entity: T): Promise<T>;
}
abstract class CrudService<T extends { id: string }, R extends Repo<T> = Repo<T>> {
  constructor(protected readonly repo: R) {}
  async getOrThrow(id: string): Promise<T> {
    const e = await this.repo.findById(id);
    if (!e) throw new NotFoundError(`${id} not found`);
    return e;
  }
}

// 4) Builder with accumulating types
class QueryBuilder<Selected extends string = never> {
  select<K extends string>(...cols: K[]): QueryBuilder<Selected | K> { return this as any; }
  async run(): Promise<Array<Record<Selected, unknown>>> { return []; }
}

// 5) Higher-order function preserving signatures (wrapping handlers)
function withTiming<A extends unknown[], R>(fn: (...args: A) => Promise<R>) {
  return async (...args: A): Promise<R> => {
    const start = performance.now();
    try { return await fn(...args); }
    finally { metrics.observe(fn.name, performance.now() - start); }
  };
}

// 6) const type parameters (TS 5.0): literal inference
function route<const T extends readonly string[]>(paths: T): T { return paths; }
const r = route(['/a', '/b']);   // readonly ['/a', '/b'] instead of string[]

// 7) Variance annotations (in/out) for generic interfaces (rarely required)
interface Producer<out T> { get(): T }
interface Consumer<in T> { accept(v: T): void }
```

**Follow-up Questions**

- Covariance/contravariance and `strictFunctionTypes`? (Function _parameters_ are checked contravariantly under `strictFunctionTypes`; method-shorthand parameters stay bivariant: a known unsoundness.)
- Why can `Array<Dog>` be assigned to `Array<Animal>` in TS? (Arrays are treated covariantly: unsound but pragmatic.)

---

## 2.14 TypeScript Compiler (`tsc`) and Important `tsconfig.json` Options

### 🔥 Q15. Walk through an ideal `tsconfig.json` for a Node.js backend and explain key options.

```jsonc
{
  "compilerOptions": {
    // Language / output
    "target": "ES2022",                 // Node 18+/20+ supports it natively; don't downlevel needlessly
    "lib": ["ES2023"],
    "module": "NodeNext",               // match Node's real ESM/CJS resolution rules
    "moduleResolution": "NodeNext",
    "outDir": "dist",
    "rootDir": "src",
    "sourceMap": true,                  // readable stack traces with --enable-source-maps
    "declaration": true,                // for libraries / shared packages

    // Strictness
    "strict": true,
    "noUncheckedIndexedAccess": true,   // arr[i] / dict[k] → T | undefined
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,

    // Interop & safety
    "esModuleInterop": true,
    "forceConsistentCasingInFileNames": true,
    "skipLibCheck": true,               // speeds builds; trade-off: won't catch type errors in .d.ts
    "isolatedModules": true,            // each file transpilable alone (esbuild/swc/tsx compatible)
    "verbatimModuleSyntax": true,       // forces `import type`
    "resolveJsonModule": true,

    // Decorators (NestJS legacy decorators; TS 5 supports standard decorators by default)
    "experimentalDecorators": true,
    "emitDecoratorMetadata": true
  },
  "include": ["src"],
  "exclude": ["node_modules", "dist", "**/*.spec.ts"]
}
```

**What `strict` turns on:** `strictNullChecks`, `noImplicitAny`, `strictFunctionTypes`, `strictBindCallApply`, `strictPropertyInitialization`, `noImplicitThis`, `alwaysStrict`, `useUnknownInCatchVariables`, `strictBuiltinIteratorReturn` (newer).

|Topic|Notes|
|---|---|
|`tsc` vs bundlers|`tsc` is the only tool that **type-checks**. `esbuild`, `swc`, `tsx`, `ts-node --swc` only strip types (fast but no checking). Typical CI: `tsc --noEmit` + build with esbuild/swc.|
|Project references (`composite`, `tsc -b`)|Incremental builds in monorepos|
|`paths`|Compile-time only! Needs runtime support (`tsc-alias`, `tsconfig-paths`, bundler, or Node subpath imports `#internal/*` in `package.json`)|
|`incremental` / `.tsbuildinfo`|Faster rebuilds|
|`watch`|`tsc -w`|
|`noEmitOnError`|Don't output JS if type errors|
|Source maps in Node|`node --enable-source-maps dist/server.js`|

**Senior-Level Perspective** Turning on `strict` for an existing JS→TS migration: enable incrementally (`allowJs` + `checkJs`, per-file `// @ts-check`, then `strictNullChecks` first). Track "any budget" with lint rules. `skipLibCheck` is almost always on; just know what it hides.

---

## 2.15 TypeScript with Node.js and Express

### 🔥 Q16. How do you type an Express app properly, including request validation?

```ts
import express, { Request, Response, NextFunction, RequestHandler } from 'express';
import { z } from 'zod';

// 1) Runtime schema = single source of truth → static types inferred
const CreateOrderBody = z.object({
  customerId: z.string().uuid(),
  items: z.array(z.object({ sku: z.string().min(1), qty: z.number().int().positive() })).min(1),
});
type CreateOrderBody = z.infer<typeof CreateOrderBody>;

// 2) Generic validation middleware that narrows req.body
const validateBody = <S extends z.ZodTypeAny>(schema: S): RequestHandler =>
  (req, _res, next) => {
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) return next(new ValidationError(parsed.error.flatten()));
    req.body = parsed.data;              // replaced with validated + stripped data
    next();
  };

// 3) Typed handler: Request<Params, ResBody, ReqBody, Query>
type CreateOrderRes = { orderId: string };
const createOrder = async (
  req: Request<{}, CreateOrderRes, CreateOrderBody>,
  res: Response<CreateOrderRes>,
): Promise<void> => {
  const order = await orderService.create(req.body);    // req.body typed
  res.status(201).json({ orderId: order.id });
};

const app = express();
app.use(express.json({ limit: '100kb' }));
app.post('/orders', validateBody(CreateOrderBody), createOrder);

// 4) Central error handler (4 args): Express recognizes by arity
app.use((err: unknown, req: Request, res: Response, _next: NextFunction) => {
  if (err instanceof AppError) return res.status(err.status).json({ error: err.code, message: err.message });
  req.log?.error({ err }, 'unhandled');                 // log full error internally
  res.status(500).json({ error: 'INTERNAL', message: 'Something went wrong' });
});
```

**Key points**

- `Request` generics are only **compile-time claims**, so validation middleware is what makes them true.
- Augment `Express.Request` (see 2.12) for `req.user`, but remember it's optional on routes without auth middleware. Consider a type-narrowed `AuthedRequest` instead for authenticated handlers.
- Express 4 does not catch rejected promises from async handlers → use a wrapper or Express 5 (which does). Fastify/NestJS/Hono have built-in schema/type integration.
- Alternative stacks: **Fastify** with TypeBox/JSON Schema (type + validation + serialization performance), **tRPC** (end-to-end types with no codegen), **NestJS** (DI, decorators, modular structure).

---

## 2.16 Designing Reusable, Scalable, Type-Safe Backend Architectures

### 🏗️ Q17. How do you structure a type-safe layered backend in TypeScript?

```mermaid
flowchart LR
    HTTP[Controller / Route<br/>parse + validate DTO] --> SVC[Service / Use-case<br/>business rules]
    SVC --> REPO[Repository interface<br/>domain-oriented]
    REPO --> IMPL[Repository impl<br/>Prisma/Knex/Mongoose]
    SVC --> PORT[Ports: Mailer, PaymentGateway, Clock]
    PORT --> ADP[Adapters]
```

**Principles**

1. **Validate at the edge, trust inside.** Parse unknown input into domain types once (Zod/Valibot). Inside the domain, types are trustworthy.
2. **Separate DTOs, domain entities and persistence models.** Avoid leaking DB types (e.g. ORM entities) through the API.
3. **Make illegal states unrepresentable** using discriminated unions rather than boolean flags (`status: 'pending' | 'paid'` with matching data).
4. **Errors as types for expected failures** (`Result<T,E>`), exceptions for programmer/infrastructure errors; a base `AppError` hierarchy with `code`, `status`, `isOperational`.
5. **Dependency injection via constructor parameters** and interfaces (ports) to enable testing without mocking modules.
6. **Config as a validated, typed object** created once at startup:

```ts
const Env = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']),
  PORT: z.coerce.number().default(3000),
  DATABASE_URL: z.string().url(),
  REDIS_URL: z.string().url(),
  JWT_PUBLIC_KEY: z.string(),
});
export const env = Env.parse(process.env);       // crash fast at startup if misconfigured
```

7. **Branded IDs** and **value objects** (`Money`, `Email`) for domain correctness.
8. **Shared contracts** in a monorepo package (`@acme/contracts`) with Zod schemas shared by API and clients.

**Follow-up Questions**

- How would you share types between services safely? (Versioned schemas, OpenAPI/JSON Schema/Protobuf generation, contract tests; not importing internal types across services.)
- How do you keep compile times manageable in a large monorepo? (Project references, `isolatedModules`, SWC/esbuild for build, `tsc --noEmit` in CI, avoiding deeply recursive types.)

---
