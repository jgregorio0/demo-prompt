# Testing

## Strategy

- **Testing quadrants (Marick):** technology-facing vs business-facing, supporting the team vs critiquing the product. Automate repetitive manual checks to free time for exploratory testing.
- **Test pyramid (Cohn):** roughly an order of magnitude more tests at each lower level.

| Level | Scope | Speed and diagnosis | Proportion |
| --- | --- | --- | --- |
| Unit | Isolated function or class (no network, no files). | Very fast; failure points to a line. | **Wide base** (TDD). |
| Service | One whole service in isolation; external collaborators stubbed. | Fast to moderate; failure scoped to the service. | Middle layer + **consumer-driven contracts**. |
| End-to-end | Whole multi-service system from UI/edge. | Slow, brittle, hard to diagnose. | **Minimal tip.** Avoid the inverted pyramid (ice-cream cone). |

## Service tests and test doubles

- **Stub:** returns canned responses regardless of call count; preferred in service tests to avoid brittleness.
- **Mock:** also verifies that specific calls happen; use for critical side effects.
- Use programmable fake servers (mountebank, WireMock or equivalent) for HTTP/TCP collaborators, so developers run locally only the services they change.

## End-to-end tests and consumer-driven contracts

- **E2E risks at scale:** flaky tests and normalization of deviance, pile-ups waiting for a shared environment, diluted ownership, and the **metaversion** anti-pattern (versioning and deploying services together), which kills independent deployability.
- **Consumer-driven contracts (CDCs):** each consumer codifies its expectations of the producer; the producer runs them in its own pipeline, catching **semantic** breaks before production.
- Tools: Pact (language-agnostic, HTTP and messaging, Pact Broker for versions and dependency graphs), Spring Cloud Contract (JVM). Contracts codify conversations between teams.

## Testing in production and cross-functional requirements

- **MTBF vs MTTR:** not every failure can be prevented before production; balance prevention with fast detection and recovery.
- **Safe production checks:** health checks, smoke tests after deploy and before releasing traffic, canary releases, synthetic traffic.
- **Cross-functional requirements (CFRs):** validate latency, load, accessibility and resiliency early, aligned with each service's SLOs. Run periodic performance tests (and on delta regressions) and robustness tests injecting timeouts or network faults to verify circuit breakers.

## Audit signals

- Shared E2E environment that gates every release.
- No contract tests between teams that integrate via APIs or events.
- Service tests that call real downstream services instead of stubs.
- No smoke test or health check after deployment.
