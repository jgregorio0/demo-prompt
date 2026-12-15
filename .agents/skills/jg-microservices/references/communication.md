# Communication between services

## In-process vs inter-process

- Network calls add serialization and millisecond latency: avoid chatty APIs.
- Incompatible changes cannot be refactored atomically across services; they need versioning or gradual rollout.
- Design for distributed failure modes: crash, omission, timing (timeouts), wrong response and Byzantine failures.
- Use clear error semantics: distinguish non-retryable client errors (`4xx`) from transient errors (`503`, `504`).

## Interaction styles

| Style | Timing | Coupling | Use and considerations |
| --- | --- | --- | --- |
| Synchronous blocking | Blocking; both sides must be available. | High (temporal). | Simple, immediate flows. Avoid long chains; parallelize independent calls. |
| Request-response | Sync or async (via queues). | Moderate. | Ordered operations needing confirmation. The receiver keeps the right to refuse. |
| Event-driven | Async, non-blocking. | Very low. | Broadcast facts and invert responsibility. Prefer **fat events** carrying the needed data over ID-only events that force callbacks. |
| Common data | Async (files, data lakes). | Variable. | Legacy interop and bulk transfer where low latency is not required. |

Async safeguards: bound retries to avoid catastrophic failover, use dead-letter queues, propagate correlation IDs, and make consumers idempotent.

## Technology choice

Selection criteria: backward compatibility, explicit schemas, technology agnosticism, ease of consumption, hiding internal details.

| Technology | Best for |
| --- | --- |
| REST over HTTP | Default for broad interoperability and HTTP caching. |
| gRPC (HTTP/2 + Protobuf) | High-performance internal communication between services you control. |
| GraphQL | Aggregation and field selection at the edge for mobile/GUI clients. |
| Message brokers | RabbitMQ-style for queues and tasks; Kafka-style for streaming and durable event logs. |

## Schemas and evolution

- **Structural breaks** (removed/renamed fields, type changes): detect in CI with schema diff tools (Protolock, openapi-diff, schema registry).
- **Semantic breaks** (same shape, different meaning or behavior): detect with tests and consumer-driven contracts (Pact).
- Prefer **additive changes** (expansion), apply the **tolerant reader** (Postel's law), use semantic versioning.
- For incompatible changes prefer **emulating the old interface** (expand and contract) over lockstep deployment or running several service versions side by side.
- **DRY across services:** do not share domain models in libraries. If client SDKs are offered, the consumer decides when to upgrade.

## Discovery, edge and documentation

- **Service discovery:** DNS pointing to load balancers, or dynamic registries (Consul, Kubernetes/etcd).
- **API gateway:** north-south edge traffic (external authentication, rate limiting).
- **Service mesh:** east-west internal traffic via sidecar proxies (e.g. Envoy) and a control plane (e.g. Istio, Linkerd): mTLS, telemetry, timeouts.
- Keep both gateway and mesh **free of business logic**.
- **Self-describing systems:** OpenAPI/AsyncAPI/CloudEvents docs and a live service catalog (e.g. Backstage).

## Audit signals

- Sync chains of 3+ hops on a user request path; sequential calls that could run in parallel.
- Events carrying only IDs followed by callbacks to the producer.
- No schema files or schema checks in pipelines; consumers deserializing strictly and failing on unknown fields.
- Shared "contracts" or "domain" packages containing entities and logic.
- Business rules or routing decisions coded in the gateway or mesh configuration.
