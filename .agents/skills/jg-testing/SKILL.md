---
name: jg-testing
description: Plans, designs, writes and reviews software testing across the full stack (database, services, UI, infrastructure, mobile). Covers test strategies and shift-left practices, test case design techniques (equivalence partitioning, boundary values, state transition, decision tables, pairwise, error guessing), automated tests per layer (unit, integration, contract, service, UI, end-to-end) and the test pyramid, continuous testing pipelines and DORA metrics, and cross-functional requirements: data, visual, security, accessibility, frontend performance, chaos, architecture, IaC, compliance, mobile and ML testing. Use it when the user asks for a test strategy or test plan, test cases or scenarios, which tests to write or at which layer, to write or review automated tests, to audit a test suite (flaky, slow, duplicated or missing tests, coverage), to design a CI test pipeline, or how to test data, security, accessibility, visual, mobile or AI features. For load or stress tests use jg-performance-testing.
---

# Full stack testing

Give every functional and cross-functional quality of the system the cheapest, earliest check that can catch its defects, and keep those checks running continuously so the software is always releasable.

Terminology: a **layer** is where a test runs (unit, integration, contract, service, UI, E2E); a **CFR** (cross-functional requirement) is a quality that spans every story (security, performance, accessibility…); a **feedback loop** is a pipeline stage (local, CI build, acceptance, CFR, nightly).

## Workflow

1. **Identify the mode** and its deliverable (see "Output format"):
   - **Strategy:** what to test and how for a feature, release or system.
   - **Test design:** concrete test cases or exploratory charters for a feature.
   - **Implementation:** write or fix automated tests in the repository.
   - **Review:** audit an existing test suite, test code or CI pipeline.
2. **Gather context first.** Inspect the repository: stack and build tool, existing tests and their layer (count tests per layer), test frameworks and helpers, CI configuration, coverage reports, stubs and test data setup. Follow the project's existing conventions over the defaults here. Ask at most 3 questions, only about what changes the outcome (users and critical journeys, applicable CFRs and regulations, target platforms); record every other assumption explicitly.
3. **Map the scope.** List the stack layers involved and the qualities at risk using FURPS (Functionality, Usability, Reliability, Performance, Supportability) plus security and compliance. Then read only the references that apply:

   | Area | Read |
   |---|---|
   | Test case design, exploratory testing, API probing, shift-left ceremonies, test environments | [`references/test-design.md`](references/test-design.md) |
   | Automated functional tests, layers, pyramid, test code quality, coverage | [`references/automation.md`](references/automation.md) |
   | CI/CD pipeline stages, team practices, quality and DORA metrics | [`references/continuous-testing.md`](references/continuous-testing.md) |
   | Databases, caches, batch jobs, event streams | [`references/data-testing.md`](references/data-testing.md) |
   | Threat modeling, vulnerabilities, security tooling in the pipeline | [`references/security-testing.md`](references/security-testing.md) |
   | Visual regression, frontend performance, accessibility | [`references/frontend-quality.md`](references/frontend-quality.md) |
   | Reliability, chaos, architecture, IaC, backend performance, compliance (GDPR, PCI DSS, PSD2) | [`references/cfr-testing.md`](references/cfr-testing.md) |
   | Native, hybrid or mobile web apps | [`references/mobile-testing.md`](references/mobile-testing.md) |
   | ML models, blockchain, IoT, AR/VR | [`references/emerging-tech.md`](references/emerging-tech.md) |

   For load, stress, soak or capacity testing, hand over to the `jg-performance-testing` skill instead of designing it here. For WireMock stubs of external HTTP APIs, use the `jg-wiremock` skill.
4. **Place every check.** For each risk decide: the lowest layer that can detect it, its owner, and the feedback loop where it runs. Push assertions down the pyramid; keep UI and E2E tests for a few critical journeys.
5. **Produce the deliverable** and check it against "Common mistakes".

## Principles to apply

- **Prevent before detecting:** surface edge cases, integrations and CFRs in story kickoffs and threat modeling, before code exists; a missed acceptance criterion is cheaper to fix than a bug.
- **Micro and macro together:** unit, integration and contract tests catch edge cases fast; service, UI, visual and E2E tests catch flow and integration defects. Neither replaces the other.
- **Fast, continuous feedback:** every test must run with a single command, locally and in CI, on every commit; slow suites move to a separate loop rather than being skipped.
- **Explore to discover, automate to protect:** new flows found by exploratory testing become automated tests before the feature is done.
- **Empathy:** derive scenarios from user personas (including users with disabilities, poor networks, old devices) and judge trade-offs by user impact.
- **Measure without gaming:** use metrics to find improvement areas; never optimize a number (e.g. coverage) at the expense of real defect detection.

## Output format

Deliver in Markdown:

- **Strategy:** scope and assumptions · risks and qualities at stake (FURPS + security/compliance) · test matrix (table: risk or requirement, layer, technique or tool, owner, feedback loop) · shift-left activities · test data and environments · pipeline stages and quality gates · exploratory charters · metrics to track.
- **Test design:** technique used and why · test cases table (ID, scenario, preconditions, input, expected result, layer, priority) · candidates for automation.
- **Implementation:** the test code in the project's framework and style, plus a short note on the layer chosen, what each test protects and how to run it. Run the tests and report the real result.
- **Review:** overall assessment with strengths · findings by severity (high, medium, low), each with location, problem, impact and proposal · test distribution per layer versus the pyramid · proposed changes as a diff. Apply the changes only if the user confirms.

If the user asks for a single artifact (e.g. "boundary values for this field"), deliver only that artifact, still applying the rules of its area.

## Common mistakes

- **Ice cream cone:** most checks in UI/E2E tests gives slow, flaky feedback. Move business rules and validations to unit, contract and service tests.
- **Cupcake:** the same scenario tested at several layers by different people wastes runtime and maintenance. Agree layer ownership per story.
- **Coverage as a goal:** code coverage measures executed lines, not verified behavior. Check assertions, test case coverage and, for critical modules, mutation testing.
- **Happy path only:** most defects hide in failures and edges (timeouts, partial writes, retries, concurrency, invalid inputs, outages). Design for faults explicitly.
- **Forgetting CFRs:** security, accessibility, performance and data integrity are tested on every story, not in a final phase.
- **Non-deterministic tests:** hardcoded sleeps, shared mutable data, order dependence and real third-party calls make tests flaky. Use explicit waits, isolated data, stubs and ephemeral containers.
- **Silencing failures:** never comment out, `@Disabled` or retry-until-green a failing test without a tracked reason; fix it or revert the change that broke it.
- **Generic answers:** a strategy that lists every testing type with no mapping to the system's real risks, layers and pipeline is not actionable. Tie every check to a risk.
