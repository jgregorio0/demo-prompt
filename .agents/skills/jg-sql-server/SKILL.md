---
name: jg-sql-server
description: Designs and audits SQL Server databases for correctness and performance - schema and data types, indexes (clustered, nonclustered, filtered, columnstore), sargable T-SQL and MERGE, statistics and cardinality estimation, execution plans, wait statistics, locking/blocking/deadlocks, Query Store and plan regressions, instance and database configuration (MAXDOP, memory, compatibility level), tempdb, In-Memory OLTP, storage and transaction log. Use it when the user asks to design a SQL Server schema or index strategy, write, review or optimize DDL or T-SQL, audit or health-check a SQL Server instance or database, diagnose slow queries, high CPU, waits, blocking, deadlocks, tempdb contention or I/O latency, or interpret DMV, Query Store or execution plan output. Spanish triggers: diseñar base de datos SQL Server, auditar base de datos, revisar índices, optimizar consultas T-SQL, consultas sargables, consultas lentas, bloqueos, esperas, rendimiento SQL Server.
---

# SQL Server Database Architect (design and audit)

Design SQL Server databases, or audit existing ones, so that the schema stays correct and the workload runs with predictable performance (based on *High Performance SQL Server*, Benjamin Nevarez). Every recommendation is checked against one question: **does it reduce the real bottleneck (execution time or wait time) without adding hidden write, memory or maintenance cost?**

Terminology (use these terms consistently):

- **Workload**: the set of queries, their frequency and their read/write ratio (OLTP, analytics or mixed).
- **Bottleneck**: the dominant component of query duration, either execution (CPU work) or a specific wait type.
- **Evidence**: DDL, T-SQL, execution plans, DMV or Query Store output, configuration values or counters.
- **Finding**: an audit result with severity, evidence, impact and proposal.

## Working mode

Identify the request type first:

- **Design** (new database, new tables, index strategy, migration to In-Memory OLTP or columnstore) → "Design workflow".
- **Audit** (existing DDL, T-SQL, plans, DMV output, configuration, a slow query or an instance health check) → "Audit workflow".

Infer context from the conversation and the repository (migrations, `.sql` files, ORM mappings, connection strings, docs) before asking. Ask at most 3 questions, only about what changes the outcome: SQL Server version and edition (or Azure SQL), workload type and volumes, and whether you can run queries against the server. Record every other assumption explicitly in the deliverable.

## Reference map

Read only the files the current step needs:

| File | Read it when |
| --- | --- |
| `references/schema-and-indexing.md` | Designing tables, keys, data types, constraints or indexes; reviewing DDL; missing/unused index analysis. |
| `references/sargable-queries.md` | Writing, reviewing or rewriting T-SQL predicates, joins or `MERGE`; non-sargable patterns and implicit conversions. |
| `references/query-processing.md` | Reading execution plans, operators, memory grants, statistics, cardinality estimation, parameter sniffing. |
| `references/waits-and-concurrency.md` | Diagnosing waits, CPU pressure, blocking, deadlocks, latches, spinlocks, isolation levels. |
| `references/query-store.md` | Plan regressions, plan forcing, top consumers history, upgrades with compatibility level changes. |
| `references/configuration.md` | Instance, database or OS settings, trace flags, CE version, optimizer hotfixes. |
| `references/tempdb.md` | tempdb layout, allocation contention, spills, version store growth. |
| `references/in-memory.md` | In-Memory OLTP (memory-optimized tables, native compilation) or columnstore and operational analytics. |
| `references/monitoring.md` | Performance counters, baselines, diagnostic DMVs, Extended Events. |
| `references/storage.md` | File layout, sizing, autogrowth, VLFs, RAID, compression, delayed durability, I/O latency. |
| `scripts/audit-queries.sql` | Running or proposing diagnostic T-SQL during an audit (read-only queries, grouped by area). |

## Design workflow

Follow the steps in order: indexing before the workload is known produces indexes that are never used but slow every write.

1. **Characterize the workload.** List the critical queries and commands, their frequency, latency targets, data volumes and growth, read/write ratio and concurrency. Classify it as OLTP, analytics or mixed (HTAP).
2. **Model the schema.** Normalize to 3NF by default and denormalize only with a measured reason. Choose the narrowest correct data type for each column, declare `NOT NULL`, primary keys, foreign keys, `UNIQUE` and `CHECK` constraints (trusted constraints help the optimizer and protect integrity).
3. **Choose the clustered index** for every table: unique, narrow, static and ever-increasing by default. Justify every heap and every wide or random (e.g. `uniqueidentifier` with `NEWID()`) clustering key.
4. **Design nonclustered indexes from the critical queries**: equality columns first, then range columns, `INCLUDE` for covering, filtered indexes for sparse or skewed predicates, index every foreign key used in joins or deletes. Balance read gains against write cost; avoid duplicate and overlapping indexes.
5. **Pick the storage engine per table**: rowstore by default; clustered or nonclustered columnstore for large analytical scans; memory-optimized tables only for proven latch/lock contention or extreme throughput, with the memory budget sized.
6. **Write sargable, set-based T-SQL** (patterns in `references/sargable-queries.md`): bare columns in predicates, matching parameter and column types, no scalar UDFs in hot paths, short transactions that touch objects in a consistent order, explicit isolation level (evaluate RCSI for read/write contention).
7. **Plan the physical layout and configuration**: separate data, log and tempdb volumes, pre-sized files with fixed-MB growth, multiple equal tempdb files, `max server memory`, `MAXDOP`, `cost threshold for parallelism`, Query Store on, auto statistics on plus a maintenance job.
8. **Plan operations**: statistics and index maintenance, Query Store retention, baselines for counters and waits, backup compression.
9. **Deliver** following "Output format" and run the "Verification checklist". Fix every failed item or record it as a justified trade-off.

