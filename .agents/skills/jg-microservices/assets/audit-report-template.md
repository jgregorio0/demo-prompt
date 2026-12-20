# {System name} — Microservices audit

- **Date:** {YYYY-MM-DD}
- **Scope:** {repositories, services, documents reviewed}
- **Evidence:** {list of files, manifests, diagrams or ADRs analyzed}

## 1. Overall assessment

{3–6 sentences: architectural maturity, main risk, and whether services are independently deployable today}

**Strengths:**

- {strength with evidence}

## 2. Inventory

| Service | Data stores (owned / accessed) | Sync dependencies | Events published / consumed | Owning team |
| --- | --- | --- | --- | --- |
| {service} | {stores} | {services} | {events} | {team or unknown} |

{Optional Mermaid diagram of the actual dependency graph}

## 3. Scorecard

| Dimension | Rating (Good / Needs work / Critical / Not assessed) | Key finding IDs |
| --- | --- | --- |
| Boundaries and coupling | {rating} | {IDs} |
| Data ownership | {rating} | {IDs} |
| Communication and contracts | {rating} | {IDs} |
| Workflows and consistency | {rating} | {IDs} |
| Build and deployment | {rating} | {IDs} |
| Testing | {rating} | {IDs} |
| Observability | {rating} | {IDs} |
| Security | {rating} | {IDs} |
| Resiliency | {rating} | {IDs} |
| Scaling | {rating} | {IDs} |
| User interfaces | {rating} | {IDs} |
| Organization and governance | {rating} | {IDs} |

## 4. Findings

Ordered by severity (high, medium, low).

### {ID} — {short title}

- **Severity:** {High | Medium | Low}
- **Dimension:** {dimension}
- **Evidence:** {file:line, manifest, diagram or statement}
- **Problem:** {what is wrong, naming the principle or anti-pattern}
- **Impact:** {effect on independent deployability, integrity, security, availability or delivery}
- **Proposal:** {concrete pattern and steps}

## 5. Remediation roadmap

| Order | Finding IDs | Action | Effort (S / M / L) | Expected benefit |
| --- | --- | --- | --- | --- |
| 1 | {IDs} | {quick win} | {effort} | {benefit} |

## 6. Not assessed

- {dimension or area} — {missing evidence needed to assess it}
