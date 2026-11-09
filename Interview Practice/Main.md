# Senior JavaScript / TypeScript / Node.js Backend Interview Guide

> An internal-handbook-style reference for senior (5+ years) backend interviews. Primary stack: **JavaScript, TypeScript, Node.js**, with SQL/NoSQL, Redis, messaging and system design.

---

## How to Use This Guide

1. **First pass (breadth):** read every chapter's "Answer" blocks and the comparison tables.
2. **Second pass (depth):** work through "How It Works", code and "Senior-Level Perspective" blocks. Type out the code; do not just read it.
3. **Third pass (simulation):** cover the answers and speak each answer aloud in 2–3 minutes, then check the follow-ups.
4. **Final week:** use Chapter 10 (rapid-fire + revision checklist) and re-do the coding problems in Chapter 8 and scenarios in Chapter 9 without looking.

### Priority Legend

|Marker|Meaning|
|---|---|
|🔥|**Frequently asked** in real interviews. Must be able to explain with code and trade-offs.|
|📚|**Supporting knowledge.** Asked less often, but it appears in follow-ups and separates good from great answers.|
|🧪|**Output-prediction / tricky** question.|
|🏗️|**Architecture / design** question.|
|🚑|**Production / debugging** scenario.|

### Standard Answer Structure Used Throughout

- **Question**: as an interviewer would ask it
- **Answer**: concise, interview-ready (what you would say in the first 30–60 seconds)
- **How It Works**: internal mechanism / execution flow
- **Code Example**: runnable, production-flavoured
- **Real-World Use Case**: where it appears in production
- **Follow-up Questions**: what a good interviewer asks next
- **Senior-Level Perspective**: trade-offs, edge cases, common mistakes

> **Conventions:** Examples assume **Node.js 20/22 LTS+** and **TypeScript 5.x**. ES module syntax is used unless CommonJS is the point of the example. Where a feature is recent (e.g. `Promise.withResolvers`, `Object.groupBy`, Set methods), the minimum Node version is noted or you are told to verify against your runtime.

---

## Table of Contents

- Chapter 1 — JavaScript: Core to Advanced
    - 1.1 Execution Context, Call Stack, Scope, Lexical Environment
    - 1.2 Hoisting, Temporal Dead Zone (TDZ), Closures
    - 1.3 `this`, `call`, `apply`, `bind`, Arrow Functions
    - 1.4 Prototypes, Prototypal Inheritance, Classes
    - 1.5 Event Loop, Microtasks and Macrotasks
    - 1.6 Promises, Chaining, async/await, Error Handling
    - 1.7 Memory Management, Garbage Collection, Memory Leaks
    - 1.8 Shallow vs Deep Copy
    - 1.9 Equality, Type Coercion, Conversion
    - 1.10 Debounce, Throttle, Currying
    - 1.11 Higher-Order Functions and Functional Programming
    - 1.12 Iterators, Generators, Symbols
    - 1.13 Modules: ESM vs CommonJS
    - 1.14 Map, Set, WeakMap, WeakSet, WeakRef
    - 1.15 Immutability and Destructuring
    - 1.16 JavaScript Performance Optimization
    - 1.17 Commonly Misunderstood Behaviours and Modern Features
- Chapter 2 — TypeScript: Fundamentals to Advanced
    - 2.1 Static Typing, Inference, Annotations
    - 2.2 `type` vs `interface`
    - 2.3 Unions, Intersections, Discriminated Unions
    - 2.4 Generics and Constraints
    - 2.5 Utility Types
    - 2.6 Conditional, Mapped, Template Literal Types; `keyof`, `typeof`, `infer`
    - 2.7 Narrowing and Type Guards
    - 2.8 `unknown` vs `any` vs `never` vs `void`
    - 2.9 Enums vs Union Types
    - 2.10 Overloads, Structural Typing, Assertions
    - 2.11 Index Signatures, Readonly, Optional
    - 2.12 Declaration Files, Modules, Namespaces
    - 2.13 Advanced Generic Patterns
    - 2.14 `tsc`, `tsconfig.json`, Strict Mode
    - 2.15 TypeScript with Node.js and Express
    - 2.16 Designing Type-Safe, Scalable Backends
