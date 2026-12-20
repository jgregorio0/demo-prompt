# Performance test planning and design

## 1. Project prerequisites

- **Functional stability:** do not start if the application fails functionally; functional failures mask load-related ones. Look first for hidden problems: large response payloads, slow SQL, too many client-server round-trips, swallowed errors.
- **Enough time** to: prepare the environment, provision injectors, identify and script use cases (≈ 0.5 days per use case for an experienced engineer), create test data and the restore mechanism, instrument monitoring, and fix whatever problems appear.
- **Code freeze:** always test against a fixed build; record any change between cycles.

## 2. Test environment

Order of preference, best to worst:

1. Exact or very close copy of production.
2. Subset with fewer servers but the **same specification and tier deployment** (allows extrapolating horizontal and vertical scaling).
3. Subset with fewer, lower-spec servers (the most common case; document the differences as a risk).

Checklist per tier (include load balancers and "black box" devices):

| Item | What to collect |
|---|---|
| Number of servers | Physical or virtual per tier |
| Load balancing | Strategy (matters if it is source-IP based) |
| Hardware inventory | CPU, RAM, NICs |
| Software inventory | Standard build without the application |
| Application components | What is deployed on each tier |
| Internal/external links | Third-party systems; if stubs or mocks are used, they must reproduce realistic latency and behavior |

Database size comparable to production: 1 GB versus 1 TB invalidates the results.

Additional considerations:

- **Virtualization:** the hypervisor adds overhead; traffic between VMs on the same host suffers no latency or bandwidth limits; several VMs sharing a physical NIC can saturate it.
- **Cloud injectors:** cheap, fast and scalable, but shut them down afterwards (cost) and discard faulty instances before the test.
- **Injection capacity:** spread the load across as many injectors as possible. Account for IP-based load balancing (all VUs on one injector share an IP) and per-origin session limits.
- **Network/WAN:** if there are WAN or mobile users, simulate bandwidth and latency (injection from a WAN location, bandwidth-limited replay or a network emulator).
- **Installation constraints:** confirm early whether security policies restrict monitoring agents or remote access.

## 3. Performance targets

Get consensus from every party (business, development, QA, infrastructure, providers, end users); without it, the results will not be accepted.

| Target | How to define it |
|---|---|
| Availability | The application must not fail within the target concurrency or throughput; a ping or a connection does not prove availability. |
| Concurrency | Distinguish **tool concurrent VUs** from **application concurrent users** (actually holding an active session). Preferably derive it from hourly figures. Use the 80/20 rule as a starting point; allow for seasonal peaks and growth at 6, 12 and 18 months. |
| Throughput | For sessionless applications (hits, pages or requests per second). Test at least 10 % above the target and include stress tests to find the real limit. |
| Response time | Baseline: one user running one use case with no other activity; the criterion is the acceptable variance from that baseline under target load. There will be degradation, but it must not grow in lockstep with load. |
| Network utilization | Data volume, data rate and network error rate (ideally zero). |
| Server utilization | CPU, memory, disk and network I/O, with the top 10 processes. |

## 4. Business-critical use cases

Select high-volume or high-business-impact activities (rarely more than 10; if there are more, prioritize by risk). These are not functional tests: the goal is realistic load.

For each use case:

- Document every step with its inputs and expected outputs (no ambiguity).
- Identify input data and expected responses.
- Determine the user type (high or low volume).
- Determine the network (LAN, WAN, Internet).
- Decide whether it is **active** (activity to measure) or **passive** (background load, e.g. logged-in idle users).
- Define **checkpoints** (transactions with start and end markers) for analysis granularity.
- Decide whether **login/logout** belongs in each iteration; if real users log in once a day, take it out of the loop.
- **Validate replay** with one user (inspecting requests and responses, not just the absence of errors) and then with several users.
- Consider **coexistence** with other applications sharing network or servers (background load).

## 5. Test data

- **Input data:** unique credentials per VU; varied search criteria (exact, partial, wildcard); associated files of real sizes and types. Estimate how much it costs to create them.
- **Target data:** database with realistic volume and a **restore** mechanism between runs with a known duration.
- **Session data:** correlate tokens or identifiers returned by the server; a badly correlated script can "work" and give false results.
- **Security:** anonymize personal data.

