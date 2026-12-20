# Continuous testing and quality metrics

## 1. Definitions

- **Continuous integration (CI):** small changes integrated into a shared repository at least daily, each verified by a build and micro tests.
- **Continuous testing (CT):** automated (plus exploratory) validation of functional and CFR quality on every incremental change.
- **Continuous delivery:** the software is always releasable through a self-service pipeline. **Continuous deployment:** every passing commit goes to production automatically.
- **Components:** version control, automated functional and CFR suites, CI server, build and test infrastructure.

## 2. Pipeline feedback loops

| Loop | Trigger | Content | Constraint |
|---|---|---|---|
| 1. Build and test | Every commit | Compile, static analysis, unit, integration and contract tests | Fast enough for developers to wait (minutes) |
| 2. Acceptance | After loop 1 | Deploy to a CI environment; service, UI and E2E tests | Smoke subset if the full suite is slow |
| 3. CFR | After loop 2 or scheduled | Performance, security and accessibility checks | Isolated runners for performance |
| 4. Nightly regression | Scheduled | Full macro suite and slow CFR scans | Review results first thing in the morning |

Trigger pipelines on code, configuration, infrastructure and test changes alike.

Runtime optimization: parallelize by component and by test, enforce the pyramid, remove duplicate tests, replace sleeps with proper waits.

## 3. Team practices

- Commit small, self-tested changes frequently; avoid long-lived feature branches.
- Keep the build green: fix a broken build within about 10 minutes or revert.
- Never push on top of a red build and never comment out failing tests.
- Whoever's change broke the build owns the fix, regardless of module.

## 4. DORA four key metrics

| Metric | Definition | Elite target |
|---|---|---|
| Deployment frequency | How often code reaches production | On demand, several times a day |
| Lead time for changes | Commit to ready for production | Less than one day |
| Mean time to restore | Time to recover from a failure | Less than one hour |
| Change fail percentage | Releases needing hotfix, rollback or causing degradation | 0–15% |

## 5. Other quality metrics

Track to guide improvement, never as targets to game:

- Defects caught by automated tests vs. found manually or in production.
- Regression defects leaked to later stages.
- Time from commit to deploy; number of automated deployments to test environments.
- Automation backlog (scenarios agreed but not yet automated).
- Production defects and their severity.
- Test environment and infrastructure failures.
- CFR metrics (performance KPIs, accessibility and security scan results) and UX scores.
