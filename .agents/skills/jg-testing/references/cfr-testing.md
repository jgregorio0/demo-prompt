# Cross-functional requirements (CFR) testing

CFRs span every story (authentication, latency, encryption…), so test them continuously, not in a final phase.

- **Executional qualities:** runtime behavior (availability, security, monitoring, resilience).
- **Evolutionary qualities:** code and architecture health (maintainability, testability, portability).
- Treat automated functional, CFR, architecture and static analysis checks as **fitness functions**: guard rails that protect architectural invariants as the system changes.

## 1. FURPS decomposition

| Theme | What to test | Typical means |
|---|---|---|
| Functionality | Functional and data behavior, regulatory flows (involve legal early) | Unit, service, UI and data tests |
| Usability | Visual regression, cross-browser, heuristics, A/B experiments, i18n/l10n | Visual tests, exploratory UX sessions |
| Reliability | Error handling, retries, fallbacks, resilience, infrastructure | Fault-injection tests, chaos engineering, IaC tests |
| Performance | Availability, response time, concurrency, breaking point; frontend KPIs | Load tools, Lighthouse, WebPageTest |
| Supportability | Architecture rules, static analysis, environments and stubs readiness | ArchUnit, linters, SonarQube |

Localization: get strings approved by the business before development; do not use slow UI tests just to verify all copy; check layout shifts with visual tests.

## 2. Reliability and chaos engineering

Experiment (ideally in production, with kill switches and rollback) to discover unknown failure modes in distributed systems:

1. Formulate a hypothesis about a failure.
2. Define the steady state with measurable metrics.
3. Script and run the experiment (e.g. Chaos Toolkit, ChaosBlade), starting with a small blast radius.
4. Observe, then remediate as a cross-functional team.

Patterns to verify: exponential back-off with jitter, timeouts, circuit breakers, redundancy, rate-limit handling, blue/green deployments.

## 3. Architecture testing

Detect layer violations, cyclic dependencies and drift from the intended architecture in CI: ArchUnit or JDepend (Java), NetArchTest (.NET); plus static analyzers (Checkstyle, PMD, ESLint, SonarQube).

## 4. Infrastructure as code

| Stage | Checks | Example tools |
|---|---|---|
| Static / pre-apply | Syntax, lint, policy checks on the plan | `terraform validate`, TFLint, terraform-compliance, Sentinel |
| Post-provision / E2E | Resources exist and behave as expected | Terratest, AWSSpec, InSpec, Kitchen-Terraform |
| Security and operability | Misconfigurations, logging, alerting, auto-scaling | Snyk IaC, compliance scans |

The test shape for declarative infrastructure is usually a diamond, not a pyramid: few unit tests, more integration tests.

## 5. Backend performance (summary)

KPIs: response time, throughput/concurrency, availability. Test types: load (expected peak), stress (breaking point), soak (endurance, leaks). Agree KPIs early, test in production-like environments with isolated runners. Delegate the plan, load model and analysis to the `jg-performance-testing` skill.

## 6. Compliance

- **GDPR** (personal data of EU residents, including online identifiers): privacy by design, encryption in transit and at rest, least privilege; test data subject rights: access, rectification, erasure, restriction, portability, objection, consent for automated decisions.
- **PCI DSS** (cardholder data): masking, no card data in logs, network and access controls, threat modeling.
- **PSD2** (EU payments): Strong Customer Authentication with at least two of knowledge, possession and inherence.
