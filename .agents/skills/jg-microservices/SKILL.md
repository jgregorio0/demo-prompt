---
name: jg-microservices
description: Designs and audits microservice architectures based on Building Microservices (Sam Newman): service boundaries with DDD and coupling types, monolith decomposition (strangler fig, parallel run), sync vs async communication, REST/gRPC/events, schema versioning, sagas, CI/CD and deployment (containers, Kubernetes, FaaS, canary), contract testing, observability and SLOs, zero trust security, resiliency (timeouts, retries, circuit breakers, CAP), micro frontends and BFF, and team ownership (Conway's law). Use it when the user asks to design, split or model a microservices system, define service boundaries, migrate a monolith, choose integration styles, handle cross-service data consistency, or audit an existing microservices architecture, codebase, diagram or ADR for coupling, distributed monolith, shared databases, resilience, observability or security problems. Also for Spanish requests: microservicios, monolito distribuido, dividir el monolito, auditar arquitectura.
---

# Microservices Architect (design and audit)

Design microservice architectures, or audit existing ones, so that each service can be changed, deployed and released independently, is modeled around a business domain and owns its state. Every recommendation is checked against one question: **does this preserve independent deployability?**

Terminology (use these terms consistently):

- **Service**: an independently deployable microservice modeled around a business domain.
- **Boundary**: the bounded context a service implements; what it hides and what it exposes.
- **Contract**: everything a consumer can observe (APIs, events, schemas, status codes, reporting projections).
- **Finding**: an audit result with severity, evidence, impact and proposal.

## Working mode

Identify the request type first:

- **Design** (new system, new service, decomposition of a monolith) → "Design workflow".
- **Audit** (existing code, diagrams, ADRs, deployment manifests or a description of a system) → "Audit workflow".

Infer context from the conversation and the repository (README, `AGENTS.md`, docs, ADRs, manifests, pipelines, API specs) before asking. Ask at most 3 questions, only about what changes the outcome: the business goal behind microservices, team structure and size, and hard constraints (regulation, existing platform, latency or consistency needs). Record every other assumption explicitly in the deliverable.

## Reference map

Read only the files the current step needs:

| File | Read it when |
| --- | --- |
| `references/foundations-and-boundaries.md` | Deciding whether to use microservices, defining or evaluating boundaries, coupling, DDD. |
| `references/migration.md` | Decomposing a monolith or prioritizing extractions. |
| `references/communication.md` | Choosing integration styles, technologies, schemas, versioning, discovery, gateway or mesh. |
| `references/workflows-and-data.md` | Data ownership, transactions, sagas, reporting, CAP trade-offs. |
| `references/build-and-deployment.md` | CI/CD, repository layout, deployment platform, Kubernetes, progressive delivery. |
| `references/testing.md` | Test strategy, contract testing, testing in production. |
| `references/observability.md` | Logs, metrics, tracing, SLOs, alerting. |
| `references/security.md` | Threat model, zero trust, data protection, secrets, authentication and authorization. |
| `references/resiliency.md` | Failure handling, stability patterns, degradation, chaos engineering. |
| `references/scaling.md` | Load or volume growth, scaling axes, caching, autoscaling, CQRS. |
| `references/user-interfaces.md` | UI ownership, micro frontends, BFF, GraphQL at the edge. |
| `references/organization-and-governance.md` | Team topology, ownership, platform, architect role, principles, fitness functions. |

## Design workflow

Follow the steps in order: drawing services before the goal and the domain are understood is the main cause of distributed monoliths.

1. **Challenge the need.** State the business goal microservices should serve (independent delivery, scaling a specific part, isolating sensitive data, team autonomy). If a modular monolith or scaling the current system solves it, recommend that and stop: deliver only section 1 of the design template (goal, alternatives, recommendation) plus the risks table; microservices are a means, not an end.
2. **Model the domain.** Identify domain events, commands, aggregates and bounded contexts (event storming style). Never split an aggregate across services. Refine boundaries with volatility, data sensitivity (PII/PCI), technology needs and team ownership.
3. **Assign data ownership.** Give each piece of mutable state exactly one owning service. No shared databases; other services ask over the network or consume events. Keep data that needs strict ACID atomicity inside one service.
4. **Design interactions.** For each collaboration choose the style (sync blocking, request-response, event-driven, common data) and technology, minimizing temporal and pass-through coupling. Design long-running business processes as sagas (orchestrated if one team owns the flow, choreographed across teams) with compensations.
5. **Define contracts and evolution.** Explicit schemas, additive changes, tolerant readers, structural and semantic breaking-change detection in CI, and expand-and-contract for incompatible changes.
6. **Design for failure.** Default timeouts on every remote call, propagated deadlines, retries with backoff only for transient errors, bulkheads, circuit breakers, idempotent operations, graceful degradation by business impact, CP vs AP choice per operation.
7. **Plan operations.** One pipeline and artifact per service, deployment platform (prefer managed PaaS/FaaS; otherwise containers, adding Kubernetes only when its operational cost is justified), scaling model per service (scale the simplest way first), zero-downtime and progressive delivery, observability (structured logs with correlation IDs, metrics, OpenTelemetry tracing, SLOs/SLIs and alerts).
8. **Secure it.** Threat model, zero trust proportional to data sensitivity (mTLS between services handling private or secret data), managed short-lived secrets, data frugality, JWT propagation with fine-grained authorization inside each service.
9. **Align the organization.** Map services to stream-aligned teams with strong ownership; define the platform/paved road and the minimum "good citizen" standards.
10. **Deliver** following "Output format" and run the "Verification checklist". Fix every failed item or record it as a justified trade-off.

For a change to an existing system (e.g. adding one service), follow its existing conventions and run only the steps affected by the change.

## Audit workflow

1. **Collect evidence.** Read the artifacts provided: code, solution/project layout, database schemas and connection strings, API specs, message contracts, deployment manifests, pipelines, diagrams, ADRs. Build an inventory: services, data stores and their owners, synchronous call graph, events, teams.
2. **Evaluate each dimension with evidence** by reading only its reference file (see "Reference map"): boundaries and coupling, data ownership, communication and contracts, workflows and consistency, build and deployment, testing, observability, security, resiliency, scaling, UI, organization. Skip dimensions with no evidence and list them under "Not assessed" instead of guessing.
3. **Classify findings** by severity:
   - **High**: breaks independent deployability or risks data integrity, security or cascading failure (content or common coupling, shared mutable database, lockstep deploys, distributed transactions/2PC, no timeouts, secrets in code, implicit trust on sensitive data).
   - **Medium**: raises coupling or operational risk (long sync chains, chatty APIs, pass-through coupling, shared domain libraries, E2E-heavy testing, missing correlation IDs, gateway with business logic).
   - **Low**: hygiene and consistency (naming, documentation, alert tuning, missing service catalog entries).
4. **Propose remediation** for every finding: concrete pattern, migration path and the order to apply it (quick wins first, then structural changes).
5. **Deliver** following "Output format". Apply changes to code or documents only if the user confirms.

## Output format

**Design**: a Markdown design document following `assets/design-doc-template.md`, saved in the project's documentation folder (e.g. `doc/` or `docs/`) and named after the system (e.g. `orders-platform-microservices-design.md`). Replace every `{...}` field and include Mermaid diagrams for the service context map and key saga flows.

**Audit**: a Markdown report following `assets/audit-report-template.md`, saved next to the other project docs (e.g. `orders-platform-microservices-audit.md`). Replace every `{...}` field and use finding IDs `<DIMENSION>-<n>` (e.g. `DATA-1`, `RES-2`).

The only exception: for short questions about a single decision (e.g. "orchestration or choreography here?"), answer inline with the recommendation, the reasoning and the main trade-off, without creating files.

## Verification checklist

- [ ] The business goal for microservices is explicit, and simpler alternatives were considered.
- [ ] Every service maps to a bounded context; no aggregate is split across services; no service is a CRUD wrapper over tables.
- [ ] Every piece of mutable state has a single owner; no service reads or writes another service's database.
- [ ] Every service can be deployed alone; no lockstep releases, shared builds or shared domain-model libraries.
- [ ] Each interaction has a justified style; sync call chains are short and independent calls are parallelized.
- [ ] Contracts are explicit schemas, evolve additively and breaking changes are detected in CI (structural) and by consumer-driven contracts (semantic).
- [ ] Cross-service business processes use sagas with compensations; no 2PC.
- [ ] Every remote call has a timeout; retries are bounded, backed off and limited to transient errors; consumers are idempotent; dead-letter queues exist for async flows.
- [ ] Correlation IDs are propagated; logs are structured and aggregated; tracing and SLOs/SLIs exist for critical paths.
- [ ] Service-to-service traffic is authenticated and encrypted where data sensitivity requires it; secrets are managed and rotated; authorization decisions live in the owning service.
- [ ] Each service has one owning team; API gateway, BFF and service mesh hold no domain logic.

## Common mistakes

- **Starting from technical layers:** splitting into "UI service", "logic service", "data service" creates services that always change together. Split by business capability.
- **Distributed monolith:** services that must be deployed together pay the costs of distribution without its benefits. Treat any lockstep release as a high-severity finding.
- **Sharing a database "temporarily":** shared mutable tables become permanent common or content coupling. Move to a single owner plus API or events from day one, or keep a modular monolith.
- **Thin events with only IDs:** force consumers to call back the producer, reintroducing temporal coupling. Prefer events carrying the data consumers need.
- **Logic in the edge:** fine-grained authorization or business rules in the API gateway, aggregator or BFF couple every team to one component.
- **Adopting Kubernetes, a mesh or many services too early:** small teams and immature domains benefit more from a modular monolith or managed platforms.
- **Auditing without evidence:** state what each finding is based on (file, manifest, diagram); mark unverifiable areas as "Not assessed" rather than assuming problems.