## 6. Test types

| Type | Purpose |
|---|---|
| Pipe-clean | 1 VU per use case with no other activity: validates the script and gives the baseline and footprint per use case. |
| Volume | Load up to the target concurrency or throughput, with realistic think time. |
| Stress | Increase load until something breaks, to learn the capacity headroom. |
| Soak (stability) | Long duration: memory leaks, pool exhaustion or cumulative limits. |
| Smoke | Only the use cases affected by a change. |
| Isolation | Repeat specific use cases to narrow down a detected problem. |

Always run pipe-clean, volume, stress and soak. Recommended order after validating scripts and pipe-clean:

1. Volume per use case (ramp-up with steps).
2. Isolation of individual use cases if there are problems.
3. Volume of use-case groups (contention between use cases, infrastructure capacity).
4. Isolation of groups if there are problems.
5. Stress of groups (less pacing or more VUs).
6. Soak of groups.
7. Non-load tests: load balancing and failover.

## 7. Load model

Build it for the volume test from the targets and derive it for the other test types.

- **Concurrency model:** target of X VUs split by percentages across use cases, using historical data where available.
- **Throughput model:** reach a rate of iterations or requests per period (source: web analytics or access logs). Start from single-VU metrics and tune by experimenting.
- **Data variation:** deploy the same use case with small, medium and large result-set data (exact, partial and wildcard search).
- **Think time:** keep it as recorded, with ±10 % variation; no unrealistically long pauses. By default it does not count towards response time.
- **Pacing:** controls throughput. Example: a 60 s iteration with 2 min pacing is limited to 30 iterations per hour per VU. Compute VUs with Little's law: `VU = target_tph × pacing_s / 3600` (with pacing ≥ iteration duration) and show the calculation.
- **Injection profile:**
  - Big Bang: only for stress tests.
  - Ramp-up: the usual choice.
  - Ramp-up with steps: measures steady state at each step (e.g. 250, 500 and 750 out of 1,000).
  - Ramp-up and ramp-down with steps.
  - Delayed start: can be combined with the others.

  Make all deployments reach peak load at the same time.
- **Injection point:** inject load where it would exist in production (in front of load balancers and firewalls); do not push more traffic through a small link than it would carry.

Recommended design table:

| Use case | Duration (s) | Baseline tph | Dist. % | VU | Target tph | Ramp-up | Pacing |
|---|---|---|---|---|---|---|---|

**Mapping to tools** (closed model = VUs with pacing, for the concurrency model; open model = arrival rate, for the throughput model). Check the exact API names against the tool version in use:

| Tool | Closed model (concurrency) | Open model (throughput) |
|---|---|---|
| k6 | `ramping-vus` / `constant-vus` + `sleep` | `constant-arrival-rate` / `ramping-arrival-rate` |
| Gatling | `rampConcurrentUsers` / `constantConcurrentUsers` + `pace` | `rampUsersPerSec` / `constantUsersPerSec` |
| JMeter | Thread Group + timers | Constant Throughput Timer or Arrivals Thread Group |
| Locust | `users` + `wait_time = constant_pacing(...)` | `constant_throughput(...)` per user |

## 8. KPIs

Build reusable templates per tier:

- **Generic server (per OS):** total CPU %, processor queue length, context switches/s, available memory, page faults/s, swap or page file usage, top 10 processes, free disk %, disk queue length, % disk time, inbound and outbound packet errors. On Linux: `top`, `vmstat`, `iostat`, `sar`.
- **Web or application server:** technology-specific metrics (e.g. JMX on the JVM: heap, GC, threads, connection pools), plus class- or method-level profiling and database hotspots.
- **Database:** engine-specific template (relational or NoSQL).
- **Cloud or hosting:** prefer your own monitoring (APM) in addition to the provider's metrics, knowing their granularity.
- **Network:** errors, latency (round-trip), bandwidth consumption.
- **Injectors:** CPU, free memory, swap, disk.
