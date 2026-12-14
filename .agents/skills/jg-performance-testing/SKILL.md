---
name: jg-performance-testing
description: Plans, designs, runs and analyzes performance tests (load, volume, stress, soak, pipe-clean, isolation) of applications and APIs. Defines performance targets and SLAs, business-critical use cases, test data, the load model (virtual users, think time, pacing, injection profile) and KPIs; guides execution and real-time monitoring; and interprets results (mean, median, p90/p95 percentiles, standard deviation, throughput, "the knee" of the curve) with root-cause analysis (RCA). Use it when the user asks for a performance or load test plan, a JMeter, Gatling, k6 or Locust scenario, a load model, a pre-test checklist, a review of performance results or reports, how many users a system can handle, or to diagnose bottlenecks, slowness or high latency under load, errors under load, throughput drops or memory leaks.
---

# Performance testing

Drive a performance testing project end to end, or any one of its phases, so that results are comparable, reproducible and traceable to agreed targets.

## Workflow

1. **Identify the phases involved** and read each phase's reference when you reach it (do not load the others):
   - Planning or designing tests (requirements, environment, targets, use cases, data, load model, KPIs) → [`references/planning-design.md`](references/planning-design.md).
   - Preparing, running or monitoring a test, or handling its results afterwards → [`references/execution.md`](references/execution.md).
   - Interpreting results or diagnosing a problem → [`references/analysis-rca.md`](references/analysis-rca.md).
2. **Gather context** before producing anything: inspect the repository (endpoints, HTTP clients, configuration, existing load scripts, reports) and infer as much as possible. Ask only for data you cannot infer and that changes the outcome (e.g. concurrency or throughput target, response-time SLA, available environment). If it is missing and the user does not provide it, use explicit assumptions labelled as such.
3. **Anchor everything to performance targets.** Without targets (availability, concurrency or throughput, response time, network and server utilization) there is no way to decide whether a test passes or fails; if none exist, propose them as the first deliverable.
4. **Produce the deliverable** for the phase using the output format below.
5. **Check** it against the common mistakes before delivering.

## Cross-phase rules

- **Terminology:** use one term per concept: "VU" (virtual user), "SUT" (system under test), "the knee" (sharp upward inflection of the response-time curve), "dress rehearsal" (dry run before the real test).
- **Never target production** unless explicitly requested and within an agreed window: validate target URLs and configuration in every script or scenario you generate.
- **Test against a frozen build** with data restored to the same state between runs; otherwise comparisons between runs are invalid.
- **Change one variable per run** and log every run, so each change in behavior can be attributed to its cause.
- **Monitor the load injectors too**: a saturated injector produces false throughput figures and false errors.

## Output format

Deliver in Markdown, structured by phase:

- **Test plan:** targets and SLAs (table) · environment and differences from production · use cases (table: name, active/passive, checkpoints, input data) · test data · load model (table: use case, distribution %, VU, target tph, think time, pacing, ramp-up) · test types and execution order · KPIs per tier · risks and assumptions.
- **Execution:** pre-test checklist with status · execution log template · red flags to watch · close-out steps.
- **Analysis/RCA:** executive summary (pass/fail per target) · statistics per use case and checkpoint (mean, median, p90/p95, standard deviation, errors, throughput) · scalability pattern and the knee · root-cause hypotheses with evidence and the supporting KPI · prioritized recommended actions · proposed next test (usually an isolation test).

If the user asks for a specific artifact (e.g. a k6 script, a JMeter plan or a load model table), deliver only that artifact, still applying the rules of its phase.

## Common mistakes

- **Confusing tool VUs with real concurrent users:** if every iteration logs in and out, real concurrency is much lower. Decide whether login belongs in the iteration and adjust duration and pacing.
- **Omitting think time or pacing:** produces unrealistic throughput and invalid volume-test results. Reduce them only for stress tests.
- **Big Bang by default:** starting all users at once causes artificial failures; use ramp-up (with steps) except for deliberate stress tests.
- **Poor test data:** shared credentials, exact-match-only searches or a database of MB versus GB in production produce misleading results.
- **Trusting a script without validating responses:** check responses in single-user and multi-user replay; a script that "raises no errors" may not be performing the operation.
- **Analyzing only the mean:** always pair it with median, percentiles and standard deviation, and trim ramp-up, ramp-down and post-step spikes before computing.
- **Concluding without correlating:** a root-cause hypothesis needs the timestamp of the degradation, the load at that moment and the infrastructure KPI that changed at the same time.
