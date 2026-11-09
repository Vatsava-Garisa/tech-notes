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