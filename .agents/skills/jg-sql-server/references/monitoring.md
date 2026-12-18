# Monitoring and diagnostics

## Principles

- **Baselines over magic numbers:** compare against the system's own history. Static thresholds such as PLE 300 s are obsolete on large-memory servers.
- **Telemetry pillars:**
  1. Performance counters (PerfMon, `sys.dm_os_performance_counters`).
  2. DMVs/DMFs (real-time and cumulative engine state).
  3. Extended Events (SQL Trace / Profiler are deprecated).
  4. Query Store (plan and runtime history) and, where used, the Management Data Warehouse.
- Correlate: a counter shows the symptom, waits point to the resource, DMVs and plans identify the query.

## Key counters

| Object | Counter | Meaning |
| --- | --- | --- |
| `SQL Statistics` | `Batch Requests/sec`, `SQL Compilations/sec`, `SQL Re-Compilations/sec` | Throughput; compilations high relative to batches indicate ad hoc workload or plan invalidation. |
| `Databases` | `Log Growths`, `Log File(s) Size`, `Data File(s) Size`, `Transactions/sec` | Growths > 0 indicate undersized files and growth stalls. |
| `Databases` | `Log Flushes/sec`, `Log Flush Waits/sec`, `Log Flush Wait Time`, `Log Flush Write Time (ms)` | Log write latency. |
| `Buffer Manager` / `Buffer Node` | `Page life expectancy` (per NUMA node), `Page reads/sec`, `Page writes/sec`, `Checkpoint pages/sec` | Sustained PLE drops and high physical reads: memory pressure or scans. |
| `Memory Manager` | `Total Server Memory`, `Target Server Memory`, `Memory Grants Pending` | `Total = Target` with grants pending: internal memory pressure. |
| `Access Methods` | `Page Splits/sec`, `Forwarded Records/sec`, `Full Scans/sec` | Random inserts, heap forwarding, scan-heavy workload. |
| `General Statistics` / `Locks` / `Latches` | `Processes blocked`, `Lock Waits/sec`, `Average Latch Wait Time (ms)` | Concurrency contention. |
| `Processor` / `Process(sqlservr)` / `System` | `% Processor Time`, `Processor Queue Length` | Confirm SQL Server is the CPU consumer. |
| `PhysicalDisk` / `LogicalDisk` | `Avg. Disk sec/Read`, `Avg. Disk sec/Write`, `Avg. Disk Queue Length` | Storage latency and queuing. |

**Reading `sys.dm_os_performance_counters` by `cntr_type`:**

- `65792`: point-in-time value, use directly.
- `272696576`: cumulative; take two snapshots and divide the delta by elapsed seconds.
- `537003264`: ratio; divide by the matching `1073939712` base row.

## Diagnostic DMVs

| DMV / DMF | Use |
| --- | --- |
| `sys.dm_exec_requests`, `sys.dm_exec_sessions`, `sys.dm_os_waiting_tasks` | Running work, waits, blocking chains. |
| `sys.dm_os_wait_stats`, `sys.dm_exec_session_wait_stats` | Cumulative waits (deltas). |
| `sys.dm_exec_query_stats` + `sys.dm_exec_sql_text` + `sys.dm_exec_query_plan` | Top cached queries by CPU, reads, duration, grants. |
| `sys.dm_exec_query_optimizer_info` | Optimizations, trivial plans, timeouts. |
| `sys.dm_exec_query_memory_grants` | Grants pending (`grant_time IS NULL`) and sizes. |
| `sys.dm_io_virtual_file_stats` | Per-file read/write latency (`io_stall_*_ms / num_of_*`). |
| `sys.dm_os_volume_stats` | Volume capacity and free space. |
| `sys.dm_db_index_usage_stats` | Seeks, scans, lookups, updates per index since startup. |
| `sys.dm_db_index_physical_stats` | Fragmentation and page density. |
| `sys.dm_db_missing_index_*` | Missing index suggestions; consolidate per table, never apply blindly. |
| `sys.dm_db_stats_properties` | Statistics age and modification counter. |
| `sys.dm_os_sys_info`, `sys.dm_os_windows_info` | CPUs, memory, NUMA, VM detection, start time. |
| `sys.dm_os_spinlock_stats` | Spinlock contention. |

Cumulative DMVs reset at restart: always report `sqlserver_start_time` with findings based on them.

## Execution plan diagnostics (2016+)

- Actual plans include `RunTimeCountersPerThread`: `ActualRows`, `ActualRowsRead`, `ActualLogicalReads`, `ActualPhysicalReads`, `ActualCPUms`, `ActualElapsedms`. Lightweight capture through the `query_thread_profile` event.
- Plans embed active trace flags at compile and run time.

## Audit signals

- No baseline for counters and waits; no Extended Events session for blocking or long queries.
- Findings based on DMVs shortly after a restart (insufficient data).
- `Log Growths` increasing during business hours; `Memory Grants Pending > 0`; high read latency on data files.