- Chapter 3 — Node.js: Runtime and Internals
    - 3.1 Architecture, V8, libuv
    - 3.2 Event Loop Phases; `nextTick` / `setImmediate` / `setTimeout`
    - 3.3 Thread Pool; Worker Threads vs Child Processes vs Cluster
    - 3.4 Streams and Backpressure
    - 3.5 Buffers and Binary Data
    - 3.6 EventEmitter
    - 3.7 Error Handling, Unhandled Rejections
    - 3.8 Memory and Performance
    - 3.9 Security Best Practices
    - 3.10 Graceful Shutdown and Process Management
    - 3.11 Profiling and Debugging
    - 3.12 AsyncLocalStorage and Modern Node APIs
- Chapter 4 — Backend Engineering and API Development
    - 4.1 REST Design, HTTP Methods, Status Codes, Headers
    - 4.2 HTTP/1.1 vs HTTP/2 vs HTTP/3, HTTPS/TLS
    - 4.3 AuthN vs AuthZ, JWT, Sessions, Refresh Tokens
    - 4.4 OAuth 2.0 and OpenID Connect
    - 4.5 Cookies, CORS, CSRF
    - 4.6 Rate Limiting, API Versioning
    - 4.7 Pagination, Filtering, Sorting
    - 4.8 Validation, Centralized Error Handling, Middleware
    - 4.9 Idempotency
    - 4.10 WebSockets vs SSE vs Long Polling
    - 4.11 File Uploads and Streaming
    - 4.12 Logging, Monitoring, Observability
    - 4.13 API Security and OWASP
    - 4.14 HTTP Caching
    - 4.15 Background Jobs, Scheduling, Webhooks
- Chapter 5 — Databases and Data Management
    - 5.1 SQL: Normalization, Joins, Indexes, Query Plans
    - 5.2 SQL: Transactions, ACID, Isolation, Locks, Deadlocks
    - 5.3 SQL: Constraints, Connection Pooling
    - 5.4 MongoDB: Architecture, Modeling, Indexing
    - 5.5 MongoDB: Aggregation, Transactions, Replication, Sharding, Concerns
    - 5.6 SQL vs NoSQL Decision Framework
- Chapter 6 — Caching, Messaging and Distributed Systems
    - 6.1 Redis Architecture and Data Structures
    - 6.2 Caching Patterns, Invalidation, Stampede, Penetration
    - 6.3 Queues, Pub/Sub, Kafka, RabbitMQ, BullMQ
    - 6.4 Delivery Guarantees, Retries, DLQ, Idempotent Consumers
    - 6.5 Eventual Consistency, Sagas, Outbox
    - 6.6 CAP / PACELC, Distributed Locks
    - 6.7 Resilience Patterns
- Chapter 7 — System Design and Software Architecture
    - 7.1 Monolith vs Microservices vs Modular Monolith
    - 7.2 API Gateway, Load Balancing, Scaling, Service Discovery
    - 7.3 Communication Styles, Event-Driven Architecture
    - 7.4 DDD, Clean Architecture, SOLID, Design Patterns, DI
    - 7.5 System Design Framework
    - 7.6 Design: Notification System
    - 7.7 Design: Authentication System
    - 7.8 Design: URL Shortener
    - 7.9 Design: Chat Application
    - 7.10 Design: File Upload and Processing
    - 7.11 Design: Job Processing System
- Chapter 8 — Practical Coding and Problem-Solving
- Chapter 9 — Real-World Backend Scenarios and Troubleshooting
- Chapter 10 — Rapid-Fire Review, Behavioural Prompts and Final Revision Checklist

---

> **Final advice:** Senior interviews reward **structured reasoning, trade-off awareness and operational experience** over trivia. For every answer: _state the principle → show the mechanism → give a production example → name the failure mode → say what you'd measure._ If you don't know something, reason from first principles aloud; that is often exactly what the interviewer wants to see.

_End of guide._