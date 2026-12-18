# Query processing, plans and statistics

## Compilation pipeline

1. **Parsing (algebrizer):** syntax check, logical tree.
2. **Binding:** name resolution, permissions, object existence.
3. **Plan cache lookup:** reuse avoids optimization. A plan is recompiled when schema or indexes change (correctness) or statistics become outdated (optimality).
4. **Optimization:** cost-based search in the Memo with transformation rules, up to 3 exploration phases. Join ordering is NP-hard; the optimizer can time out (`sys.dm_exec_query_optimizer_info` counter `timeout`).
5. **Cardinality and cost estimation:** statistics (histogram, density, string tries) plus assumptions (uniformity, independence, containment, inclusion).

**Parameter sniffing:** the plan is built for the first parameter values. With skewed data, reuse can be very suboptimal. Mitigations by scope: `OPTION (RECOMPILE)` for infrequent catch-all queries, `OPTIMIZE FOR`, filtered statistics/indexes, splitting procedures, Query Store plan forcing as a temporary fix, Parameter Sensitive Plan optimization (2022+, compatibility level 160).

## Execution model

- **Row mode:** iterators with `Open()`, `GetRow()`, `Close()`; control flows root to leaf, data leaf to root.
- **Batch mode:** vectors of ~900 rows; columnstore (and rowstore in 2019+ with compatibility level 150).
- **Blocking operators:** `Sort`, `Hash Join` (build side) and `Hash Aggregate` consume all input before producing rows and need memory grants.

## Physical operators

| Category | Operators and when they are good |
| --- | --- |
| Data access | Heap: `Table Scan`, `RID Lookup`. Clustered: `Clustered Index Scan`/`Seek`. Nonclustered: `Index Scan`/`Seek` + `Key Lookup` if not covering. |
| Aggregation | `Stream Aggregate`: needs sorted input, cheap. `Hash Aggregate`: large unsorted input, needs memory. |
| Joins | `Nested Loops`: small outer + indexed inner (cost ∝ outer × inner). `Merge Join`: equality, both inputs sorted (cost ∝ outer + inner). `Hash Join`: equality, large unsorted inputs; build on the smaller input; spills to tempdb if the grant is too small. |
| Parallelism | `Distribute`, `Gather`, `Repartition Streams` when serial cost > `cost threshold for parallelism` and MAXDOP allows > 1 CPU. |
| DML | Read phase (locate rows) then write phase (modify data and indexes, check constraints, fire triggers). Wide plans update every affected index. |

## Memory grants

- Workspace memory for `Sort`, `Hash Join`, `Hash Aggregate`, separate from the buffer pool.
- Managed by the resource semaphore (FIFO queue) plus a small-query semaphore (< 5 MB, cost < 3).
- **Too low** (underestimated rows): spills to tempdb (`sort_warning`, `hash_warning`, `exchange_spill`).
- **Too high** (overestimated rows, wide `varchar(max)` columns): queries wait on `RESOURCE_SEMAPHORE`; `Memory Grants Pending > 0`.
- Compare `total_grant_kb`, `total_used_grant_kb`, `total_ideal_grant_kb` in `sys.dm_exec_query_stats` (2016+). Memory grant feedback (2017+/2019+) adjusts repeated queries.

## Statistics

- **Auto-update thresholds:** legacy `500 + 20 % × rows` (tables > 500 rows). Compatibility level 130+ (or TF 2371) uses the lesser of that and `√(1000 × rows)`: for 1 B rows the threshold drops from 200 M to 1 M modifications. The new formula is lower from roughly 20,000 rows upward (e.g. 5,000 vs 5,500 at 25,000 rows).
- Auto-update runs synchronously during optimization with a small sample. Keep `AUTO_CREATE_STATISTICS` and `AUTO_UPDATE_STATISTICS` on **and** schedule maintenance driven by `sys.dm_db_stats_properties.modification_counter`, with higher sample rates or `FULLSCAN` for skewed key columns.
- Consider `AUTO_UPDATE_STATISTICS_ASYNC` when synchronous updates cause compile stalls on large tables.
- Multi-column and filtered statistics help correlated or skewed predicates.

## Cardinality estimator (CE)

- Legacy CE (70): compatibility level ≤ 110. New CE: 120 (2014), refined in 130+; better correlation and join estimates, occasional regressions.
- Roll back without lowering compatibility level: `ALTER DATABASE SCOPED CONFIGURATION SET LEGACY_CARDINALITY_ESTIMATION = ON` (database), `OPTION (USE HINT('FORCE_LEGACY_CARDINALITY_ESTIMATION'))` or `OPTION (QUERYTRACEON 9481)` (query), `DBCC TRACEON(9481, -1)` (instance).

## Reading an actual plan

1. Compare estimated vs actual rows per operator: large gaps point to statistics, non-sargable predicates, table variables, multi-statement TVFs or parameter sniffing.
2. `ActualRowsRead` much larger than `ActualRows` means a residual predicate: the index does not match the filter.
3. Look for warnings: implicit conversion, spills, missing index, no join predicate, unmatched filtered index.
4. Find the expensive operators by actual elapsed/CPU and logical reads (`RunTimeCountersPerThread`), not only by estimated cost percentages.
5. Check parallelism skew: one thread processing most rows.

## Audit signals

- Scalar UDFs, multi-statement TVFs or table variables with large row counts in hot queries (pre-2019 they force poor estimates or serial plans).
- `CONVERT_IMPLICIT` on columns, functions on indexed columns, leading-wildcard `LIKE`, `OR` across different columns, catch-all `(@p IS NULL OR col = @p)`.
- Many single-use plans in the cache (ad hoc workload) or high `SQL Re-Compilations/sec`.
- Spill warnings, memory grants far above used memory, optimizer timeouts on critical queries.
