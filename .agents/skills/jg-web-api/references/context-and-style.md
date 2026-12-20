# Context, interaction models and API style

Use in workflow step 3. Decide from the consumer and provider context, not from fashion or the tool at hand. Hide provider internals in the contract while respecting real constraints, and do not compromise the API for a tiny subset of consumers (use a BFF or layered APIs instead).

## Interaction models

### Long-running processes

When a goal waits on humans, external systems or SLAs of minutes to days:

1. Return `202 Accepted` with an ID, an initial status (`PENDING`) and a status link (`Location` or `_links.self`).
2. Expose `GET /resources/{id}` with documented lifecycle states (`PENDING` → `VALIDATED` → `EXECUTED`, plus failure states).
3. Give polling hints (`Retry-After`, `Cache-Control`) or offer a webhook.

### Webhooks

- One standard contract defined by the provider; consumers register an endpoint (portal or API), no per-consumer callbacks.
- Prefer a single endpoint with light, generic events (`{ "type": "transfer.executed", "id": "...", "occurredAt": "..." }`); consumers fetch details through the API with their own authorization.
- No sensitive data in payloads; include the IDs needed to authorize.
- Secure delivery: signature (HMAC) with timestamp, secret token, or mutual TLS; IP allowlists are brittle. Document retries and idempotent event IDs.

### Streaming

- **Server-Sent Events** (`text/event-stream`): one-way, HTTP-friendly live feeds; send rich enough payloads to avoid follow-up calls; size infrastructure for long-lived connections.
- **WebSockets** (RFC 6455): bidirectional; needs proxy support and correlation IDs for request/response pairing.
- Pub/sub (WebSub, brokers) when subscriptions outlive a session.

### Batch operations

- Bound the list (`minItems: 1`, `maxItems: 100`; exceeding → `400`).
- Reuse the unitary schema plus per-item identifiers.
- **Atomic** (all or nothing) when consistency requires it; otherwise **partial** with `207 Multi-Status`, results in the same order as the request, each with a unitary-equivalent `status` and `body` (resource or error).
- Choose between overloading `POST /resources` (object or array) and a separate `POST /resources/batch`; a separate route eases distinct authorization.

## Consumer context

- Domain standards beat novelty (e.g. ISO 20022 XML for banking consumers that expect it).
- Legacy or constrained clients may not handle content negotiation, custom headers or methods beyond `GET`/`POST`: provide defaults or configurable formats.
- Never place PII or secrets in query strings.

## Provider context

- **Functional limits** (market hours, regulatory holds, human review): surface actionable errors (`503` with `Retry-After` or reopening info) and preventive goals (calendars, limits).
- **Technical limits** (slow aggregation, missing unique keys, gateway quirks): challenge them first; most are solvable in the implementation (indexes, composite IDs exposed as opaque IDs, gateway configuration) without polluting the contract. Make sure gateways do not replace structured errors with HTML pages.

## Style choice

| Style | Paradigm | Strengths | Trade-offs |
| :--- | :--- | :--- | :--- |
| REST | Resources over HTTP | Predictable semantics, status codes, caching, conditional requests, broad tooling | Quality still depends on naming, errors, pagination |
| gRPC | Functions over HTTP/2 + Protobuf | Compact, fast, bidirectional streaming | No HTTP caching; naming conventions are yours |
| GraphQL | Data queries and mutations | Exact fetching in one round-trip | Weak caching; query complexity and DoS risk |
| Messaging / streams | Events (brokers, Kafka, MQTT) | Decoupling, throughput, IoT | Delivery semantics and ordering to design |

Rules of thumb:

1. Default to REST for public and partner APIs and cacheable workflows.
2. GraphQL mainly for private or BFF scenarios with flexible reads and controlled query cost.
3. gRPC for internal service-to-service traffic where latency matters and HTTP caching does not.
4. Go beyond request/response when the context demands it.

## Checklist

- [ ] Goals that can block for seconds or more use `202` + status resource or webhooks.
- [ ] Consumers polling volatile data are offered SSE, WebSockets or subscriptions where justified.
- [ ] Bulk goals are bounded and explicitly atomic or `207`.
- [ ] Consumer formats, header capabilities and sensitive-data placement were checked.
- [ ] Functional constraints are separated from fixable technical ones.
- [ ] The style is justified by context.
