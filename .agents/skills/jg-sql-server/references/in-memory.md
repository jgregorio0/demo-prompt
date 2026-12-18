# In-Memory OLTP and columnstore

## Choosing the engine

| Dimension | In-Memory OLTP (Hekaton) | Columnstore |
| --- | --- | --- |
| Workload | High-throughput OLTP, contention hotspots | Analytics, data warehouse, HTAP |
| Storage | Memory-resident rows; table must fit in RAM | Compressed column segments on disk, hot segments cached |
| Concurrency | Lock-free, latch-free optimistic MVCC | Regular locks and latches |
| Execution | Natively compiled modules (C → DLL) | Batch mode (~900 rows per batch) |

Combine both for operational analytics. Choose In-Memory OLTP only for proven latch/lock contention or extreme throughput needs, with a memory budget; it adds operational constraints.

## In-Memory OLTP

- **Filegroup:** `MEMORY_OPTIMIZED_DATA` filegroup for checkpoint files (not needed for data if `DURABILITY = SCHEMA_ONLY`, used for staging or session state that may be lost on restart).
- **Tables:** `WITH (MEMORY_OPTIMIZED = ON)`; at least 1 and at most 8 indexes (raised in later versions); no clustered index; indexes are rebuilt in memory at startup.
- **Hash indexes** (`NONCLUSTERED HASH WITH (BUCKET_COUNT = N)`): equality lookups only, no ranges or ordering. `BUCKET_COUNT` 1–2 × distinct keys (rounded to a power of 2). Monitor `sys.dm_db_xtp_hash_index_stats` (`avg_chain_length`, empty buckets); resize with `ALTER TABLE ... ALTER INDEX ... REBUILD WITH (BUCKET_COUNT = ...)`.
- **Nonclustered (Bw-tree) indexes:** ranges, inequalities and ordered scans.
- **Natively compiled modules** (procedures, scalar UDFs, TVFs, triggers): `WITH NATIVE_COMPILATION, SCHEMABINDING, EXECUTE AS ...` and `BEGIN ATOMIC WITH (TRANSACTION ISOLATION LEVEL = SNAPSHOT | REPEATABLE READ | SERIALIZABLE, LANGUAGE = '...')`. Statistics updates do not recompile them: run `sp_recompile` after large data changes.
- **Memory-optimized table variables** remove tempdb I/O and allocation contention.
- **Transactions:** optimistic; applications must retry on write conflicts (errors 41302, 41305, 41325, 41301).
- Advisors: Table Memory Optimization Advisor, Native Compilation Advisor, Transaction Performance Analysis report.

## Columnstore

- **Clustered columnstore (CCI):** primary storage for large fact tables; secondary rowstore indexes allowed (2016+).
- **Nonclustered columnstore (NCCI):** updatable on rowstore tables (2016+), can be filtered. Only one columnstore index per table.
- **Accelerators:** read only referenced columns, ~10× compression, batch mode, segment elimination (min/max per segment of ~1 M-row rowgroups; load data ordered by the common filter column), aggregate pushdown.
- **Maintenance:** deleted rows and open delta stores degrade scans. Monitor `sys.dm_db_column_store_row_group_physical_stats`; `REORGANIZE` (or `REBUILD`) when deleted rows ≥ 20 %. Bulk load in batches ≥ 102,400 rows to go straight to compressed rowgroups.

## Operational analytics (HTAP)

- **Disk-based OLTP tables:** add an updatable NCCI.
  - Filtered NCCI excluding hot rows (e.g. `WHERE Status = 5`) plus a rowstore index on the filter column.
  - `COMPRESSION_DELAY = N` minutes so volatile rows settle before compression.
  - Offload analytics to an Availability Group readable secondary.
  - `OPTION (IGNORE_NONCLUSTERED_COLUMNSTORE_INDEX)` if an OLTP point query picks the NCCI.
- **Memory-optimized tables:** CCI including all columns; must fit in memory (~10 % extra due to compression).

## Audit signals

- Hash indexes used for range queries, or with many empty buckets / long chains.
- Memory-optimized tables without memory monitoring or a Resource Governor pool binding.
- Natively compiled procedures never recompiled after major data changes.
- Columnstore with many open/small rowgroups or high deleted-row ratio; large analytical scans on rowstore tables that would benefit from columnstore.
