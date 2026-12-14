# Automated functional testing

## 1. Layers (micro to macro)

| Layer | Scope | Assert here | Typical tools |
|---|---|---|---|
| Unit | One class or function, isolated | Input rules, calculations, branches, error paths | JUnit, TestNG, Jest, Mocha |
| Integration | One real boundary (DB, cache, filesystem, external API client) | Mapping, queries, serialization, timeouts, retries | Testcontainers, WireMock, Spring test slices |
| Contract | Consumer/provider agreement | Request/response schemas and interactions each side relies on | Pact, Pact Broker/Pactflow, Spring Cloud Contract |
| Service / component | The service as a black box | Auth, business rules, status codes, error bodies | REST Assured, Karate |
| UI functional | Browser-driven critical journeys | Navigation and user-visible behavior only | Selenium WebDriver, Cypress, Playwright |
| End-to-end | Few high-value flows across UI, services, DB and downstream systems | The journey works as a whole | Same as UI plus environment orchestration |

Place each scenario at the lowest layer that can detect its defect. UI and E2E tests must not re-assert what lower layers already verify.

## 2. Test pyramid and stack alignment

- Broad base of micro tests, narrow top of macro tests: minimizes flakiness, cost and runtime.
- Write tests in the same language and stack as the code they test, so developers own them.
- Co-locate tests in the component's repository and run them in that component's pipeline.

## 3. Characteristics of good tests

- Clear intent: the name states behavior and expected outcome.
- Arrange–Act–Assert structure; one behavior per test.
- Independent: no order dependence, no shared mutable state, safe to run in parallel.
- Environment-agnostic: configuration injected, no hardcoded hosts or credentials.
- Runnable with a single command, locally and in CI.
- Deterministic: stubs for third parties, controlled clocks and random seeds, isolated test data.

## 4. UI automation patterns

- Use Page Object Model (or Cypress app actions); keep assertions out of page objects.
- Prefer stable `id` or test-specific attributes over positional or styling locators.
- Never use hardcoded sleeps: use explicit or fluent waits, or frameworks with auto-waiting.
- Capture screenshots or videos on failure.
- Optional aids: self-healing locators, ML-based failure triage, layer coverage governance tools.

## 5. Antipatterns

| Antipattern | Symptom | Fix |
|---|---|---|
| Ice cream cone (inverted pyramid) | Most tests are UI/E2E; slow, flaky pipeline; regression bugs found during manual story testing | Move rules and validations down to unit, contract and service tests; keep few journeys at the top |
| Cupcake | Same scenarios duplicated across layers by siloed teams | Agree layer ownership at story kickoff; delete duplicates |

## 6. Coverage

- Code coverage (JaCoCo, Cobertura) shows executed code, not verified behavior; it is not test case coverage.
- Supplement critical modules with mutation testing (e.g. PIT) to find tests that assert nothing meaningful.
- 100% coverage does not prevent unknown bugs: review coverage per module and include CFR tests.
- Treat tests as living documentation and make required automation part of the definition of done.
