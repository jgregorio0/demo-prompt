# Scaling

## Principles

- Scale for a measured need (throughput, latency, robustness or cost), not in anticipation. Start with the simplest model that works, measure in production and only then add complexity.
- Scaling one part independently is a valid driver for microservices only when that part has a clearly different load profile.
- Every scaling decision is checked against the service's SLOs and its effect on independent deployability.

## Four axes of scaling

| Axis | Mechanism | Strengths | Limits / when to use |
| --- | --- | --- | --- |
| Vertical scaling | Bigger machine (CPU, memory, I/O). | Fast to apply, no code changes; easy in the cloud. | Hard ceiling, no robustness gain. **First quick step** while measuring. |
| Horizontal duplication | Several identical instances behind a load balancer, competing consumers on a queue, or read replicas. | Simple, adds robustness and throughput. | Needs stateless instances (avoid sticky sessions); the shared database often becomes the bottleneck. |
| Data partitioning | Split load by a key (customer, tenant, region, hash) across instances or database shards. | Scales writes and storage; supports data residency. | Choosing the key is hard (hot partitions, rebalancing); little robustness gain on its own. |
| Functional decomposition | Extract a capability into its own service with its own resources. | Scales only what needs it; enables team autonomy. | Most expensive axis: it is a migration (see the migration reference). |

Combine axes as needed (e.g. a functionally decomposed service duplicated horizontally and partitioned by region). Prefer the cheaper axes before functional decomposition when scaling is the only driver.

## Caching

- **Purposes:** performance (lower latency), scale (offload the origin) and robustness (serve stale data while the origin is down).
- **Where:**
  - **Client-side:** best latency and offload; invalidation and consistency are harder.
  - **Server-side:** in or in front of the owning service (e.g. Redis, reverse proxy); transparent to consumers and easier to invalidate.
  - **Request cache:** cache a whole computed response for a request; highest gain, narrowest reuse.
- **Invalidation:** time to live (TTL), conditional requests (`ETag`, `If-None-Match`), notification-based (events from the owner), write-through and write-behind.
- **Rules:**
  - **Cache in as few places as possible:** stacked caches make freshness unpredictable (staleness adds up across layers).
  - Agree freshness with the data owner and make it part of the contract.
  - Guard against **cache poisoning** (wrong `Cache-Control` headers can leave bad data cached indefinitely).

## Autoscaling

- **Reactive:** add or remove instances from load metrics (CPU, queue depth, latency); set limits and cooldowns.
- **Predictive:** scale ahead of known patterns (business hours, campaigns).
- Use autoscaling to **replace failed instances** (desired state) before optimizing cost.
- Ensure downstream dependencies (databases, third-party APIs) can absorb the extra instances; otherwise autoscaling moves the bottleneck.

## Read/write separation

- **Read replicas:** scale reads of one service's database; accept replication lag.
- **CQRS:** separate write and read models when their load or shape differs greatly; read models are projections fed by events. Apply it inside a service boundary, not as a cross-service shared model.
- **Event sourcing:** store state as an event log; powerful for audit and projections, but adds complexity. Use it only where the domain benefits.

## Audit signals

- Scaling decisions with no load data, SLOs or performance tests behind them.
- Stateful instances or sticky sessions blocking horizontal duplication.
- Several services sharing one database that limits throughput.
- Caches at several layers for the same data with no agreed freshness; no invalidation strategy.
- Autoscaling with no upper bound, or scaling a service whose downstream dependency cannot take the load.
- Services split only "to scale" with the same load profile as their neighbors.
