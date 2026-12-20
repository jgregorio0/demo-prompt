# Workflows, transactions and consistency

## ACID vs sagas

- **Avoid two-phase commit (2PC):** distributed transactions lock resources across services, increase latency and reduce overall availability. If two pieces of data need strict ACID atomicity, keep them in the same database and service.
- **Saga:** splits a long-running business process into a sequence of independent local ACID transactions, with eventual consistency and explicit handling of business failures.
- **Recovery:**
  - **Backward recovery:** compensating transactions perform a semantic rollback. Put steps most likely to fail early to reduce compensations.
  - **Forward recovery:** persistent retries until the step completes.
  - Combine both as needed per step.

## Orchestration vs choreography

| Saga type | How it works | Strengths | Risks | Use when |
| --- | --- | --- | --- | --- |
| Orchestrated | A central coordinator drives the flow with request-response. | High visibility of the process state. | More coupling; logic can concentrate in the orchestrator (mitigate with one orchestrator per flow). | **One team** owns the whole process. |
| Choreographed | Services react autonomously to events; no coordinator. | Minimal coupling; responsibility spread across teams. | Global state is implicit; needs correlation IDs to track it. | The process spans **several teams**. |

Prefer code over rigid visual BPM tools to implement either.

## CAP in practice

During a **network partition (P)** choose per operation:

- **CP:** refuse requests when consistency across nodes cannot be guaranteed (sacrifices availability; needs coordination and locks).
- **AP:** always answer, possibly with stale data (**eventual consistency**), and resynchronize after the partition heals.

Nuances:

- **CA systems do not exist** in distributed networks.
- The choice is not global: it varies per service, per operation (e.g. AP reads, CP writes) or via tunable quorums.
- Software mirrors the physical world (stock may be damaged in a warehouse): strict DB consistency does not remove discrepancies with reality, so AP is often the pragmatic choice.

## Data ownership checklist

- One owner per mutable entity; others hold read-only copies fed by events or query the owner.
- Reporting via a reporting database projection, not by reading service databases.
- Idempotency keys on operations that may be retried by sagas.

## Audit signals

- Distributed transaction managers (XA, MSDTC, 2PC) across services.
- Sagas without compensations or without a defined failure state.
- Choreographies with no correlation ID and no way to see where a process is stuck.
- A single "process" or "workflow" service that contains rules of many domains (god orchestrator).
