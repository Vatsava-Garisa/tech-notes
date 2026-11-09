# Chapter 4 — Backend Engineering and API Development

## 4.1 REST Design Principles, HTTP Methods, Status Codes, Headers

### 🔥 Q1. What makes an API "RESTful"? What are best practices?

**Answer** REST is an architectural style (Fielding) with constraints: **client–server, stateless, cacheable, uniform interface** (resources identified by URIs, manipulated via representations, self-descriptive messages, HATEOAS), **layered system**, optional code-on-demand. In practice "REST API" means resource-oriented HTTP+JSON APIs; true HATEOAS is rare.

**Best practices**

- **Nouns, not verbs**; plural collections: `GET /orders`, `GET /orders/42`, `POST /orders`, `PATCH /orders/42`. Sub-resources: `/orders/42/items`. For actions that don't map to CRUD, model as a resource or sub-resource: `POST /orders/42/cancellation`, `POST /payments/{id}/refunds`.
- **Stateless**: every request carries all the info needed (auth token); no server-side session dependence in the API tier (or session in shared store).
- Proper **status codes** and a **consistent error format** (RFC 9457 _Problem Details_: `type`, `title`, `status`, `detail`, `instance`).
- **Idempotency** semantics of methods respected.
- **Pagination, filtering, sorting** on collections.
- **Versioning** and backward-compatible evolution (additive changes).
- **Content negotiation** (`Accept`, `Content-Type`), **ISO 8601 UTC timestamps**, consistent naming (camelCase or snake_case; never mix).
- **Don't expose DB internals** (surrogate IDs are fine; avoid sequential IDs if enumeration is a risk → UUIDv7/ULID).
- **Security**: HTTPS only, authN/authZ on every route, rate limiting.
- **Documentation**: OpenAPI 3.x as source of truth; generate clients/validators.

### 🔥 Q2. HTTP methods: safe, idempotent, cacheable

|Method|Purpose|Safe|Idempotent|Body|Cacheable|
|---|---|---|---|---|---|
|GET|Read|✅|✅|no|✅|
|HEAD|Headers only|✅|✅|no|✅|
|OPTIONS|Capabilities / CORS preflight|✅|✅|no|no|
|POST|Create / non-idempotent action|❌|❌|yes|rarely|
|PUT|**Replace** whole resource (or create at known URI)|❌|✅|yes|no|
|PATCH|**Partial** update|❌|❌ _(depends: JSON Merge Patch usually is, JSON Patch `add` to array is not)_|yes|no|
|DELETE|Remove|❌|✅|optional|no|

_Idempotent_ = N identical requests have the same **server-side effect** as one (response may differ: a second `DELETE` returns 404).

**PUT vs PATCH vs POST:** PUT sends the full representation (missing fields get cleared/defaulted), PATCH sends only changes, POST creates under a collection and the server assigns the ID.

### 🔥 Q3. Status codes to know cold

