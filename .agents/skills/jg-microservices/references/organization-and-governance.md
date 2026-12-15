# Organization and governance

## Loosely coupled organizations

- Adopting microservices without decentralizing team structure and decision making cancels the benefits: you pay the distribution cost without gaining agility.
- **Decoupled team indicators (Accelerate):** a team can redesign its system without permission or forcing changes on others, finish work without constant external coordination, deploy on demand, test in isolation and release during working hours without downtime.
- **Conway's law:** systems copy the organization's communication structure; modular organizations produce modular, less defective architectures.
- **Inverse Conway maneuver:** deliberately design team structure (two-pizza teams, geography) to induce the desired architecture.

## Team size and scaling

- Optimal team size: **5 to 10 people** (performance drops above ~9). Business units up to ~150 people (Dunbar's number).
- **Brooks's law:** adding people to non-parallelizable work delays it. Scale by splitting work into independent streams and defining a clear **team API** (how others interact with the team, its code, roadmap and pull requests).
- **Purposeful autonomy:** give teams authority and tools to decide locally; do not copy external models (e.g. "the Spotify model") without their context.

## Ownership models

| Model | Mechanism | Advantages | Risks |
| --- | --- | --- | --- |
| Strong ownership | One team exclusively owns one or more services, ideally for the full lifecycle (design, code, deploy, support, retire). | Maximum autonomy, less coordination, local optimization. | Silos or excessive technology divergence if unbalanced. |
| Collective ownership | Anyone can change any service. | Easy reallocation; fine inside one team or small orgs (< ~20 people). | At scale requires heavy standardization and coordination, coupling the organization. |

Orphaned services: if teams align with bounded contexts, stable services keep a natural owner in that domain's team.

## Enabling teams, communities and platform

- **Enabling teams:** cross-cutting specialists (architecture, security, UX) coaching stream-aligned teams, balancing global consistency vs local optimization.
- **Communities of practice:** informal peer learning that feeds real needs back to enabling and platform teams.
- **Platform and paved road:** a self-service platform (deployment, observability, credentials, mTLS) run as an **internal product** for developers. Make the recommended path so easy that teams adopt it voluntarily (measure adoption), allowing justified exceptions instead of hard blocks.

## Shared services and code review

- A service flooded with external pull requests: reassign ownership, split it by domain, adopt **internal open source** (core maintainers review external contributions on mature services), or as a last resort pluggable architectures/per-country libraries.
- **Change reviews:** prefer pair programming (or occasional ensemble programming) or immediate, synchronous peer review. Avoid external approval boards that slow delivery.
- Align team boundaries with time zones; the move to "you build it, you run it" needs empathy, gradual support, training and strategic hiring.

## The evolutionary architect

- Software is malleable and keeps evolving after production; architecture is a social construct and the sum of everyday decisions, not ivory-tower diagrams.
- **Town planner:** define **zones** (service or team boundaries) with clear rules at the borders and freedom inside; focus on connectivity and flow between zones.
- **Habitability:** the ecosystem must be understandable and productive for its maintainers; architects work with teams (pairing, ensembles).

### Goals, principles and practices

| Level | Change rate | Examples |
| --- | --- | --- |
| Strategic goals | Business, long term. | International expansion, customer self-service. |
| Principles | Few (< 10), stable. | Teams own the full lifecycle; data portability. |
| Practices | Concrete, change often. | REST/HTTP, isolated cloud accounts, centralized logs. |

**Fitness functions:** automated tests and metrics that continuously check key architectural characteristics (latency < 100 ms, coupling metrics, cycle time).

### Governance

- The architect acts as an enabling team, often with the tech leads of each team, intervening only when a team heads towards serious risk, and making product owners co-responsible for technical debt.
- **Required standard ("good citizen")**, non-negotiable across services:
  - Uniform monitoring: standardized logs and health metrics.
  - Bounded interfaces: one or two integration styles, shared pagination and versioning rules.
  - Architectural safety: mandatory circuit breakers and correct response code semantics (`2xx`, `4xx`, `5xx`).
- **Paved road governance:** exemplars (real production services as references) and optional **service templates** preconfiguring telemetry, security and resiliency, instead of mandatory monolithic frameworks; lean on the service mesh for cross-cutting capabilities.
- **Technical debt and exceptions:** track debt as a conscious decision; document exceptions; if an exception repeats, evolve the practice.

### Architect responsibilities

Vision, empathy, collaboration, adaptability, autonomy (balance global standards with local freedom) and governance (make the right thing the easy thing).

## Audit signals

- Services without a named owning team, or owned by several teams.
- Teams that cannot deploy without coordinating with other teams or a release board.
- Mandatory shared framework that every service must upgrade in lockstep.
- No documented principles or minimum service standards.
