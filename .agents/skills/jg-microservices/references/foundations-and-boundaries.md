# Foundations and boundaries

## Definition and core principles

- **Microservice:** an independently deployable service modeled around a business domain. A strict form of SOA that prioritizes independent deployability, hard boundaries and technology agnosticism.
- **Black box:** internal implementation (code, language, database) is hidden; functionality is exposed only through network endpoints (REST APIs, queues, events). Internal changes must not break upstream consumers (information hiding, hexagonal architecture).

Principles, in priority order:

1. **Independent deployability (top priority):** change, deploy and release a service without deploying any other. It is the forcing function for loose coupling.
2. **Modeled around business domains:** vertical business slices defined with DDD, not horizontal technical layers (UI, logic, data).
3. **Owning its own state:** never share databases between services. If service A needs data from B, it asks B over the network (or consumes B's events).
4. **Right size:** not measured in lines of code but in how easy the service is to understand and how small its exposed surface is.
5. **Organizational alignment (Conway's law):** architecture mirrors communication structure; use cross-functional, stream-aligned teams.

## Monolith taxonomy

| Type | Description | Guidance |
| --- | --- | --- |
| Single-process monolith | All code packaged and deployed as one process. | Sensible starting point for small organizations. |
| Modular monolith | Single process split internally into independent modules, deployed together. | Excellent intermediate option when boundaries are clear. |
| Distributed monolith | Several networked services that must be deployed together due to high coupling. | **Anti-pattern**: worst of both worlds. |

## Boundary pillars

- **Information hiding (Parnas):** minimize assumptions one service makes about another; enables parallel work, isolated understanding and flexibility.
- **Cohesion:** keep together business behavior that changes together, to avoid changes spread across services.
- **Coupling:** a loosely coupled service knows as little as possible about its collaborators.
- **Constantine's law:** a structure is stable when cohesion is high and coupling is low.

## Coupling taxonomy (from acceptable to pathological)

| Coupling | Risk | Mechanism | Mitigation |
| --- | --- | --- | --- |
| Domain | Low (unavoidable) | A service calls another to use its business functionality. | Minimize downstream dependencies; send only essential data. |
| Temporal | Moderate (contextual) | Both services must be up at the same time (e.g. sync HTTP). | Introduce async communication via message brokers. |
| Pass-through | High | A service receives data only to forward it to a third service. | Hide the detail in the intermediary, treat data as an opaque blob, or call the target directly. |
| Common | Very high (avoid) | Several services read and write a shared resource (e.g. a DB table). | Acceptable only for static read-only data. Encapsulate mutable state in a single owner. |
| Content | Critical (forbidden) | An external service reads/changes another service's internal database directly. | Remove direct DB access; force changes through the owner's public API. |

Heuristics:

- **Right to refuse:** every request to a service may be validated and rejected if it violates its business rules or state machine. If the owner cannot refuse, it does not really own the state.
- **CRUD wrapper anti-pattern:** a service that only wraps CRUD operations over a database signals low cohesion and business logic leaking to consumers.

## Domain-driven design

- **Ubiquitous language:** the same business terms in code, APIs and events.
- **Aggregate:** self-contained unit with identity, state and lifecycle. **Never split an aggregate across services.** Reference external aggregates by explicit identifiers (URIs or pseudo-URIs).
- **Bounded context:** logical and organizational boundary grouping aggregates and hiding internal complexity; exposes models projected for each consuming context.
- **Event storming:** collaborative workshop identifying domain events, commands and aggregates, then grouping them into bounded contexts.

## Alternative decomposition drivers

Combine the domain with:

- **Volatility:** extract areas of frequent change.
- **Data and security:** isolate PII or PCI data to reduce the compliance scope.
- **Technology:** isolate specific performance or runtime needs.
- **Organization:** avoid shared ownership across teams.

## Audit signals

- Services named after technical layers or tables → layer-based split.
- Two services that always change in the same pull requests or releases → wrong boundary or distributed monolith.
- Connection strings to the same database or schema in several services → common or content coupling.
- Shared library containing domain entities used by several services → hidden coupling; every change forces coordinated releases.
