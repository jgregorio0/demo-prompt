# Breaking up a monolith

## Strategy and prioritization

- **Clear goal first:** microservices are a means, not an end. If scaling the monolith horizontally solves the problem, prefer the simple solution.
- **Incremental migration:** avoid big-bang rewrites. Extract step by step, measure in production, adjust. A reduced monolith can coexist long term.
- **Avoid premature decomposition:** do not split immature or poorly understood domains; boundaries drawn too early are expensive to move once they are network boundaries.
- **Prioritize** by balancing **impact on the goal** (bottlenecks, high-volatility hotspots found with code-history analysis such as CodeScene) against **ease of extraction**. Start with low-hanging fruit to learn.

## Extraction order

- **Code first:** quick value; requires planning the later data separation up front.
- **Data first:** split tables first to surface integrity and transaction issues early; lower risk.
- Do not forget to decompose the UI as well.

## Migration patterns

- **Strangler fig:** intercept calls with a proxy and gradually route migrated paths to new services without changing the monolith.
- **Parallel run:** execute old and new implementations simultaneously and compare results before switching.
- **Feature toggles:** switch traffic between implementations safely and reversibly.

## Data challenges

| Problem | Mitigation |
| --- | --- |
| SQL `JOIN`s become network calls | Batch lookups, caching, local read projections. |
| Foreign keys are lost across services | Soft deletes, tolerate dangling references, controlled denormalization. |
| Transactions span services | Replace with sagas (design them with `workflows-and-data.md` only if the extraction needs one). |
| Schema changes | Versioned, idempotent migrations per service (Flyway, Liquibase or equivalent). |
| Reporting needs cross-service data | **Reporting database:** each service projects a public subset of its data to a dedicated analytics store, treated as an explicit contract that hides the internal schema. |

## Audit signals

- Rewrite plans without incremental milestones or production measurement.
- New services still reading monolith tables directly (content coupling during migration with no exit plan).
- No routing layer or toggles to roll back an extraction.
