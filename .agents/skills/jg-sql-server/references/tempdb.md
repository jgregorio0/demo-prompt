# tempdb

## Object categories

`tempdb` (`database_id = 2`) is recreated at startup and shared by the whole instance.

1. **User objects:** `#temp`, `##temp`, table variables, temporary procedures.
2. **Internal objects:** worktables and workfiles for sorts, hashes, spools, cursors, Service Broker.
3. **Version store:** row versions for snapshot isolation, RCSI, online index builds, `AFTER` triggers and MARS.

Measure the split with `tempdb.sys.dm_db_file_space_usage`; per session/task with `sys.dm_db_session_space_usage` and `sys.dm_db_task_space_usage`.

## Allocation pages

8 KB pages, 64 KB extents (mixed or uniform).

| Page | Location | Function |
| --- | --- | --- |
| PFS | Page 1, then every 8,088 pages (~64 MB) | Allocation status and free space per page. |
| GAM | Page 2, then every 511,232 pages (~4 GB) | Free extents. |
| SGAM | Page 3, then every 511,232 pages | Mixed extents with free pages. |
| DCM / BCM | Pages 6 / 7 | Differential and bulk-changed extents. |
| IAM | Dynamic | Extents of one allocation unit. |

## Allocation contention

- **DML (allocation bitmap) contention:** many concurrent sessions creating temp objects and inserting rows compete for `PAGELATCH_UP`/`PAGELATCH_EX` on PFS (`2:<file>:1`), GAM (`2:<file>:2`) and SGAM (`2:<file>:3`).
- **DDL (metadata) contention:** contention on system catalog pages from massive create/drop of temp objects; fix in code (reuse objects, fewer temp tables) or enable memory-optimized tempdb metadata (2019+).
- **Remediation:**
  1. One data file per logical processor up to 8, then add in multiples of 4 if contention persists. All files with **identical size and growth** so proportional fill stays round-robin.
  2. Pre-size files to their volume, keep autogrowth as a safety net, enable IFI.
  3. 2016+: uniform extents and grow-all-files are built in for tempdb (TF 1117/1118 no longer needed); setup creates up to 8 files. Cloud VM images may still have a single file.
  4. Keep the tempdb log on fast storage; tempdb uses `SIMPLE` recovery.

## Spills

Underestimated cardinality gives an insufficient memory grant; the operator spills to tempdb.

| Event | Operator | Fix |
| --- | --- | --- |
| `sort_warning` | `Sort` (`ORDER BY`, `DISTINCT`, merge join input) | Update statistics, provide pre-sorted data with an index. |
| `hash_warning` | `Hash Join` / `Hash Aggregate` (recursion, bailout) | Update statistics, fix estimates, add memory, evaluate other join strategies. |
| `exchange_spill` | Parallel exchanges | Avoid unnecessary `ORDER BY`, review MAXDOP and index access. |

## Design guidance

- Prefer `#temp` tables (with statistics) over table variables for large intermediate sets before 2019 (table variable deferred compilation).
- Memory-optimized table variables (`CREATE TYPE ... AS TABLE ... WITH (MEMORY_OPTIMIZED = ON)`) avoid tempdb entirely for high-frequency small sets.
- Watch the version store when enabling RCSI or snapshot: long-running transactions prevent cleanup.

## Audit signals

- One tempdb data file on a multi-core server, or files with different sizes or growth settings.
- `PAGELATCH_*` waits with `resource_description` starting with `2:`.
- tempdb on the same volume as user data or log files.
- Large internal object usage per session (spills) or a growing version store with old open transactions.