|Range|Codes (and when)|
|---|---|
|**2xx**|`200` OK · `201` Created (+`Location`) · `202` Accepted (async processing; return a status URL) · `204` No Content (successful DELETE/PUT without body) · `206` Partial Content (Range requests)|
|**3xx**|`301` Moved Permanently · `302/307` temporary redirect (307/308 preserve method) · `304` Not Modified (conditional GET)|
|**4xx**|`400` Bad Request (malformed) · `401` Unauthorized (**unauthenticated**; send `WWW-Authenticate`) · `403` Forbidden (authenticated but not allowed) · `404` Not Found (also used to hide existence) · `405` Method Not Allowed · `406` · `409` Conflict (duplicate, version conflict) · `410` Gone · `412` Precondition Failed (ETag/If-Match) · `413` Payload Too Large · `415` Unsupported Media Type · `422` Unprocessable Content (semantic validation) · `428` Precondition Required · `429` Too Many Requests (+`Retry-After`)|
|**5xx**|`500` Internal Error · `501` · `502` Bad Gateway (invalid upstream response) · `503` Service Unavailable (+`Retry-After`; overload/maintenance) · `504` Gateway Timeout (upstream didn't answer)|

**Common confusion:** `401` vs `403`; `400` vs `422`; `PUT` returning `201` vs `200`; using `200` with `{ "error": ... }` bodies (breaks clients, monitoring, caches: don't).

### 🔥 Q4. Important HTTP headers

|Category|Headers|
|---|---|
|Content|`Content-Type`, `Content-Length`, `Content-Encoding` (gzip/br), `Accept`, `Accept-Encoding`, `Accept-Language`|
|Caching|`Cache-Control` (`max-age`, `s-maxage`, `no-store`, `no-cache`, `private`/`public`, `immutable`, `stale-while-revalidate`), `ETag`, `If-None-Match`, `Last-Modified`, `If-Modified-Since`, `Vary`|
|Auth|`Authorization: Bearer <token>`, `WWW-Authenticate`, `Set-Cookie`, `Cookie`|
|CORS|`Origin`, `Access-Control-Allow-Origin/Methods/Headers/Credentials/Max-Age`, `Access-Control-Expose-Headers`|
|Security|`Strict-Transport-Security`, `Content-Security-Policy`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, `X-Frame-Options`/`frame-ancestors`|
|Rate limit|`Retry-After`, `RateLimit-*` (IETF draft) / `X-RateLimit-*`|
|Tracing|`X-Request-Id`, `traceparent` (W3C Trace Context)|
|Misc|`Location`, `Idempotency-Key`, `Range`/`Content-Range`, `Forwarded`/`X-Forwarded-For` (trust only from known proxies: `app.set('trust proxy', ...)`)|

---

## 4.2 HTTP/1.1 vs HTTP/2 vs HTTP/3; HTTP vs HTTPS

### 🔥 Q5. HTTP versions compared

| |HTTP/1.1|HTTP/2|HTTP/3|
|---|---|---|---|
|Transport|TCP|TCP (+TLS in practice)|**QUIC over UDP** (TLS 1.3 built in)|
|Framing|Text|**Binary frames, streams multiplexed on one connection**|Binary, multiplexed streams|
|Head-of-line (HOL) blocking|At HTTP level (one request at a time per connection; browsers open ~6 connections)|Solved at HTTP level, **but TCP-level HOL remains** (one lost packet stalls all streams)|**Solved**: lost packet only blocks its own stream|
|Header compression|none|HPACK|QPACK|
|Server push|no|yes (deprecated/removed in browsers)|rarely|
|Connection setup|TCP + TLS handshakes (2–3 RTT)|same|1-RTT, 0-RTT resumption; **connection migration** (Wi-Fi ↔ cellular)|
|Keep-alive|yes|single long-lived|yes|

**Practical notes:** terminate HTTP/2/3 at CDN/load balancer; internal hops are often HTTP/1.1 or gRPC (HTTP/2). Node supports `http2` module; Node doesn't ship stable native HTTP/3 server, so use a proxy (nginx, Envoy, Cloudflare). gRPC requires HTTP/2.

### 🔥 Q6. HTTP vs HTTPS, and how does the TLS handshake work?

- **HTTPS = HTTP over TLS**: provides **confidentiality** (encryption), **integrity** (MAC/AEAD), **authentication** of the server (certificate chain verified against CA trust store).
- **TLS 1.3 handshake (simplified):** `ClientHello` (supported ciphers, key share) → `ServerHello` + certificate + key share + `Finished` → both derive session keys via (EC)DHE (**forward secrecy**) → encrypted application data. 1 round trip; session resumption/0-RTT reduces further.
- **mTLS**: client also presents a certificate (service-to-service auth, zero-trust).
- HSTS forces HTTPS; certificate lifecycle automation (ACME/Let's Encrypt, cert-manager); terminate TLS at LB vs end-to-end (re-encrypt) depending on compliance.

---

## 4.3 Authentication vs Authorization; JWT, Sessions, Access/Refresh Tokens

### 🔥 Q7. AuthN vs AuthZ

- **Authentication (AuthN):** _who are you?_ (password, OTP, passkey/WebAuthn, SSO).
- **Authorization (AuthZ):** _what are you allowed to do?_ Models: **RBAC** (roles), **ABAC** (attributes/policies), **ReBAC** (relationships, e.g. Zanzibar/OpenFGA), **ACLs**, scopes (OAuth).
- Enforce authZ **server-side on every request and at object level** (prevents **BOLA/IDOR**, #1 in OWASP API Top 10): `GET /orders/42` must check order 42 belongs to the caller/tenant.

### 🔥 Q8. Session-based auth vs JWT

| |**Server-side session**|**JWT (stateless token)**|
|---|---|---|
|State|Session ID in cookie → server looks up store (Redis)|Claims inside signed token; server verifies signature|
|Revocation|**Easy** (delete session)|Hard (needs denylist, short TTL, or token versioning)|
|Scalability|Needs shared store|No lookup (but you usually still hit DB for user state)|
|Size|tiny cookie|larger header on every request|
|Cross-domain / mobile / microservices|awkward|natural (bearer)|
|XSS/CSRF|Cookie → CSRF risk (mitigate SameSite/CSRF tokens); HttpOnly protects from XSS theft|Token in JS storage → XSS theft risk; in HttpOnly cookie → CSRF again|
|Best for|Traditional web apps/BFF|APIs, service-to-service, short-lived delegated access|

**JWT anatomy:** `base64url(header).base64url(payload).signature`. Header: `alg`, `kid`. Claims: `iss`, `sub`, `aud`, `exp`, `iat`, `nbf`, `jti`, plus custom. **JWTs are signed, not encrypted** (JWS); anyone can read them. Don't put secrets/PII inside.

**JWT pitfalls (very commonly probed)**

1. **`alg: none`** and **algorithm confusion** (RS256 public key used as HS256 secret) → _always pin the allowed algorithms_ on verify.
2. Not validating `exp`, `aud`, `iss`.
3. Long-lived access tokens; no revocation story.
4. Storing in `localStorage` (XSS).
5. Using symmetric HS256 across many services (every verifier can forge) → use **asymmetric (RS256/ES256/EdDSA)** with a JWKS endpoint and `kid` rotation.

### 🔥 Q9. Access tokens, refresh tokens and rotation: design it.

```mermaid
sequenceDiagram
    participant C as Client
    participant A as Auth Service
    participant API as Resource API
    C->>A: POST /login (credentials)
    A-->>C: access token (JWT, 5–15 min) + refresh token (opaque, HttpOnly cookie)
    C->>API: Authorization: Bearer access
    API-->>C: 200
    Note over C,API: access token expires
    C->>A: POST /refresh (refresh cookie)
    A->>A: validate, ROTATE: invalidate old, issue new refresh (same family)
    A-->>C: new access + new refresh
    Note over A: If an OLD refresh token is reused → theft detected → revoke the whole token family
```

**Design details**

- Access token short-lived; refresh token **opaque random** (≥128-bit) stored **hashed** in DB/Redis with `userId`, `family`, `expiresAt`, device info.
- **Rotation + reuse detection** limits damage of stolen refresh tokens.
- Logout = revoke refresh token (and optionally add access-token `jti` to a short TTL denylist).
- Web: refresh token in `HttpOnly; Secure; SameSite=Strict|Lax; Path=/auth/refresh` cookie; keep access token in memory.
- Password change / suspicious activity → revoke all families.

```ts
// Verify with pinned algorithm and claim checks (jose library)
import { jwtVerify, createRemoteJWKSet } from 'jose';
const JWKS = createRemoteJWKSet(new URL('https://auth.example.com/.well-known/jwks.json'));

export async function authenticate(req, _res, next) {
  try {
    const token = req.headers.authorization?.match(/^Bearer (.+)$/)?.[1];
    if (!token) throw new AppError('Missing token', { status: 401, code: 'UNAUTHENTICATED' });
    const { payload } = await jwtVerify(token, JWKS, {
      algorithms: ['RS256'], issuer: 'https://auth.example.com', audience: 'orders-api', clockTolerance: 5,
    });
    req.user = { id: payload.sub!, roles: (payload.roles as string[]) ?? [] };
    next();
  } catch (e) { next(e instanceof AppError ? e : new AppError('Invalid token', { status: 401, code: 'UNAUTHENTICATED' })); }
}

export const requireRole = (...roles: string[]) => (req, _res, next) =>
  roles.some(r => req.user?.roles.includes(r)) ? next() : next(new AppError('Forbidden', { status: 403, code: 'FORBIDDEN' }));
```

**Password storage:** **argon2id** (preferred) or bcrypt (cost ≥ 10–12) / scrypt; unique salt per password (built into the hashes), optional pepper; never fast hashes (SHA-256/MD5). Run hashing off the event loop (native bindings use the thread pool, or a worker).

---

## 4.4 OAuth 2.0 and OpenID Connect

### 🔥 Q10. Explain OAuth 2.0 and OIDC, and the Authorization Code + PKCE flow.

**Answer**

- **OAuth 2.0** is an **authorization (delegation)** framework: lets an app get **limited access** to a resource on a user's behalf without seeing their password. Produces **access tokens** (+ optional refresh tokens) with **scopes**.
- **OpenID Connect (OIDC)** is an **authentication layer on top of OAuth 2.0**: adds an **ID token** (a JWT proving _who the user is_: `sub`, `email`, `nonce`...), the `openid` scope, `/userinfo` endpoint, discovery (`/.well-known/openid-configuration`).

|Role|Meaning|
|---|---|
|Resource Owner|the user|
|Client|the app|
|Authorization Server|issues tokens (Auth0, Keycloak, Okta, Cognito, Entra)|
|Resource Server|the API|

**Grant types**

|Flow|Use|Notes|
|---|---|---|
|**Authorization Code + PKCE**|Web, SPA, mobile (**default recommendation**)|PKCE binds the code to the client: protects against code interception|
|Client Credentials|Machine-to-machine|No user|
|Device Code|TVs/CLI||
|Refresh Token|Renew access|Rotate; sender-constrain if possible|
|~~Implicit~~, ~~Password (ROPC)~~|**Deprecated/discouraged**||

```mermaid
sequenceDiagram
    participant U as User/Browser
    participant C as Client App
    participant AS as Authorization Server
    participant RS as Resource API
    C->>C: generate code_verifier, code_challenge = S256(verifier), state
    C->>AS: GET /authorize?response_type=code&client_id&redirect_uri&scope=openid profile&state&code_challenge
    AS->>U: login + consent
    AS-->>C: redirect with ?code=...&state=...
    C->>AS: POST /token (code, code_verifier, client_id, redirect_uri)
    AS-->>C: access_token, id_token, refresh_token
    C->>RS: Authorization: Bearer access_token
```

**Security checklist:** validate `state` (CSRF), exact `redirect_uri` matching, validate ID token signature/`iss`/`aud`/`exp`/`nonce`, short-lived codes, never use access tokens as proof of authentication (use the ID token), treat scopes as coarse permission, use **audience**-restricted tokens, introspect opaque tokens (RFC 7662) or verify JWT locally.

**Follow-up:** _"Why not just use JWT for login?"_: you'd be re-implementing an identity provider (MFA, password reset, lockout, social login, token rotation); buy/use IdP unless there is a strong reason.

---

## 4.5 Cookies, CORS, CSRF

### 🔥 Q11. Cookie attributes

|Attribute|Purpose|
|---|---|
|`HttpOnly`|Not accessible to JS → mitigates XSS token theft|
|`Secure`|Only over HTTPS|
|`SameSite=Strict/Lax/None`|Controls cross-site sending; `Lax` = default in modern browsers (sent on top-level GET navigations); `None` requires `Secure`|
|`Domain` / `Path`|Scope; omitting `Domain` = host-only (more secure)|
|`Max-Age` / `Expires`|Lifetime; session cookie if absent|
|`__Host-` prefix|Requires `Secure`, `Path=/`, no `Domain`: strongest binding|
|`Partitioned` (CHIPS)|Third-party cookie partitioning|

### 🔥 Q12. CORS: what is it and what is a preflight?

**Answer** The **Same-Origin Policy** stops a page at origin A from _reading_ responses from origin B (origin = scheme + host + port). **CORS** is a protocol that lets server B _opt in_ via response headers. It is enforced by **browsers**, not servers, and it is **not** a security mechanism against non-browser clients (curl ignores it).

- **Simple requests** (GET/HEAD/POST with safe headers and content types `application/x-www-form-urlencoded`, `multipart/form-data`, `text/plain`) → sent directly; browser checks `Access-Control-Allow-Origin` on the response.
- **Preflighted requests** (methods like PUT/PATCH/DELETE, `Content-Type: application/json`, custom headers like `Authorization`) → browser first sends `OPTIONS` with `Origin`, `Access-Control-Request-Method`, `Access-Control-Request-Headers`; server must reply with `Access-Control-Allow-Origin/Methods/Headers` (cache with `Access-Control-Max-Age`).
- With credentials (`fetch(..., { credentials: 'include' })`) the server must send `Access-Control-Allow-Credentials: true` and a **specific origin** (not `*`), plus `Vary: Origin`.

```js
import cors from 'cors';
const allowed = new Set(['https://app.example.com', 'https://admin.example.com']);
app.use(cors({
  origin: (origin, cb) => (!origin || allowed.has(origin)) ? cb(null, true) : cb(new Error('CORS blocked')),
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
  allowedHeaders: ['Content-Type', 'Authorization', 'Idempotency-Key'],
  maxAge: 600,
}));
```

**Pitfalls:** reflecting any `Origin` with credentials = vulnerability; forgetting `Vary: Origin` causes cache poisoning; CORS errors that are really 500s/401s on the OPTIONS request (auth middleware before CORS middleware).

### 🔥 Q13. CSRF: what is it and how do you prevent it?

**Answer** Cross-Site Request Forgery tricks a logged-in user's browser into sending a state-changing request to your site; the browser **automatically attaches cookies**. Only affects **cookie-based (ambient) authentication**. Bearer tokens in `Authorization` headers (set by JS) are not auto-attached, so they aren't CSRF-prone (but are XSS-prone if stored in JS-accessible storage).

**Defenses (layered)**

1. `SameSite=Lax/Strict` cookies (baseline).
2. **Synchronizer token** (per-session token in form/header validated server-side) or **double-submit cookie** (signed).
3. Verify `Origin`/`Referer` headers on state-changing requests.
4. Require custom header (e.g. `X-Requested-With`), which forces preflight for cross-origin.
5. Don't mutate state with GET.
6. Re-authentication for sensitive actions.

---

## 4.6 Rate Limiting, Throttling, API Versioning

### 🔥 Q14. Rate-limiting algorithms and where to apply them

|Algorithm|How|Pros|Cons|
|---|---|---|---|
|**Fixed window**|Counter per time bucket|Simple, cheap|Burst at window boundary (2× limit)|
|**Sliding window log**|Store timestamps, count within window|Accurate|Memory heavy|
|**Sliding window counter**|Weighted blend of current+previous windows|Cheap + smooth|Approximate|
|**Token bucket**|Tokens refill at rate r up to capacity b; each request consumes|Allows bursts, smooth average; widely used|Needs atomic state|
|**Leaky bucket**|Queue drained at constant rate|Smooths output|Adds latency/queue|
|**Concurrency limit**|Max in-flight requests|Protects resources directly||

**Where:** edge (CDN/WAF), API gateway, per-service in-app middleware, per-dimension (IP, user, API key, tenant, route). **Return `429` + `Retry-After`.** For multi-instance deployments counters live in **Redis** with atomic ops (Lua/`INCR`+`EXPIRE`/`EVALSHA`). Implementations: Chapter 8.

**Rate limiting vs throttling vs load shedding:** _rate limit_ rejects excess per client; _throttle_ slows/queues; _load shedding_ drops work globally when overloaded (prioritize critical traffic, return 503 early).

### 🔥 Q15. API versioning strategies

|Strategy|Example|Pros|Cons|
|---|---|---|---|
|URI path|`/v1/orders`|Explicit, cacheable, easy routing|URL churn|
|Header|`Accept: application/vnd.acme.v2+json` / custom `API-Version`|Clean URLs|Harder to test/cache; `Vary` needed|
|Query|`?version=2`|Easy|Pollutes cache keys|
|Date-based (Stripe)|`Stripe-Version: 2024-06-20`|Granular, per-client pinning|Needs transformation layer|

**Senior view:** prefer **evolving without breaking** (additive fields, tolerant readers, feature flags, deprecation headers `Deprecation`/`Sunset`) and cut a new major version only for breaking changes. Maintain at most 2–3 versions; share business logic and version only the transport DTOs/mappers.

---

## 4.7 Pagination, Filtering, Sorting

### 🔥 Q16. Offset vs cursor (keyset) pagination

| |Offset/limit|Cursor/keyset|
|---|---|---|
|Query|`LIMIT 20 OFFSET 100000`|`WHERE (created_at, id) < ($1, $2) ORDER BY created_at DESC, id DESC LIMIT 20`|
|Performance|**O(offset)**: DB scans and discards rows|**O(log n)** with index, constant at depth|
|Consistency under inserts/deletes|Skips/duplicates items|Stable|
|Random page jump|✅|❌ (next/prev only)|
|Total count|Easy (but `COUNT(*)` is expensive)|Usually omitted|

```ts
// Keyset pagination with an opaque cursor (Postgres)
const decode = (c?: string) => c ? JSON.parse(Buffer.from(c, 'base64url').toString()) : null;
const encode = (o: object) => Buffer.from(JSON.stringify(o)).toString('base64url');

async function listOrders(limit = 20, cursor?: string) {
  const c = decode(cursor);
  const rows = await db.query(
    `SELECT id, created_at, total FROM orders
     WHERE ($1::timestamptz IS NULL OR (created_at, id) < ($1, $2))
     ORDER BY created_at DESC, id DESC
     LIMIT $3`,
    [c?.createdAt ?? null, c?.id ?? null, limit + 1],      // fetch one extra to know if there is a next page
  );
  const hasMore = rows.length > limit;
  const items = rows.slice(0, limit);
  const last = items.at(-1);
  return { items, nextCursor: hasMore && last ? encode({ createdAt: last.created_at, id: last.id }) : null };
}
```

Required: composite index `(created_at DESC, id DESC)`; **tie-breaker** column (unique `id`) to make ordering deterministic. Cap `limit` (e.g. ≤100). **Filtering:** whitelist fields/operators (`?status=paid&createdAfter=...`); never pass raw query to DB. **Sorting:** whitelist sortable columns; index them.

---

## 4.8 Input Validation, Centralized Error Handling, Middleware and Request Lifecycle

### 🔥 Q17. Describe the request lifecycle in an Express/Koa/Fastify-style app. What is middleware?

**Answer** Middleware = functions `(req, res, next)` that form a **chain** (Chain of Responsibility). Each can read/modify `req`/`res`, end the response, or call `next()`/`next(err)`. Order matters.

```mermaid
flowchart LR
    R[Incoming request] --> M1[requestId + logging]
    M1 --> M2[security headers + CORS]
    M2 --> M3[rate limit]
    M3 --> M4[body parser w/ limits]
    M4 --> M5[authentication]
    M5 --> M6[authorization]
    M6 --> M7[validation]
    M7 --> H[route handler → service → repo]
    H --> RES[response]
    M5 -. error .-> EH[error handler]
    M7 -. error .-> EH
    H -. error .-> EH
    EH --> RES
```

**Validation:** at the boundary with schema libs (Zod, Joi, Valibot, AJV/TypeBox in Fastify): validate `body`, `params`, `query`, `headers`; **reject unknown fields** (mass assignment), coerce types explicitly, enforce limits (string length, array size); **sanitize output** (encode) not just input.

**Centralized error handling**

- One place to convert errors → HTTP responses (see 2.15).
- Consistent error envelope: `{ "type": "...", "title": "...", "status": 422, "code": "VALIDATION", "requestId": "...", "errors": [{ "field": "email", "message": "..." }] }`.
- Map domain errors → status codes in the edge layer only; domain code should not know about HTTP.
- Log with severity: 4xx = info/warn (client fault), 5xx = error + alert.

**Koa/Fastify comparison**

| |Express|Koa|Fastify|
|---|---|---|---|
|Middleware style|`next()` callback|`async (ctx, next)` onion model (`await next()` allows post-processing)|Hooks (`onRequest`, `preHandler`, `onSend`...) + plugins/encapsulation|
|Validation/serialization|external|external|**built-in JSON-Schema**, fast serialization|
|Performance|baseline|similar|typically notably faster|
|Async errors|Express 5 handles rejected promises; 4 doesn't|native|native|

**Follow-up:** _Why does the error handler need 4 parameters?_ Express identifies error middleware by function arity. _What if you forget `next()`?_ Request hangs until timeout. _What if you call `next()` after sending a response?_ "Cannot set headers after they are sent" error.

---

## 4.9 Idempotency

### 🔥 Q18. What is idempotency and how do you make a `POST /payments` endpoint idempotent?

**Answer** An operation is **idempotent** if repeating it produces the same effect as performing it once. Networks are unreliable (timeouts, retries, double clicks, at-least-once queues), so any retried write must be safe. HTTP `PUT`/`DELETE` are idempotent by definition; `POST` is not, so we add an **`Idempotency-Key`** header (client-generated UUID) and store the outcome keyed by it.

**How It Works**

1. Client sends `Idempotency-Key: <uuid>` with the request.
2. Server atomically **claims** the key (`INSERT ... ON CONFLICT DO NOTHING` or Redis `SET key NX EX`) storing `status=in_progress`, a **hash of the request payload**, and the user/tenant.
3. Process the operation and persist the result (status code + body) with the key, in the **same DB transaction** as the business write when possible.
4. A repeat with the same key: if `completed` → **replay the stored response**; if `in_progress` → `409`/`425`/wait; if payload hash differs → `422` (key reuse with different payload).
5. Keys expire after a TTL (e.g. 24 h).

```ts
async function idempotent(req, res, next) {
  const key = req.header('Idempotency-Key');
  if (!key) return next(new AppError('Idempotency-Key required', { status: 400 }));
  const fingerprint = sha256(`${req.user.id}:${req.method}:${req.path}:${stableStringify(req.body)}`);

  const claimed = await db.query(
    `INSERT INTO idempotency_keys (key, user_id, fingerprint, status)
     VALUES ($1,$2,$3,'in_progress') ON CONFLICT (user_id, key) DO NOTHING RETURNING key`,
    [key, req.user.id, fingerprint],
  );
  if (claimed.rowCount === 0) {
    const { fingerprint: fp, status, response_code, response_body } =
      (await db.query(`SELECT * FROM idempotency_keys WHERE user_id=$1 AND key=$2`, [req.user.id, key])).rows[0];
    if (fp !== fingerprint) return next(new AppError('Key reused with different payload', { status: 422 }));
    if (status === 'in_progress') return next(new AppError('Request in progress', { status: 409 }));
    return res.status(response_code).json(response_body);                  // replay
  }
  // capture response and save it
  const json = res.json.bind(res);
  res.json = (body) => {
    db.query(`UPDATE idempotency_keys SET status='completed', response_code=$3, response_body=$4 WHERE user_id=$1 AND key=$2`,
             [req.user.id, key, res.statusCode, body]).catch(logger.error);
    return json(body);
  };
  next();
}
```

**Alternatives for consumers/internal operations**

- **Natural idempotency**: `UPDATE ... SET status='paid' WHERE id=? AND status='pending'`.
- **Unique constraints** on business keys (`UNIQUE(order_id, payment_attempt)`).
- **Processed-message table** (inbox pattern) for queue consumers: `INSERT INTO processed_events(event_id) ... ON CONFLICT DO NOTHING`, skip if not inserted.
- **Optimistic concurrency / versioning** (`version` column or `If-Match` ETag).

**Follow-up Questions**

- What if the server crashes after charging the card but before saving the response? (Pass the same idempotency key to the payment provider (Stripe supports it), reconcile via webhooks/background job, make the `in_progress` state expire into a recovery check.)
- Idempotency vs exactly-once? (Exactly-once _delivery_ is impossible in general; **at-least-once delivery + idempotent processing = effectively-once**.)

---

## 4.10 WebSockets vs Server-Sent Events vs Long Polling

### 🔥 Q19. Compare real-time transports

| |**Short polling**|**Long polling**|**SSE**|**WebSocket**|
|---|---|---|---|---|
|Direction|client→server pulls|client pulls, server holds|**server→client** only|**full duplex**|
|Protocol|HTTP|HTTP|HTTP (`text/event-stream`)|Upgrade from HTTP to WS (own framing)|
|Reconnect|n/a|manual|**automatic** with `Last-Event-ID`|manual (use client libs)|
|Proxy/firewall friendliness|best|good|good (but watch proxy buffering)|sometimes blocked/timeouts|
|Overhead|high (headers per request)|medium|low|lowest per message|
|Binary|✅|✅|❌ (text)|✅|
|HTTP/2 multiplexing|✅|✅|✅ (avoids 6-connection limit)|separate connection (WS over h2 exists but less common)|
|Use cases|rare updates|legacy fallback|notifications, live dashboards, LLM token streaming, progress|chat, collaborative editing, games, trading|

```js
// SSE endpoint (Express)
app.get('/events', (req, res) => {
  res.set({ 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', Connection: 'keep-alive', 'X-Accel-Buffering': 'no' });
  res.flushHeaders();
  const send = (event, data, id) => res.write(`id: ${id}\nevent: ${event}\ndata: ${JSON.stringify(data)}\n\n`);
  const hb = setInterval(() => res.write(': ping\n\n'), 25_000);    // heartbeat to keep proxies from closing
  const unsub = bus.subscribe(req.user.id, (evt) => send(evt.type, evt.payload, evt.id));
  req.on('close', () => { clearInterval(hb); unsub(); });
});
```

**Scaling WebSockets (the senior part)**

- Connections are **stateful and long-lived**: each holds memory + a file descriptor (tune `ulimit -n`, kernel `somaxconn`, ephemeral ports).
- Horizontal scale needs **cross-node fan-out**: Redis Pub/Sub / Redis Streams / NATS / Kafka (e.g. `socket.io-redis-adapter`). Presence and room membership in Redis.
- Load balancer must support WS upgrades and long idle timeouts; **sticky sessions** needed for Socket.IO's polling fallback.
- **Heartbeats/ping-pong** to detect dead peers; **backpressure** (`ws.bufferedAmount`), message size limits, per-connection rate limits.
- **Auth:** validate at handshake (token in query/subprotocol/cookie; headers can't be set by browser `WebSocket` API), re-validate periodically, and authorize per message/room.
- **Reconnection with exponential backoff + jitter** on client; after a deploy all clients reconnect at once (thundering herd), so drain gradually.
- Delivery semantics: WS has no built-in ack/ordering across reconnects. Add message IDs, acks, and "replay since id".

---

## 4.11 File Uploads and Streaming

### 🔥 Q20. How do you handle large file uploads in a Node.js backend?

|Approach|How|Trade-offs|
|---|---|---|
|**Buffer in memory** (`multer.memoryStorage`)|Whole file in RAM|Simple; **OOM risk**, only for tiny files|
|**Stream to disk/object store** (busboy / `multer` disk, `formidable`)|Piped as it arrives|Bounded memory; server still carries the bytes|
|**Pre-signed URL (direct-to-S3/GCS)** ✅|API returns a short-lived signed URL; client uploads straight to storage|Offloads bandwidth/CPU from your API; need post-upload validation/events|
|**Resumable/multipart upload** (S3 multipart, tus.io, GCS resumable)|Chunked parts, retry per part|Needed for large (GB) files/flaky networks|

```mermaid
sequenceDiagram
    participant C as Client
    participant API as API
    participant S3 as Object Storage
    participant Q as Queue
    participant W as Worker
    C->>API: POST /uploads {filename, size, contentType}
    API->>API: validate (auth, size/type limits), create upload record (status=pending)
    API-->>C: presigned URL(s) + uploadId
    C->>S3: PUT file (direct, multipart for large)
    S3-->>Q: ObjectCreated event
    Q->>W: process (virus scan, thumbnail, transcode)
    W->>API: update status=ready
    C->>API: GET /uploads/{id} (poll) or receive SSE/WS notification
```

```ts
// Streaming upload with busboy: constant memory, size limit, direct pipe to S3
import busboy from 'busboy';
import { Upload } from '@aws-sdk/lib-storage';

app.post('/upload', (req, res, next) => {
  const bb = busboy({ headers: req.headers, limits: { fileSize: 100 * 1024 * 1024, files: 1 } });
  bb.on('file', (name, file, info) => {
    if (!['image/png', 'image/jpeg'].includes(info.mimeType)) { file.resume(); return next(new AppError('Unsupported type', { status: 415 })); }
    const key = `uploads/${crypto.randomUUID()}`;                // never trust client filename
    const upload = new Upload({ client: s3, params: { Bucket, Key: key, Body: file, ContentType: info.mimeType } });
    file.on('limit', () => upload.abort());                      // size exceeded
    upload.done().then(() => res.status(201).json({ key })).catch(next);
  });
  req.pipe(bb);
});
```

**Security & correctness checklist**

- Enforce **size limits** at the proxy (nginx `client_max_body_size`) and the app; validate **magic bytes** (not just extension/`Content-Type`); store outside web root / on object storage; randomize names; **virus scan**; strip EXIF; set `Content-Disposition: attachment` on download; serve through CDN with signed URLs.
- **Checksums** (Content-MD5/SHA-256) to ensure integrity; handle **abandoned multipart uploads** with lifecycle rules.
- **Downloads:** stream with `pipeline`, support `Range` requests for resumable download/video seeking.

---

## 4.12 Logging, Monitoring, Observability

### 🔥 Q21. Monitoring vs observability; the three pillars; what to instrument?

**Answer** **Monitoring** answers known questions (dashboards/alerts on predefined metrics). **Observability** lets you ask **new questions** about system behavior from its telemetry, without shipping new code. Pillars: **logs, metrics, traces** (+ profiles, events).

|Pillar|Purpose|Tooling|
|---|---|---|
|**Logs**|Discrete events with context|`pino` (fast JSON logger) → Loki/ELK/CloudWatch|
|**Metrics**|Aggregated numbers over time (cheap, alertable)|Prometheus (`prom-client`), StatsD, Datadog|
|**Traces**|A request's journey across services (spans)|**OpenTelemetry** → Jaeger/Tempo/Datadog/Honeycomb|

**What to measure**

- **RED** (request-driven services): **R**ate, **E**rrors, **D**uration (use histograms; alert on p95/p99, not average).
- **USE** (resources): **U**tilization, **S**aturation, **E**rrors for CPU, memory, DB connections, queue depth.
- **Golden signals** (Google SRE): latency, traffic, errors, saturation.
- Node-specific: event loop delay/utilization, heap used, GC pause, active handles, DB pool wait count, queue lag.
- **SLIs/SLOs/error budgets**: e.g. "99.9% of requests < 300 ms over 30 days"; alert on **burn rate**, not on single spikes.

**Structured logging practices**

- JSON logs with `level`, `timestamp`, `service`, `env`, `requestId`/`traceId`, `userId` (if allowed), `durationMs`, `err` (with stack and cause).
- **Correlation IDs** propagated via headers (`traceparent`) and `AsyncLocalStorage`.
- **Redact** secrets/PII (`pino({ redact: ['req.headers.authorization', '*.password'] })`).
- Levels: `fatal/error/warn/info/debug/trace`; sample noisy debug logs; don't log in tight loops; never `console.log` synchronously in hot paths at scale (stdout can block when piped).
- Log **at boundaries** (request in/out, external calls, job start/finish), and log an error **once** where handled (avoid duplicate logging up the stack).

```ts
import pino from 'pino';
export const logger = pino({
  level: process.env.LOG_LEVEL ?? 'info',
  redact: { paths: ['req.headers.authorization', 'req.headers.cookie', '*.password', '*.token'], censor: '[REDACTED]' },
  base: { service: 'orders-api', env: process.env.NODE_ENV },
});
// Prometheus histogram for request duration
import client from 'prom-client';
const httpDuration = new client.Histogram({ name: 'http_request_duration_seconds', help: 'duration', labelNames: ['method', 'route', 'status'], buckets: [0.01, 0.05, 0.1, 0.3, 0.5, 1, 2, 5] });
```

**Pitfall:** **high-cardinality labels** (userId, raw URL path with IDs) explode metric storage; label with the **route template** (`/orders/:id`), not the raw path.

---

## 4.13 API Security and the OWASP Top 10

### 🔥 Q22. OWASP Top 10 and OWASP API Security Top 10

**OWASP Top 10 (web, 2021 edition; a newer edition has since been published, so check owasp.org for the current list. The core ideas persist):**

|#|Category|Backend mitigation|
|---|---|---|
|A01|**Broken Access Control**|Deny by default, object-level checks, tenant scoping in every query, test authZ|
|A02|**Cryptographic Failures**|TLS, strong algorithms, no custom crypto, proper key management, hash passwords properly|
|A03|**Injection** (SQL/NoSQL/command/LDAP)|Parameterized queries, ORM safe APIs, schema validation, no shell|
|A04|**Insecure Design**|Threat modeling, abuse-case tests, rate limits, secure defaults|
|A05|**Security Misconfiguration**|Hardened images, disable debug/stack traces, least privilege, headers, CORS allow-list|
|A06|**Vulnerable & Outdated Components**|SCA scanning, lockfiles, patch cadence|
|A07|**Identification & Authentication Failures**|MFA, lockout/rate limiting, session management, no default creds|
|A08|**Software & Data Integrity Failures**|Signed artifacts, CI/CD hardening, safe deserialization, SRI|
|A09|**Logging & Monitoring Failures**|Audit logs, alerting, tamper-evident logs|
|A10|**SSRF**|Egress allow-lists, block metadata IPs (169.254.169.254), validate URLs after DNS resolution|

**OWASP API Security Top 10 (2023) highlights:** API1 **BOLA** (object-level authz) · API2 Broken Authentication · API3 **Broken Object Property Level Authorization** (mass assignment/excessive data exposure) · API4 Unrestricted Resource Consumption · API5 **BFLA** (function-level authz) · API6 Unrestricted Access to Sensitive Business Flows · API7 SSRF · API8 Security Misconfiguration · API9 Improper Inventory Management (zombie/shadow APIs) · API10 Unsafe Consumption of Third-Party APIs.

```ts
// BOLA prevention: scope every query by the owner/tenant
async function getOrder(userId: string, orderId: string) {
  const o = await db.query('SELECT * FROM orders WHERE id=$1 AND user_id=$2', [orderId, userId]);
  if (!o.rows[0]) throw new NotFoundError('Order not found');    // 404 (not 403) avoids leaking existence
  return o.rows[0];
}
// Mass assignment prevention: whitelist via schema, never spread req.body into DB writes
const UpdateProfile = z.object({ displayName: z.string().max(80), bio: z.string().max(500).optional() }).strict();
```

---

## 4.14 HTTP Caching

### 🔥 Q23. Explain HTTP caching: `Cache-Control`, ETag, conditional requests, CDN

- **Freshness:** `Cache-Control: max-age=3600` → serve from cache without contacting the origin. `s-maxage` applies to shared caches (CDN). `public`/`private` (user-specific data must be `private` or `no-store`).
- **Validation:** after expiry the cache sends `If-None-Match: "etag"` / `If-Modified-Since`; the origin replies `304 Not Modified` (no body) → saves bandwidth, still costs a round-trip.
- `no-cache` = _must revalidate before use_ (not "don't cache"); `no-store` = don't store at all.
- `stale-while-revalidate=60`, `stale-if-error=600` improve latency/resilience.
- **Immutable assets:** fingerprinted filenames + `Cache-Control: public, max-age=31536000, immutable`.
- **`Vary`** (e.g. `Vary: Accept-Encoding, Origin`): cache key includes those headers. Overusing (`Vary: Cookie`) kills hit rate.
- **Optimistic concurrency with ETags:** `PUT` with `If-Match: "v3"` → `412 Precondition Failed` if the resource changed (prevents lost updates).
- **Purge/invalidation at CDN:** surrogate keys/tags, versioned URLs.

```js
// ETag + conditional GET in Express (weak ETag auto-generated for res.send/json by default)
app.get('/products/:id', async (req, res) => {
  const p = await getProduct(req.params.id);
  res.set('Cache-Control', 'public, max-age=60, stale-while-revalidate=300');
  res.set('ETag', `"${p.version}"`);
  if (req.fresh) return res.sendStatus(304);       // Express evaluates If-None-Match vs ETag
  res.json(p);
});
```

Application-level caching (Redis, in-memory) is in Chapter 6.

---

## 4.15 Background Jobs, Scheduling, Webhooks

### 🔥 Q24. How do you design background job processing in Node.js?

**Answer** Move slow/unreliable work (emails, image processing, report generation, third-party calls) out of the request path. The API enqueues a job and returns `202 Accepted`; **workers** consume from a durable queue.

```ts
// BullMQ (Redis-backed)
import { Queue, Worker, QueueEvents } from 'bullmq';
const connection = { host: 'redis', port: 6379 };

export const emailQueue = new Queue('email', { connection, defaultJobOptions: {
  attempts: 5, backoff: { type: 'exponential', delay: 2000 },
  removeOnComplete: { age: 3600, count: 1000 }, removeOnFail: { age: 7 * 24 * 3600 },
}});

await emailQueue.add('welcome', { userId }, { jobId: `welcome:${userId}` });   // jobId dedupes (idempotent enqueue)

const worker = new Worker('email', async (job) => {
  await sendEmail(job.data);                         // MUST be idempotent: jobs can run more than once
}, { connection, concurrency: 10, limiter: { max: 50, duration: 1000 } });

worker.on('failed', (job, err) => logger.error({ jobId: job?.id, err }, 'job failed'));
// Graceful: await worker.close() on SIGTERM
```

**Design checklist:** durable broker; **at-least-once** execution → idempotent handlers; **retries with exponential backoff + jitter**; **dead-letter** handling for poison jobs; **visibility timeout/lock renewal** for long jobs; **concurrency + rate limits**; **priorities**; **delayed/scheduled** jobs; **observability** (queue depth, age of oldest job, failure rate); **graceful shutdown**; separate worker deployments scaled on queue lag; **transactional outbox** if the enqueue must be atomic with a DB write (otherwise a crash between commit and enqueue loses the job).

### 🔥 Q25. Cron jobs and scheduling in a multi-instance deployment

**Problem:** `node-cron` in every replica → job runs N times. **Solutions:** (1) Run scheduler as a **single dedicated instance/CronJob** (Kubernetes `CronJob`, cloud scheduler → HTTP/queue); (2) **leader election** / **distributed lock** (Redis `SET NX PX` with fencing, Postgres advisory lock `pg_try_advisory_lock`) so only one instance fires; (3) **repeatable jobs in BullMQ** (single source of truth in Redis); (4) make the job **idempotent** regardless. Also: handle overlaps (skip if previous run still active), time zones/DST (store UTC; cron expression + TZ), missed-run catch-up policy, and monitoring ("dead man's switch" alert if it doesn't run).

```sql
-- Postgres advisory lock: only one replica gets the lock for this job
SELECT pg_try_advisory_lock(hashtext('nightly-report'));   -- true on exactly one session
```

### 🔥 Q26. Webhooks: receiving and sending reliably

**Receiving (e.g. Stripe, GitHub):**

1. **Verify the signature** (HMAC over the **raw body**: parse JSON _after_ verifying; use `express.raw` for this route) + timestamp tolerance to prevent replay; compare with `timingSafeEqual`.
2. **Respond fast** (`2xx` within seconds): persist the event (`INSERT ... ON CONFLICT (event_id) DO NOTHING`), enqueue processing, return `200`. Do heavy work asynchronously.
3. **Idempotent processing** (providers deliver at-least-once, out of order): dedupe by event ID, handle out-of-order via event timestamps/versions or by re-fetching the resource.
4. Return non-2xx only for transient failures you want retried.

```ts
app.post('/webhooks/payments', express.raw({ type: 'application/json' }), async (req, res) => {
  const sig = req.header('x-signature') ?? '';
  const expected = crypto.createHmac('sha256', process.env.WEBHOOK_SECRET!).update(req.body).digest('hex');
  const ok = sig.length === expected.length && crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(expected));
  if (!ok) return res.sendStatus(401);
  const event = JSON.parse(req.body.toString('utf8'));
  const inserted = await db.query('INSERT INTO webhook_events(id, payload) VALUES ($1,$2) ON CONFLICT DO NOTHING RETURNING id', [event.id, event]);
  if (inserted.rowCount) await webhookQueue.add('process', { id: event.id }, { jobId: event.id });
  res.sendStatus(200);
});
```

**Sending webhooks (you are the provider):** per-endpoint signing secret, retries with exponential backoff (e.g. 1m, 5m, 30m, 2h … up to ~3 days), timeout (5–10 s), disable endpoints after sustained failure, delivery logs + manual replay UI, SSRF protection on customer-supplied URLs, ordering is **not** guaranteed (document it), include `event_id`, `created_at`, version.

---
