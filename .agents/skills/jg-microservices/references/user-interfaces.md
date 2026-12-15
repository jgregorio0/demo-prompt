# User interfaces

## Ownership

- **Dedicated frontend team problem:** a horizontal UI team creates bottlenecks and hand-offs, and distances backend developers from users.
- **Stream-aligned teams (preferred):** cross-functional teams own a vertical business slice end to end (UI + services + data).
- **Specialists** (iOS, Android, UX, accessibility): embed them in teams or group them in **enabling teams** acting as internal consultants and running communities of practice.
- **Visual consistency:** living style guides and shared component libraries built by enabling teams; some organizations accept less uniformity for more speed and autonomy.

## Composition patterns

| Pattern | Mechanism | Advantages | Risks / when to use |
| --- | --- | --- | --- |
| Monolithic frontend | One client app (e.g. SPA) calls many services directly. | Simple for a single team; unified experience. | Contention with several teams; hard to tailor payloads per device. |
| Micro frontends | Independent frontend apps composed into one experience. | End-to-end independent deployability for stream-aligned teams. | Hard for highly cross-cutting interactions; page weight can grow. |
| Page-based decomposition | Different routes/pages served by different services. | Technically simple (standard navigation). | **Default** for traditional page/document websites. |
| Widget-based decomposition | Independent components share a screen and talk via browser events. | Rich SPAs; different teams or framework versions on one screen. | Needs an assembly container and automated control of duplicated dependency size. |
| Self-contained systems | Autonomous end-to-end web systems with no shared UI or business code. | Maximum team autonomy; async communication. | Overly prescriptive (excludes native mobile and gRPC clients). |

## Devices, aggregation and BFF

- **Central aggregating gateway (anti-pattern with many teams):** one intermediary that aggregates and filters for every UI grows, accumulates business logic and becomes an organizational bottleneck.
- **Backend for frontend (BFF):** an aggregation backend dedicated to **one user experience** (iOS, Android, web, third parties), owned by the team that owns that UI.
  - **"One experience, one BFF."** If iOS and Android diverge in flow or team, split their BFFs.
  - Reuse across BFFs: do not merge them back. Extract duplication into internal libraries (carefully) or promote it to a **domain service** on the third repetition (rule of three).
- **GraphQL at the edge:** typed queries with server-side resolvers; clients fetch exactly the fields they need in one request. Good for dynamic BFFs and fewer mobile round trips.
- **Hybrid:** mix patterns per channel (widgets on web, BFF for mobile), always keeping business logic in domain services, never in intermediate layers.

## Audit signals

- A single BFF or gateway serving every channel, maintained by a separate team.
- Business rules (pricing, eligibility, validation) implemented in the BFF or frontend only.
- One frontend team receiving requests from every backend team.
