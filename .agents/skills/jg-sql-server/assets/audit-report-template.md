# {Database or instance name} — SQL Server audit

- **Date:** {YYYY-MM-DD}
- **Scope:** {instance, databases, queries or code reviewed}
- **Platform:** {SQL Server version, edition, CPUs, memory, VM or physical}
- **Evidence:** {DDL files, plans, DMV/Query Store output, configuration, counters analyzed}
- **Data window:** {sqlserver_start_time or period covered by cumulative data}
- **Assumptions:** {every assumption not confirmed by the user or the evidence}

## 1. Overall assessment

{3–6 sentences: overall health, the dominant bottleneck (execution or specific waits), and the main risk}

**Strengths:**

- {strength with evidence}

## 2. Bottleneck analysis

| Rank | Wait type or resource | % of wait time | Signal wait % | Interpretation |
| --- | --- | --- | --- | --- |
| 1 | {wait type} | {pct} | {pct} | {what it points to} |

| Rank | Query (hash or id) | Executions | Total CPU ms | Avg logical reads | Main issue |
| --- | --- | --- | --- | --- | --- |
| 1 | {id} | {count} | {cpu} | {reads} | {issue} |

## 3. Scorecard

| Dimension | Rating (Good / Needs work / Critical / Not assessed) | Key finding IDs |
| --- | --- | --- |
| Schema and data types (`SCH`) | {rating} | {IDs} |
| Indexing (`IDX`) | {rating} | {IDs} |
| Queries and plans (`QRY`) | {rating} | {IDs} |
| Statistics (`STAT`) | {rating} | {IDs} |
| Concurrency (`CONC`) | {rating} | {IDs} |
| Configuration (`CFG`) | {rating} | {IDs} |
| tempdb (`TMP`) | {rating} | {IDs} |
| In-memory and columnstore (`MEM`) | {rating} | {IDs} |
| Storage and log (`STO`) | {rating} | {IDs} |
| Monitoring and Query Store (`MON`) | {rating} | {IDs} |

## 4. Findings

Ordered by severity (high, medium, low).

### {ID} — {short title}

- **Severity:** {High | Medium | Low}
- **Dimension:** {dimension}
- **Evidence:** {file:line, plan operator, DMV row, setting value}
- **Problem:** {what is wrong, naming the rule or anti-pattern}
- **Impact:** {effect on integrity, latency, throughput, availability or maintenance}
- **Proposal:** {concrete DDL, setting or query rewrite}
- **Validation:** {plan, wait, counter or Query Store metric to compare before and after}

## 5. Remediation roadmap

| Order | Finding IDs | Action | Effort (S / M / L) | Requires downtime or maintenance window | Expected benefit |
| --- | --- | --- | --- | --- | --- |
| 1 | {IDs} | {quick win} | {effort} | {yes / no} | {benefit} |

## 6. Not assessed

- {dimension or area} — {missing evidence needed to assess it}