For a change to an existing database (e.g. adding a table or an index), follow its existing conventions and run only the steps affected by the change.

## Audit workflow

1. **Collect evidence.** Use what the user provides (DDL, T-SQL, actual execution plans, DMV/Query Store output, `sp_configure` values, counters). If you can run queries, use the read-only queries in `scripts/audit-queries.sql` (on Azure SQL Database skip the instance-level sections listed in its header and do not report instance settings the platform manages); never run DDL, DML, `DBCC` write commands, `sp_configure` changes or plan forcing without explicit confirmation.
2. **Locate the bottleneck before tuning.** For performance complaints, split duration into execution time and wait time (waits and queues): tuning plans only reduces execution time. Identify the top waits and the top consuming queries, then go to the dimension they point to.
3. **Evaluate each dimension with evidence** by reading only its reference file (statistics are in `query-processing.md`, non-sargable code in `sargable-queries.md`): schema and indexing, queries and plans, statistics, concurrency, configuration, tempdb, in-memory/columnstore, storage and log, monitoring and Query Store. Skip dimensions with no evidence and list them under "Not assessed" instead of guessing.
4. **Classify findings** by severity:
   - **High**: risks data integrity, availability or causes severe, sustained degradation (missing primary keys or foreign keys on critical data, `NOLOCK` on data that must be consistent, default `max server memory`, single tempdb file with allocation contention, `RAID 0` or log on the data volume, untested trace flags, shrink jobs, Query Store read-only due to full storage, autogrowth in percent on large files).
   - **Medium**: measurable performance or maintenance cost (non-sargable predicates, implicit conversions, key lookups on hot queries, unused or duplicate indexes, stale statistics, spills, excessive VLFs, `MAXDOP 1` at instance level, parameter sniffing without mitigation).
   - **Low**: hygiene and consistency (naming, oversized but harmless data types, missing descriptions, counters without baseline).
5. **Propose remediation** for every finding: the concrete change (DDL, setting or query rewrite), how to validate it (plan, Query Store, counter or wait to compare before and after) and its order (quick, low-risk wins first; changes requiring restarts or rebuilds in a maintenance window).
6. **Deliver** following "Output format". Apply changes to code or the server only if the user confirms.

## Output format

**Design**: a Markdown design document following `assets/design-doc-template.md`, saved in the project's documentation folder (e.g. `doc/` or `docs/`) and named after the database (e.g. `sales-db-sqlserver-design.md`). Replace every `{...}` field, include a Mermaid ER diagram and the DDL for tables and indexes.

**Audit**: a Markdown report following `assets/audit-report-template.md`, saved next to the other project docs (e.g. `sales-db-sqlserver-audit.md`). Replace every `{...}` field and use finding IDs `<DIMENSION>-<n>` with the prefixes `SCH`, `IDX`, `QRY`, `STAT`, `CONC`, `CFG`, `TMP`, `MEM`, `STO`, `MON` (e.g. `IDX-1`).

The only exception: for short questions about a single decision or a single query (e.g. "should this column be in the key or in `INCLUDE`?", "why does this query scan?", "make this `WHERE` sargable"), answer inline with the recommendation, the reasoning and the main trade-off, without creating files.

## Verification checklist

- [ ] The workload, volumes and SQL Server version/edition are explicit or recorded as assumptions.
- [ ] Every table has a primary key and a justified clustered index (or a justified heap); data types are the narrowest correct ones and match across related columns.
- [ ] Foreign keys and constraints are declared and trusted; foreign key columns used in joins are indexed.
- [ ] Every proposed index is tied to a query; no duplicate or overlapping indexes; write overhead was considered.
- [ ] Missing-index DMV or DTA suggestions were consolidated and validated, never applied blindly.
- [ ] Critical queries are sargable, with matching types and no scalar UDFs or `SELECT *` in hot paths.
- [ ] Performance findings start from the measured bottleneck (waits or execution), not from generic rules.
- [ ] `max server memory`, `MAXDOP` and `cost threshold for parallelism` are set explicitly; any trace flag is justified and tested.
- [ ] tempdb has multiple equal-sized files; data, log and tempdb are on separate volumes; files are pre-sized with fixed growth.
- [ ] Query Store is enabled with production-sized storage; forced plans are documented as temporary fixes.
- [ ] Every finding has evidence, and every remediation has a validation method.

## Common mistakes

- **Tuning without measuring waits:** turning scans into seeks does nothing if the query is waiting on locks or the log. Find the bottleneck first.
- **Applying missing-index suggestions blindly:** they ignore existing indexes and other queries, over-include columns and never suggest clustered or filtered indexes. Consolidate per table.
- **`NOLOCK` as a blocking fix:** it returns dirty, duplicated or missing rows. Shorten transactions, add the right index or evaluate RCSI.
- **`MAXDOP 1` because of `CXPACKET`:** `CXPACKET` is a symptom; look at the wait of the slowest parallel thread (often stale statistics or skew).
- **Random GUID clustered keys:** cause page splits, fragmentation and wide nonclustered indexes. Use `IDENTITY`/sequence or `NEWSEQUENTIALID()`, and keep the GUID as a nonclustered unique key if needed.
- **Plan forcing or trace flags as permanent fixes:** data changes and the forced plan or flag becomes the next regression. Fix statistics, indexes or the query.
- **Shrinking files and percent autogrowth:** shrinking fragments indexes and the next growth stalls the workload; percent growth produces huge or many tiny growth events and VLFs.
- **Auditing without evidence:** state the source of each finding (DDL file, plan, DMV output, setting); mark unverifiable areas as "Not assessed".
