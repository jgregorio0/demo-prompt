# Results analysis and root-cause analysis (RCA)

The goal of RCA is to find the underlying cause of the degradation, not to describe symptoms or secondary factors.

## 1. Data preparation

- Trim ramp-up, ramp-down and artificial spikes after each injection step.
- For soak tests, apply data thinning so trends are readable.
- Confirm the injectors were not saturated; if they were, invalidate the test.

## 2. Statistics

- Always report mean, median, p90/p95 and standard deviation together; a high standard deviation is a finding in itself (erratic experience).
- Evaluate response-time SLAs on percentiles, not on the mean, and show the % of transactions within the SLA.
- The tool's response time runs from request to complete response at protocol level; it excludes think time.
- A response-time spike unrelated to load is usually caused by **bad test data** (e.g. invalid credentials), not by the application.
- A throughput drop with VU timeouts indicates a saturated tier; **capacity** is the maximum throughput that still meets the SLA.

## 3. Diagnostic sequence

```text
1. Response times     → mean, median, standard deviation, p90/p95 per use case
2. Granularity        → checkpoints and the top 10 slowest steps
                        (rule out bad data and misconfigured think time)
3. Load pattern       → scalability curve: does it rise in lockstep with load or flatten?
                        locate the knee (sharp inflection)
4. Error correlation  → error timestamps against the knee and active VUs
5. Bottleneck tier    → server and network KPIs at the knee
```

## 4. Patterns and interpretation

| Observed pattern | Interpretation |
|---|---|
| Response time rises moderately and flattens within the target | Healthy scalability |
| Response time rises in lockstep with VUs and becomes erratic | Poor scalability |
| Sharp inflection at a specific number of VUs or throughput (the knee) | A hard infrastructure or configuration limit has been exceeded |
| Errors preceding or coinciding with the knee while hardware looks healthy | OS or configuration limits (file descriptors, ports, pools, max threads) |
| Available memory falling after reaching steady state | Memory leak |
| High CPU and many context switches | Compute capacity limit or thread contention |
| Low CPU and slow response | Stalled threads: waits on the database, locks or external APIs |
| High bytes received | Misconfigured caching or oversized responses |
| Throughput drop with timeouts | Saturation of the web, application or database tier |

## 5. Diagnostic rules

- **Do not stop at the mean:** combine it with the median, percentiles and standard deviation.
- **Stalled threads:** with normal CPU and memory but soaring response times, drill down to class or method profiles (APM, thread dumps, profiler) and database hotspots; generic process monitoring is not enough.
- **Injectors:** always check their CPU, memory, swap and disk before blaming the SUT.
- **Diagnose before scaling hardware:** distinguish between an OS limit, unoptimized SQL, bad caching and real CPU saturation.
- **Confirm with isolation:** validate each hypothesis with a reproducible isolation test that changes a single variable.

## 6. Structure of each finding

```markdown
### H1. Short finding title
- **Symptom:** which metric, in which use case or checkpoint and from what load.
- **Evidence:** timestamp, active VUs and correlated KPI (value before and after).
- **Probable root cause:** limit, tier or component.
- **Confidence:** high, medium or low, and what is missing to confirm it.
- **Recommended action:** concrete fix and verification test.
```
