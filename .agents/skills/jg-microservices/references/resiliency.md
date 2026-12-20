# Resiliency

## Four dimensions (David Woods)

Microservices mainly improve robustness; full resiliency also involves people, process and culture.

1. **Robustness:** absorb expected disturbances (node loss, latency) with technical and organizational safeguards.
2. **Rebound:** recover after a traumatic event with verified backups and predefined playbooks.
3. **Graceful extensibility:** handle the unexpected beyond designed limits; needs empowered people, not only rigid automation.
4. **Sustained adaptability:** keep evolving; balance local team focus with a global system view.

## Assume failure

- At scale, hardware and network failure is a statistical certainty; invest in cheap redundancy instead of infallible hardware.
- Calibrate resiliency to real business CFRs and SLOs: latency percentiles under concurrency, availability, data durability.
- **Graceful degradation:** unlike a monolith's binary failure, degrade non-critical features in a controlled way when a collaborator fails (hide recommendations, accept orders for later confirmation if inventory is down), based on business impact.

## Stability patterns

**Latency kills** faster than outright failure: it ties up resources and causes cascading failures.

| Pattern | Purpose | Key rules |
| --- | --- | --- |
| Timeouts | Bound waiting on network calls and on local thread/connection pools. | Default timeout on every remote call; a global **deadline** propagated down the call chain. |
| Retries | Repeat calls on transient failures (`503`, `504`). | Never retry definitive errors (`404`, other `4xx`). Back off; respect the global deadline. |
| Bulkheads | Isolate resources (connection pools, threads, CPU) per dependency. | A slow dependency cannot exhaust shared resources; enables load shedding. |
| Circuit breakers | Fail fast after an error threshold towards a failing service. | Protects the caller and gives the provider room to recover. While open, degrade or queue work; probe recovery gradually. |
| Isolation and redundancy | Separate physical execution and replicate instances. | Spread across availability zones and regions; avoid single points of failure (same SAN, single data center). |
| Middleware and idempotency | Temporal decoupling with brokers; repeated operations give the same result. | Idempotent business operations via unique transaction IDs to allow safe retries. |

For CP vs AP trade-offs see `workflows-and-data.md`.

## Chaos engineering and blameless culture

- **Chaos engineering:** controlled experiments on software, infrastructure, process and people to validate resiliency hypotheses.
  - *Game days:* planned drills (key people unavailable, disasters).
  - *Production experiments:* automated fault injection (Chaos Monkey, Chaos Toolkit, Gremlin).
- **Blameless post-mortems:** blaming individuals hides systemic failures and breeds fear; psychological safety enables real learning.

## Audit signals

- HTTP/gRPC clients with no explicit timeout or with timeouts longer than the caller's own SLO.
- Unbounded or immediate retries, retries on `4xx`, retries stacked at several layers.
- One shared connection/thread pool for all downstream dependencies.
- No fallback behavior defined when a non-critical dependency is down.
- Non-idempotent consumers on at-least-once delivery.
