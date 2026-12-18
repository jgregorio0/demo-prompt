# {Database name} — SQL Server design

- **Date:** {YYYY-MM-DD}
- **Target platform:** {SQL Server version and edition, or Azure SQL Database / Managed Instance}
- **Status:** {Draft | Proposed | Approved}

## 1. Context and workload

{Purpose of the database and the business processes it supports}

| Critical operation | Type (read / write) | Frequency | Latency target | Rows touched |
| --- | --- | --- | --- | --- |
| {query or command} | {type} | {per second / per day} | {p95 ms} | {rows} |

- **Workload class:** {OLTP | analytics | mixed (HTAP)}
- **Volumes and growth:** {current size, rows of main tables, yearly growth}
- **Concurrency:** {concurrent users or sessions, peak hours}
- **Assumptions:** {every assumption not confirmed by the user}

## 2. Data model

```mermaid
erDiagram
    {ENTITY_A} ||--o{ {ENTITY_B} : {relationship}
```

| Table | Purpose | Clustered key (justification) | Estimated rows | Storage (rowstore / columnstore / memory-optimized) |
| --- | --- | --- | --- | --- |
| {schema.table} | {purpose} | {key and why it is unique, narrow, static, increasing} | {rows} | {engine} |

**Denormalization and integrity decisions:** {deviations from 3NF, constraints, computed columns, indexed views and their justification}

## 3. DDL

```sql
{CREATE TABLE statements with data types, NOT NULL, PRIMARY KEY, FOREIGN KEY, UNIQUE and CHECK constraints}
```

## 4. Index strategy

| Index | Table | Keys | INCLUDE | Filter | Serves query | Write cost note |
| --- | --- | --- | --- | --- | --- | --- |
| {name} | {table} | {columns and order} | {columns} | {predicate or none} | {critical operation} | {impact} |

```sql
{CREATE INDEX statements}
```

## 5. Query and transaction guidelines

- **Isolation level:** {READ COMMITTED | RCSI | SNAPSHOT} — {justification}
- **Access patterns:** {stored procedures, ORM, parameterization rules, type matching}
- **Transaction rules:** {scope, object access order, retry policy for deadlocks or write conflicts}

## 6. Physical layout and configuration

| Area | Decision |
| --- | --- |
| Files and volumes | {data, log, tempdb placement, pre-sizing, fixed-MB growth} |
| tempdb | {number of files, size} |
| Memory | {max server memory} |
| Parallelism | {MAXDOP, cost threshold for parallelism} |
| Database options | {compatibility level, recovery model, auto statistics, Query Store settings} |
| Compression and partitioning | {decision and justification} |

## 7. Operations

- **Statistics and index maintenance:** {schedule, thresholds, sample rates}
- **Monitoring:** {baselines, counters, waits, Extended Events sessions, Query Store review}
- **Backup and recovery:** {strategy aligned with recovery model, RPO/RTO}

## 8. Risks and trade-offs

| Risk or trade-off | Impact | Mitigation |
| --- | --- | --- |
| {risk} | {impact} | {mitigation} |
