# Network efficiency

Use in workflow step 7. Efficiency covers latency, data volume and number of calls. Evaluate it against realistic and edge-case workloads (mobile networks, large histories), not only the happy path.

## 1. Protocol level first

- **Compression** (`Content-Encoding: gzip`/`br`) and **persistent connections / HTTP/2** reduce cost without changing the contract.
- **Caching:** `Cache-Control` (`max-age=300`, `no-cache`, `no-store`). The safe TTL of a representation is bounded by its most volatile property (`balance` vs. `creationDate`), and by domain, security and legal accuracy requirements.
- **Conditional requests:** `ETag` + `If-None-Match` → `304 Not Modified`; useful even when TTL is 0. `ETag` + `If-Match` → `412 Precondition Failed` protects updates from lost writes. `HEAD` for metadata only.
- gRPC and GraphQL over `POST` lose standard HTTP caching; do not invent custom caching layers without a clear need.

## 2. Design level

Protocol tuning does not excuse chatty or oversized goals.

- **Pagination:** mandatory for collections that can grow.
  - Offset (`?page=2&pageSize=25`): simple, but items shift under concurrent writes.
  - Cursor (`?after={cursor}&pageSize=25`, with `next` links): stable for live feeds and incremental refresh. Prefer it for frequently updated collections.
  - Define a default and a maximum page size.
- **Filtering:** let consumers fetch only new or relevant items (`?since=`, `?status=`).
- **List vs. detail:** include in list items the fields consumers need to decide and display (title, type, status) to avoid N+1 detail calls. For items reviewed in bulk (transactions), full representations in the list can be cheaper.
- **Aggregation:** embed small, tightly coupled, rarely changing sub-resources (owner + addresses). Do not embed large or high-churn collections: payload grows, TTL drops to the most volatile part, large downloads fail more on flaky networks.
- **Adaptable retrieval** (choose one, document it):
  1. Media types per tier (`application/vnd.example.summary+json`): simple, rigid.
  2. Expansion (`?expand=owner`, HAL `_embedded`): flexible, complicates caching.
  3. Field selection (`?fields=`) or query languages (GraphQL): exact, loses HTTP caching.
- **Relevant data and direct goals:** omit implementation-only fields; add direct entry points when broadly useful (`GET /accounts` without parent traversal, `GET /users/me`, derived values such as the running balance on a transaction). Purpose-built read goals (`GET /dashboards/me`) only when several consumers need them.

## 3. Protect reuse with layers

Do not distort the core API for one client. Propose a Backend for Frontend (consumer-owned) or an experience API (provider-owned) above domain and system APIs, and weigh the maintenance cost of extra layers.

## Decision table

| Goal | Levers | Watch out |
| :--- | :--- | :--- |
| Smaller payloads | Compression, filtering, field selection, no internal fields | Custom query params bypass HTTP caching |
| Fewer round-trips | HTTP/2, richer list items, aggregation, expansion, `/me` routes | Larger payloads, shorter TTLs, costly retries |
| Fresh data cheaply | `Cache-Control`, `ETag`/`304`, cursor pagination | Legal accuracy, real-time vs. batch semantics |
| Core API reuse | BFF or experience API | Layer sprawl |
