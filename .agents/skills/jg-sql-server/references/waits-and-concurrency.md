# Waits and concurrency

## Waits and queues method

`Total duration = execution time (CPU) + wait time (suspended + runnable)`.

Tuning plans only reduces execution time. When wait time dominates, find and fix the resource behind the wait.

- **Cumulative** (only completed waits): `sys.dm_os_wait_stats` (instance, since restart or clear), `sys.dm_exec_session_wait_stats` (2016+, per session). Use deltas between two snapshots and filter benign waits.
- **Real time** (in-flight): `sys.dm_exec_requests` (parent thread only for parallel queries), `sys.dm_os_waiting_tasks` (all threads, `blocking_session_id`, `resource_description`, `exec_context_id`).
- `sys.dm_exec_input_buffer(session_id, request_id)` (2014 SP2+) returns the last statement of a sleeping head blocker.

## SQLOS scheduling

- One scheduler per logical CPU; cooperative scheduling with a ~4 ms quantum.
- Task states: `RUNNING` → `SUSPENDED` (waiter list, needs a resource) → `RUNNABLE` (FIFO queue, waiting for CPU) → `RUNNING`.
- **Signal wait time** = time in the runnable queue. Signal waits > 15–20 % of total waits indicate CPU pressure. Resource wait = total wait − signal wait.
- A task that exhausts its quantum goes straight to runnable (`SOS_SCHEDULER_YIELD`).
- Wait classes: resource (I/O, locks, latches, memory), queue (idle background workers, benign) and external (linked servers, extended procedures, client).
- Scheduler monitor errors `17883`, `17884`, `17887` indicate non-yielding schedulers.

## Wait types and remediation

| Wait type | Cause | Remediation |
| --- | --- | --- |
| `CXPACKET` / `CXCONSUMER` | Parallel threads waiting for slower siblings. | Do not set `MAXDOP 1` blindly. Inspect the slowest `exec_context_id` in `sys.dm_os_waiting_tasks` (often `LCK_M_*` or `PAGEIOLATCH_*`); fix stale statistics or skew; tune `MAXDOP` and cost threshold. |
| `PAGEIOLATCH_*` | Reading data pages from disk into the buffer pool. | Reduce physical reads (indexes, sargable queries), check storage latency and memory pressure (PLE trend). |
| `PAGELATCH_*` | Contention on pages already in memory. | tempdb allocation pages (`2:x:1/2/3`): more equal tempdb files. Hot last page of increasing key: `OPTIMIZE_FOR_SEQUENTIAL_KEY`, partitioning or In-Memory OLTP. |
| `ASYNC_NETWORK_IO` | Client not consuming results. | Usually the application: row-by-row processing, huge unfiltered result sets, slow UI rendering. |
| `SOS_SCHEDULER_YIELD` | Quantum exhausted. | Normal if signal waits are low; otherwise tune high-CPU queries (high logical reads) or add CPU. |
| `THREADPOOL` | No free worker threads. | Usually massive blocking or runaway parallelism; fix the cause, rarely raise `max worker threads`. |
| `WRITELOG` | Log flush on commit. | Faster log storage, batch tiny autocommit transactions, remove unneeded indexes; delayed durability only if data loss is acceptable. |
| `IO_COMPLETION` | Non-data I/O (spills, spools, log reads). | Fix spills (statistics, grants), tempdb I/O. |
| `RESOURCE_SEMAPHORE` | Waiting for a memory grant. | Fix overestimates, wide columns, concurrency of large sorts/hashes; check memory configuration. |
| `OLEDB` | Linked servers, some DMVs, `DBCC CHECKDB`. | Reduce remote calls and data pulled across linked servers. |
| `PREEMPTIVE_*` | External OS calls. | Check the suffix, e.g. `PREEMPTIVE_OS_WRITEFILEGATHER`: file growth zeroing → enable IFI, pre-size files. |
| `LCK_M_*` | Blocked on a lock. | Find the head blocker; shorten transactions, add indexes so fewer rows are locked, consistent access order, evaluate RCSI. Avoid blanket `NOLOCK`. |

## Locks, latches and spinlocks

| | Latches | Locks |
| --- | --- | --- |
| Protect | Physical in-memory structures (pages, buffers). | Logical transactional consistency (ACID). |
| Duration | The physical operation. | The transaction, depending on isolation level. |
| Control | Internal only. | Queries, hints, isolation levels. |
| Types | `PAGELATCH_*`, `PAGEIOLATCH_*`, `LATCH_*`. | `RID`/`KEY`, `PAGE`, `EXTENT`, `OBJECT`, `DATABASE`; modes `S`, `U`, `X`, `I*`, `Sch-*`. |

- **Spinlocks** (`sys.dm_os_spinlock_stats`): nanosecond-level protection of internal structures; threads spin then back off. Symptom: high CPU under high concurrency without proportional work.
- **Lock escalation:** row/page locks escalate to table locks (~5,000 locks per statement); batch large modifications.

## Isolation and blocking

- Prefer short transactions, no user interaction inside a transaction, and indexes that let updates touch few rows.
- **RCSI / snapshot isolation:** readers do not block writers; costs version store in tempdb and a 14-byte row overhead. Check code that relies on blocking reads (e.g. queue tables) before enabling it.
- `NOLOCK`/`READ UNCOMMITTED` returns dirty, duplicated or missing rows; acceptable only for approximate reporting.
- **Blocked process report:** `sp_configure 'blocked process threshold (s)', 5` + Extended Events session.
- **Deadlocks:** detected every ≤ 5 s by the lock monitor; the victim gets error `1205`. Read the graph from `system_health` (`xml_deadlock_report`). Prevent with consistent object order, short transactions, covering indexes; make the application retry on 1205.
- **In-Memory OLTP** removes lock and latch waits with optimistic MVCC; applications must retry on write conflicts.

## Extended Events

- Wait events: `sqlos.wait_info`, `sqlos.wait_completed`, `sqlos.wait_info_external`.
- `system_health` (always on): latch/I/O/memory/`WRITELOG` waits > 15 s, lock waits > 30 s, preemptive waits > 5 s or 45 s, deadlock graphs; ring buffer and `system_health.xel` files.

## Audit signals

- Top waits dominated by `LCK_M_*`, `PAGELATCH_*` on tempdb, `WRITELOG` or high signal wait percentage.
- `NOLOCK` hints spread across transactional code; long transactions spanning application calls.
- Deadlocks in `system_health` without retry logic in the application.
- `MAXDOP 1` or very high `max worker threads` set to hide `CXPACKET` or `THREADPOOL`.
