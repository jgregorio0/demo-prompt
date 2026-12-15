# {System name} — Microservices design

- **Date:** {YYYY-MM-DD}
- **Status:** {Draft | Proposed | Accepted}
- **Authors:** {names or teams}

## 1. Context and goal

- **Business goal:** {one sentence: the outcome microservices must enable}
- **Why microservices:** {drivers: independent delivery, scaling, data isolation, team autonomy}
- **Alternatives considered:** {modular monolith, scaling the current system, managed platform} — {why rejected or kept}
- **Constraints:** {regulation, existing platform, latency, consistency, budget}

## 2. Domain model and boundaries

{Mermaid context map of bounded contexts and their relationships}

| Service | Bounded context | Aggregates owned | Responsibilities | Owning team |
| --- | --- | --- | --- | --- |
| {service} | {context} | {aggregates} | {what it does and hides} | {team} |

Decomposition drivers applied: {volatility, data sensitivity, technology, organization}.

## 3. Data ownership

| Data / entity | Owner service | Store | Consumers and access mode (API, event, reporting projection) |
| --- | --- | --- | --- |
| {entity} | {service} | {store} | {consumers} |

Reporting strategy: {reporting database projections or none}.

## 4. Interactions and contracts

| Producer → Consumer | Style (sync, request-response, event, common data) | Technology | Contract (spec file / schema) | Justification |
| --- | --- | --- | --- | --- |
| {A → B} | {style} | {REST, gRPC, broker} | {path to OpenAPI/AsyncAPI/proto} | {why} |

- **Schema evolution and versioning:** {additive changes, tolerant reader, CI checks, CDC tooling}
- **Edge:** {API gateway, BFFs, service mesh, discovery}

## 5. Workflows and consistency

{Mermaid sequence diagram per key saga}

| Business process | Saga type (orchestrated / choreographed) | Steps and compensations | Consistency (CP / AP per operation) |
| --- | --- | --- | --- |
| {process} | {type} | {steps} | {choice} |

## 6. Resiliency

- **Timeouts and deadlines:** {defaults and propagation}
- **Retries:** {policy, backoff, retryable errors}
- **Bulkheads and circuit breakers:** {where}
- **Idempotency:** {keys and operations}
- **Graceful degradation:** {behavior per failing dependency}

## 7. Build, deployment and testing

- **Repositories and pipelines:** {multirepo / monorepo, one pipeline per service}
- **Platform:** {PaaS, FaaS, containers, Kubernetes} — {justification}
- **Scaling:** {axis per service (vertical, horizontal duplication, partitioning, functional), caching, autoscaling rules}
- **Release strategy:** {rolling, blue-green, canary, feature toggles}
- **Testing:** {unit, service, contract tests, minimal E2E, production checks}

## 8. Observability

- **Logs, metrics, traces:** {format, correlation ID propagation, tooling}
- **SLOs and SLIs:** {per critical service or journey}
- **Alerting:** {what pages a human}

## 9. Security

- **Threat model summary and data classification:** {zones per sensitivity}
- **Service-to-service:** {mTLS, zero trust scope}
- **Secrets:** {tooling, rotation}
- **Authentication and authorization:** {IdP, token propagation, where fine-grained rules live}

## 10. Organization and governance

- **Team mapping:** {teams and owned services}
- **Platform / paved road:** {capabilities offered}
- **Minimum service standards:** {logging, health, interfaces, circuit breakers, status codes}
- **Fitness functions:** {automated architectural checks}

## 11. Migration plan

{Only if replacing an existing system: extraction order, patterns (strangler fig, parallel run, toggles), data split strategy and milestones}

## 12. Risks, trade-offs and open questions

| Item | Type (risk, trade-off, assumption, question) | Impact | Mitigation / next step |
| --- | --- | --- | --- |
| {item} | {type} | {impact} | {action} |
