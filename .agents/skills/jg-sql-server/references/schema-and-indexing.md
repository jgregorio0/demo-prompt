# Schema and indexing

## Schema design rules

- **Data types:** use the narrowest correct type (`int` vs `bigint`, `date` vs `datetime2`, `varchar` vs `nvarchar` only when Unicode is needed, `decimal(p,s)` for money). Narrow rows mean more rows per 8 KB page, fewer reads and less buffer pool memory. Avoid `(max)` types and `sql_variant` unless required; never store dates or numbers as strings.
- **Type consistency:** related columns (FK and PK, join columns, parameters) must share type, length and collation; mismatches cause `CONVERT_IMPLICIT`, scans and bad estimates.
- **Nullability:** declare `NOT NULL` whenever the domain allows it; it simplifies predicates and helps the optimizer.
- **Constraints:** declare `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE` and `CHECK`. Trusted constraints (`is_not_trusted = 0`) let the optimizer remove joins and contradictory predicates. Re-enable with `WITH CHECK` after bulk loads.
- **Normalization:** 3NF by default; denormalize, use indexed views or computed columns only with a measured read benefit and a defined update path.

## Index mechanics

- **Role:** B-trees accelerate selective navigation, deliver pre-sorted data (removing `Sort` for `ORDER BY`, `GROUP BY`, `Stream Aggregate`, `Merge Join`) and cover queries to avoid lookups.
- **Tipping point:** `Index Seek` + `Key Lookup`/`RID Lookup` is optimal only for highly selective queries; each lookup is random I/O and quickly becomes more expensive than a sequential scan. Covering indexes remove lookups and make range scans efficient.
- **Index-friendly predicates:** `=`, `>`, `<`, `>=`, `<=`, `IN`, `BETWEEN` on bare columns. Functions or arithmetic on the column (`ABS(ProductID) = 898`) prevent seeks and degrade estimates; fix the predicate or index a computed column.
- **Key order:** equality columns first, then range/inequality columns. Mixed directions (`ORDER BY a ASC, b DESC`) need matching `ASC`/`DESC` key definitions to avoid a `Sort`.
- **Index intersection:** the optimizer can combine several nonclustered indexes when cost-effective.
- **Write overhead:** every index slows `INSERT`, `UPDATE`, `DELETE`, `MERGE`, consumes disk and buffer pool and lengthens maintenance. Avoid `WITH (INDEX(...))` hints in production: they defeat optimization and fail if the index is dropped.

## Physical structures

| Structure | Characteristics and best practices |
| --- | --- |
| **Heap** | Unordered pages; rows located by an 8-byte RID. Acceptable for small lookup tables or staging tables; prone to forwarding pointers and extent fragmentation on updates. |
| **Clustered index** | Defines table order; one per table; default for `PRIMARY KEY`. Key should be **unique** (avoids the 4-byte uniqueifier), **narrow** (copied into every nonclustered index), **static** (avoids row movement) and **ever-increasing** (avoids page splits). Extreme insert concurrency on an increasing key can cause last-page insert contention (`PAGELATCH_EX`); options: `OPTIMIZE_FOR_SEQUENTIAL_KEY` (2019+), hash partitioning or In-Memory OLTP. |
| **Nonclustered index** | Secondary B-tree: key columns (max 32 columns in 2016+, 16 before; 900 bytes for clustered, 1700 bytes for nonclustered in 2016+) + clustering key (or RID). Use `INCLUDE` for covering non-key columns. Do not repeat clustering key columns in `INCLUDE`. |
| **Filtered index** | Nonclustered index with `WHERE`. Ideal for sparse columns, high `NULL` ratios or skewed status values: smaller, cheaper to maintain, more accurate statistics. Queries must match the filter (beware parameterized predicates). |
| **Columnstore** | Compressed column segments for large analytical scans with batch mode; one per table. |

## Missing indexes feature

- **DMVs:** `sys.dm_db_missing_index_group_stats`, `sys.dm_db_missing_index_groups`, `sys.dm_db_missing_index_details`, `sys.dm_db_missing_index_columns(index_handle)` (`EQUALITY`, `INEQUALITY`, `INCLUDE`). Also shown in execution plans.
- **Limitations (never apply blindly):**
  1. No suggestions for trivial plans.
  2. Only plain nonclustered indexes; never clustered, filtered or columnstore.
  3. Over-inclusive `INCLUDE` lists (often every column from `SELECT *`).
  4. Per-query scope: no consolidation across the workload; capped at 600 missing index groups; reset on restart.
- **Process:** rank by improvement measure, group suggestions per table, merge overlapping ones into existing indexes, then validate plans and write cost.

## Database Engine Tuning Advisor (DTA)

- Evaluates a whole workload with the optimizer cost model and can recommend clustered, nonclustered, filtered indexes, indexed views, partitioning and multi-column statistics.
- Uses hypothetical indexes (`WITH STATISTICS_ONLY`, `sys.indexes.is_hypothetical = 1`); drop leftovers.
- Workload sources: `.sql` files, trace files/tables, or the plan cache (top queries from `sys.dm_exec_query_stats`).
- Always validate `_dta_index_*` / `_dta_stat_*` recommendations in staging and remove redundant ones.

## Fragmentation and maintenance

- Measure with `sys.dm_db_index_physical_stats` (`avg_fragmentation_in_percent`, `avg_page_space_used_in_percent`); ignore indexes under ~1000 pages.
- Classic thresholds: ignore < 10 %; `REORGANIZE` 10–30 %; `REBUILD` > 30 %. Low page density (wasted space) often matters more than logical fragmentation on flash storage.
- `REBUILD` updates index statistics with a full scan (do not update them again right after); `REORGANIZE` does not.
- High `Page Splits/sec` signals random inserts into full pages: use sequential keys or tune `FILLFACTOR` only on affected indexes.
- Heaps: fix forwarded records by creating a clustered index (or `ALTER TABLE ... REBUILD`).

## Audit signals

- Tables without primary key or clustered index (unjustified heaps), random GUID or wide clustered keys.
- Foreign keys missing, disabled or not trusted; FK columns without supporting index.
- Duplicate or left-prefix-overlapping indexes; indexes with high `user_updates` and no seeks/scans/lookups (check uptime first).
- Hot queries with `Key Lookup`, `Sort` or scans caused by non-sargable predicates or implicit conversions.
- `nvarchar` vs `varchar` mismatches between columns and application parameters (ORM defaults).
- Leftover hypothetical (`is_hypothetical = 1`) or `_dta_` objects.
