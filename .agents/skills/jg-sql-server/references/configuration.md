# Configuration

## Layers

1. **Instance:** `sp_configure` (`sys.configurations`; `is_dynamic` tells if `RECONFIGURE` is enough), startup parameters and trace flags.
2. **Database:** `ALTER DATABASE ... SET` (compatibility level, auto statistics, RCSI, Query Store) and `ALTER DATABASE SCOPED CONFIGURATION` (2016+: MAXDOP, legacy CE, optimizer hotfixes, parameter sniffing).
3. **Session/query:** `SET` options, query hints (`OPTION (MAXDOP 4)`, `USE HINT`, `QUERYTRACEON`).
4. **OS and edition:** Windows policies (IFI, Lock Pages in Memory), power plan (High performance), edition limits (Standard: lesser of 4 sockets / 24 cores and 128 GB buffer pool up to 2022; 32 cores and 256 GB in 2025).

## Instance settings

| Setting | Default | Guidance |
| --- | --- | --- |
| `max degree of parallelism` | `0` | Logical processors per NUMA node, max 8 for OLTP/mixed (lower for high-concurrency OLTP, higher for DW). Never `1` instance-wide unless a vendor requires it. Can be set per database (2016+). |
| `cost threshold for parallelism` | `5` | Usually raised to 25–50 on OLTP after testing, so trivial queries stay serial. |
| `max server memory (MB)` | unlimited | Always set explicitly, leaving memory for the OS and non-buffer-pool allocations. `min server memory` is a floor once reached. |
| Instant File Initialization | Off | Grant *Perform Volume Maintenance Tasks* to the service account. Skips zeroing for data files only (log files always zeroed, except small growths in 2022+). |
| Lock Pages in Memory | Off | Prevents paging of the buffer pool; use with a capped `max server memory`. |
| `optimize for ad hoc workloads` | `0` | Enable for heavy single-use SQL: caches a plan stub first. |
| `backup compression default` | `0` | Enable; less I/O and storage for slight CPU. |
| `blocked process threshold (s)` | `0` | Set to 5–10 with an Extended Events session to capture blocking. |
| `query governor cost limit` | `0` | Aborts queries above an estimated cost; rarely appropriate. |
| `max worker threads` | `0` (auto) | Leave at auto; `THREADPOOL` waits point to blocking or parallelism problems. |

## Database settings

- `COMPATIBILITY_LEVEL`: controls optimizer and CE behavior; raise it after capturing a Query Store baseline, and force baseline plans for regressions.
- `AUTO_CREATE_STATISTICS` and `AUTO_UPDATE_STATISTICS` on; `AUTO_UPDATE_STATISTICS_ASYNC` optional.
- `AUTO_SHRINK` and `AUTO_CLOSE` off; `PAGE_VERIFY CHECKSUM`.
- `READ_COMMITTED_SNAPSHOT` evaluated for read/write contention.
- Recovery model aligned with the backup strategy (`FULL` requires log backups, otherwise the log grows indefinitely).

## Cardinality estimator and optimizer hotfixes

- Legacy CE fallback: database scoped `LEGACY_CARDINALITY_ESTIMATION = ON`, query hint `USE HINT('FORCE_LEGACY_CARDINALITY_ESTIMATION')` or TF 9481.
- Optimizer hotfixes (TF 4199 servicing model):

| Compatibility level | TF 4199 | Fixes before 2016 RTM | Fixes after 2016 RTM |
| --- | --- | --- | --- |
| 120 | Off | Disabled | Disabled |
| 120 | On | Enabled | Disabled |
| 130+ | Off | Enabled | Disabled |
| 130+ | On | Enabled | Enabled |

  Database-scoped equivalent: `QUERY_OPTIMIZER_HOTFIXES = ON`.

## Trace flags

Use only after indexing, query tuning and configuration are exhausted, and validate under load in staging. Document each one.

- Memory: TF 834 (large pages for buffer pool; needs LPIM; incompatible with columnstore in 2016), TF 8020 (disable working set monitoring).
- I/O and scans: TF 652 (disable read-ahead), TF 8744 (disable nested loops prefetch), TF 661 (disable ghost cleanup).
- Optimizer: TF 2301 (decision-support modeling), TF 2371 (dynamic stats threshold; default behavior at compatibility 130+), TF 9481 (legacy CE), TF 4199 (hotfixes).
- tempdb: TF 1117 and TF 1118 are obsolete for tempdb in 2016+ (built-in).
- Diagnostic ring buffers: TF 8011/8012/8018/8019 disable them; avoid, they blind root-cause analysis.

## Audit signals

- `max server memory` at default; `MAXDOP` 0 on many-core servers or 1 instance-wide; cost threshold at 5 on OLTP.
- IFI not granted (check `sys.dm_server_services.instant_file_initialization_enabled`).
- Undocumented trace flags from `DBCC TRACESTATUS(-1)`; obsolete flags (1117/1118 on 2016+).
- `AUTO_SHRINK` or `AUTO_CLOSE` on; auto statistics off; `PAGE_VERIFY` not `CHECKSUM`.
- `FULL` recovery model without log backups; compatibility level far below the engine version without a documented reason.
- `value <> value_in_use` in `sys.configurations` (pending changes).
