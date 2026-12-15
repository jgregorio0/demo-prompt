# Observability

## Monitoring vs observability

- With many services on many hosts, data must be aggregated globally and drillable per service and instance.
- **Monitoring** is an activity: watching known metrics and thresholds. **Observability** is a property: how well internal state can be understood from external outputs, allowing new questions about unforeseen failures.

## Building blocks

| Block | Purpose | Rules and tools |
| --- | --- | --- |
| Log aggregation | Ship local logs via agents to a central store. | **Mandatory prerequisite.** Standard structured format (e.g. JSON), **correlation IDs from day one**, do not reformat in agents. Watch clock skew (NTP) and indexing cost. Fluentd/ELK, Humio, Datadog. |
| Metrics aggregation | Numeric infrastructure and business data for trends and capacity planning. | Distinguish low cardinality (classic time series, Prometheus) from high cardinality (many queryable dimensions such as user or order: Honeycomb, Lightstep). |
| Distributed tracing | Rebuild a request's path across services via correlated spans. | Explains causality and latency better than logs. Use OpenTelemetry; dynamic sampling that always keeps errors. Jaeger, Honeycomb, Lightstep. |

Observability tooling is critical production infrastructure and an attack vector (supply chain): maintain it, restrict access and never log sensitive data.

## Health, SRE and alerting

- Health is not binary in distributed systems. Govern it with:
  - **SLA:** contractual commitment to users, with penalties.
  - **SLO:** internal team targets (latency, availability), stricter than the SLA.
  - **SLI:** the measured metric that evaluates the SLO.
  - **Error budget:** allowed failure margin; balances delivery speed and stability.
- **Alert design (EEMUA):** fight alert fatigue; only page a human at 3 a.m. when justified. Each alert must be relevant, unique, timely, prioritized, understandable, diagnostic, advisory and focused.

## Semantic monitoring

- Check whether the system fulfills its business purpose (sign-ups or sales per hour), not only isolated technical metrics.
- **Real user monitoring** analyzes real traffic (noisy, reactive). **Synthetic transactions** inject controlled fake interactions continuously (isolated accounts, no real side effects) to detect failures before users do.
- Production testing catalog: post-deploy smoke tests, canaries, parallel runs, A/B tests, synthetic transactions, chaos engineering.

## Tool selection

Standardize log formats and metric names. Tools should be democratic (available to the whole team in dev/test), easy to integrate (OpenTelemetry), provide context (temporal, relative, relational, proportional), work in near real time and fit the scale (avoid tools built for massive scale that sample away detail). ML can flag anomalies, but humans diagnose and decide.

## Audit signals

- Logs only on local disks or in different formats per service.
- No correlation ID propagated through HTTP headers and message metadata.
- No SLOs, or alerts on CPU only with no business or latency SLIs.
- Secrets, tokens or PII in logs.
