# Preparation, execution and post-test

## 1. Pre-test checklist

- [ ] Test suite defined and ordered: pipe-clean → volume/stress → isolation → soak.
- [ ] Injector connectivity to the SUT verified; no network maintenance scheduled during the window.
- [ ] Target URLs and configuration reviewed (production rule in `SKILL.md`).
- [ ] Layered monitoring configured (OS, network, application technology, database), preferably remote and agentless; agents only if the network blocks remote polling.
- [ ] SLA thresholds configured in the tool to flag breaches or abort on critical failures.
- [ ] Autocorrelation enabled (response-time degradation ↔ load ↔ KPIs), if the tool offers it.
- [ ] Data restored to the initial state and code on the frozen build.
- [ ] **Dress rehearsal** confirming:
  1. The injectors have enough capacity (CPU, memory, disk, swap) and will not become the bottleneck.
  2. Third-party monitoring collects and formats data without gaps or corruption.

## 2. Real-time monitoring view

During the test, monitor actively (do not leave it running unattended):

1. Response times per use case and checkpoint (table and chart).
2. Injection profile: active VUs per script and in total.
3. Injector health: CPU, free memory, swap, disk I/O.
4. Infrastructure KPIs per tier (web, application, database): CPU, memory, network.
5. Threshold breaches and error log with timestamp, affected VU and description.

## 3. Red flags and what to check

| Signal | Likely causes | Action |
|---|---|---|
| Sudden error spike | Exhausted test data, OS limits (file descriptors, ephemeral ports), tier saturation | If possible, reduce the VUs of the failing use case on the fly to find the exact concurrency at which errors start |
| Sudden throughput drop | Queuing or saturation in the web, application or database tier; database locks; external system latency | Check queues, pools and external dependencies at that moment |
| Available memory keeps falling after ramp-up | Possible memory leak | Flag it and confirm it with a soak test |
| High CPU on an injector | The injector is distorting the measurement | Stop or invalidate the test and spread the load |

## 4. Execution log

Fill in one entry per run, even if it fails:

```markdown
| Field | Value |
|---|---|
| ID / scenario file | |
| Date, start and end | |
| Test objective | |
| Changes from the previous run | |
| SUT version | |
| Input data files and use cases | |
| Path of generated results | |
| Anomalies, manual interventions and errors | |
```

Also annotate changes inside the tool if it supports it.

## 5. Post-test (always, pass or fail)

1. **Consolidate and archive:** tool results, external monitoring logs, scripts, input data and configuration in a single project archive.
2. **Normalize the data:** exclude ramp-up, ramp-down and transient spikes after each injection step; for long tests, reduce point density (data thinning) to see trends.
3. **Compare against the targets** defined during planning (pass or fail, per target).
4. **Deliver production baselines:** validated client, network and server values are used to set SLAs and end-user experience monitoring thresholds in production.
5. If any target is missed, move on to root-cause analysis.
