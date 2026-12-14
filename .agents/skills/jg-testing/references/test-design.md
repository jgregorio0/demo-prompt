# Test design and exploratory testing

## 1. Shift-left activities (before code)

| Activity | When | Testing contribution |
|---|---|---|
| Three amigos | Story refinement | Business, dev and QA agree acceptance criteria, edge cases, integrations and CFRs. |
| Prototype review | Before development | Validate UX and business flows on mockups. |
| Iteration planning | Start of iteration | Collectively challenge requirements and dependencies. |
| Story kickoff | Right before implementation | Mini three amigos: confirm criteria, agree which layer tests each scenario. |
| Dev-box testing | Before handing a story to QA | Quick exploratory pass on the developer's machine while context is fresh. |

Local loop before pushing: unit tests, linters, static analysis, pre-commit secret scanning.

## 2. Exploratory vs. scripted testing

- **Scripted:** verifies documented acceptance criteria.
- **Exploratory:** simultaneous learning, design and execution against a deployed system to find undocumented flows, edge cases and integration defects. It is guided by domain knowledge and techniques, never random input ("monkey testing").
- Automate every newly discovered flow or case before declaring the feature done.

## 3. Test design techniques

| Technique | Use it for | How to apply |
|---|---|---|
| Equivalence class partitioning | Input ranges and types | Split inputs into valid and invalid partitions; test one representative per partition. |
| Boundary value analysis | Thresholds, limits, off-by-one | Test each boundary and its neighbours (e.g. limits 1–5000 and 5001–15000 → `0, 1, 5000, 5001, 15000, 15001`). |
| State transition | History-dependent behavior (lockouts, order lifecycles) | Model states, events and transitions; test every valid transition and attempt invalid ones. |
| Decision table | Combinations of boolean conditions | Tabulate conditions and outcomes; collapse rules with identical outcomes. |
| Cause-effect graphing | Complex business rules | Diagram causes, logical gates and effects; convert to a decision table. |
| Pairwise (all-pairs) | Many independent parameters (browser × OS × locale…) | Cover every pair of values at least once instead of the full product. |
| Sampling | Large datasets, migrations | Verify random or criteria-based proportional subsets. |
| Error guessing | High-risk failure modes | Use domain and technical intuition (catalog below). |

Error guessing catalog: blank, whitespace-only and very long inputs; special characters and apostrophes; unexpected HTTP status codes; timeouts and dropped connections; back button or double submit causing reposts; stale cache; exact vs. partial match (`LIKE` vs `=`); time zones and date boundaries; concurrent edits of the same record.

## 4. Discovery strategy

1. **Understand the application:** personas, domain workflows, business priorities, infrastructure and configuration (rate limits, gateways), architecture (APIs, event streams, third parties).
2. **Explore in parts** (use a mind map per feature):
   - Functional flows: single-user happy path, repeated flows, multi-user concurrency and collisions.
   - Failures and error handling: network drops, timeouts, dependency outages, actionable error messages.
   - UI look and feel: overflow, image quality, cross-browser behavior, loading states.
   - CFRs: security, privacy and consent, authentication and authorization.
3. **Repeat in phases:** dev-box testing → post-story testing → bug bashes → release testing.

## 5. API exploratory checklist

- Request contract: required/optional fields, types, formats, unknown fields.
- Authentication: missing, expired, malformed and revoked tokens.
- Authorization: every role against every operation (RBAC), access to other users' resources.
- Backward compatibility with existing consumers.
- Accurate status codes: `200`, `201`, `400`, `401`, `403`, `404`, `500`, `503`.
- Response timing for each call.
- Dependency behavior simulated with stubs (e.g. WireMock returning `200`, `401`, `503` or delays) before dependencies are ready.

Web UI aids: browser DevTools (console errors, request counts, cache disabled, network throttling and offline, request blocking, cookie inspection); cover browsers representing at least ~85% of the user base, using cloud grids for the OS/browser matrix.

## 6. Test environment hygiene

- Prefer dedicated environments per team or sub-team.
- Deploy only builds that passed CI; trigger deployments deliberately so testers are not disrupted mid-session.
- Mirror production configuration.
- Reset or seed clean test data per story.
- Stub or sandbox third-party services.
- Give the team autonomy to deploy and reset its environment.
