# SQL Server Engine Architecture & Internals

> **Context:** Technical knowledge base extracted from *High Performance SQL Server* by Benjamin Nevarez. Structured for programmatic retrieval, diagnostic reasoning, and database performance engineering agents.

# Part 1: How SQL Server Works (Chapter 1)

## 1. Database Performance Lifecycle

For mission-critical production workloads, database management is a continuous four-step cycle:

1. **Design:** Schema, indexing, and architecture planning.
2. **Configuring:** Instance, database, and OS-level tuning.
3. **Monitoring:** Baseline tracking and telemetry collection.
4. **Troubleshooting:** Root-cause analysis and remediation (loops back to Design/Configuration).

## 2. Client-Server Communication Layer (TDS & Protocols)

### Tabular Data Stream (TDS)

* **Definition:** Application-level protocol facilitating client-server interaction (authentication, channel encryption, SQL/bulk requests, RPCs, and data return).
* **Supported Request Types:**
  * `SQL Batch`: Single or multiple SQL statements.
  * `Remote Procedure Call (RPC)`: Stored procedures or UDFs with options and parameters.
  * `Bulk Load`: Bulk insert operations.
* **Client APIs using TDS:** ODBC (de facto standard), OLE DB, JDBC, ADO.NET.

### Network Transport Protocols

| Protocol | Default Port / Pipe | Scope & Notes | 
| ----- | ----- | ----- | 
| **TCP/IP** | `1433` (UDP `1434` for Browser) | Most common. Browser service resolves dynamic ports for named instances. | 
| **Named Pipes** | `\sql\query` | Local or LAN file-system-like pipe communication. | 
| **Shared Memory** | Local memory | **Local machine only**; cannot be used over a network. | 
| **VIA** | N/A | Deprecated; removed in modern SQL Server versions. | 

## 3. SQLOS & Execution Hierarchy

SQLOS is the application layer managing OS resources specifically optimized for database workloads (nonpreemptive scheduling, memory/buffer pool, I/O, resource governance, exception handling).

### Execution Object Mapping

* **User Layer (Execution Engine):** `Connection` (1:1) $\rightarrow$ `Session` $\rightarrow$ `Request` (1:N via MARS or parallelism).
* **OS Layer (SQLOS):** `Scheduler` (1 per logical CPU) $\rightarrow$ `Worker` (OS thread or Windows fiber) $\rightarrow$ `Task` (unit of work).

### Scheduling Mechanics

* **Cooperative (Nonpreemptive) Scheduling:** Tasks voluntarily yield control at specific code points or when their quantum ($\approx 4\text{ms}$) expires, avoiding expensive Windows kernel context switches.
* **Preemptive Mode:** Used when executing external code outside SQL Server control (e.g., extended stored procedures, distributed queries). Tracked via `sys.dm_os_workers.is_preemptive`.
* **Scheduler IDs:** `< 1048576` = User schedulers; `>= 1048576` = Hidden/Internal schedulers (DAC is always `1048576`).
* **Worker Pool:** Created on-demand up to `max worker threads` (Default `0` = auto-configured by CPU count and architecture). Idle workers are trimmed after 15 minutes or under memory pressure.
* **Scheduler Monitor:** Background task checking health (yield intervals, I/O completion, worker balance). Failures trigger errors `17883`, `17884`, `17887`. Logs to `RING_BUFFER_SCHEDULER_MONITOR`.

### Task & Session States

* **Task States (`sys.dm_os_tasks.task_state`):** `PENDING` (waiting for worker), `RUNNABLE` (in queue for CPU), `RUNNING` (on CPU), `SUSPENDED` (waiting on event/resource), `DONE`, `SPINLOOP`.
* **Session States (`sys.dm_exec_sessions.status`):** `Running`, `Sleeping` (idle), `Dormant` (reset via connection pooling), `Preconnect` (Resource Governor classifier).

## 4. Relational Engine (Query Processor)

Consists of the **Query Optimizer** and the **Execution Engine**.

### Compilation & Optimization Pipeline

1. **Parsing (Algebrizer):** Checks syntax and translates query into a logical relational algebra tree.
2. **Binding (Algebrizer):** Name resolution against system catalog; validates permissions and object existence.
3. **Plan Cache Lookup:** Checks memory for an existing plan to skip expensive optimization.
   * *Validation 1 (Correctness):* Schema/index changes invalidate cached plans (triggers recompilation).
   * *Validation 2 (Optimality):* Outdated statistics trigger auto-stats update and recompilation.
   * *Parameter Sniffing:* Plans are tailored to initial parameter values; skewed data distributions can cause suboptimal reuse.
4. **Query Optimization:** Cost-based optimizer exploring candidate plans in the **Memo** structure using transformation rules and heuristics across up to 3 exploration phases. Join ordering is NP-hard: $\frac{(2n - 2)!}{(n - 1)!}$ possible join shapes.
5. **Cardinality & Cost Estimation:** Uses statistics (histograms, density, string tries) and mathematical assumptions (uniformity, independence, containment, inclusion) to estimate row counts and CPU/I/O operator costs.

### Query Execution Mechanics (Iterators)

* **Row-Mode Execution:** Operators implement `Open()`, `GetRow()`, and `Close()`. Control flows left-to-right (root to leaf); data flows right-to-left (leaf to root). *(Note: Columnstore indexes use batch-mode execution).*
* **Blocking (Stop-and-Go) Operators:** `Sort`, `Hash Join`, and `Hash Aggregate` must consume all input (or build input) before producing rows.

### Core Physical Operators

* **Data Access:**
  * *Heaps:* `Table Scan` only (unless accessed via nonclustered index + `RID Lookup`).
  * *Clustered Index:* `Clustered Index Scan`, `Clustered Index Seek`.
  * *Nonclustered Index:* `Index Scan`, `Index Seek` (uses `Key Lookup` on clustered index if non-covering).
* **Aggregations:**
  * `Stream Aggregate`: Fast, requires pre-sorted input (via index or explicit `Sort`).
  * `Hash Aggregate`: Unsorted large inputs; builds hash table in memory.
* **Joins:**
  * `Nested Loops`: Best for small outer input + indexed inner input. Cost $\propto \text{Outer} \times \text{Inner}$.
  * `Merge Join`: Requires equality predicate and **both inputs sorted**. Cost $\propto \text{Outer} + \text{Inner}$.
  * `Hash Join`: Requires equality predicate; unsorted large inputs. Builds hash table on smaller input (*build*), probes with larger (*probe*). Spills to `tempdb` if memory grant is underestimated.
* **Parallelism (Exchange Operators):** Uses `Distribute Streams`, `Gather Streams`, and `Repartition Streams` when estimated serial cost exceeds `cost threshold for parallelism` (default `5`) and `MAXDOP` / `affinity mask` allow $>1$ CPU.
* **Updates (DML):** Executed in two phases: (1) Read phase (identifies keys/RIDs and values), (2) Write phase (modifies data, updates indexes, checks constraints, fires triggers).

## 5. Memory Grants & Concurrency Primitives

### Memory Grants

* **Purpose:** Temporary workspace memory allocated to queries for `Sort`, `Hash Join`, and `Hash Aggregate` operations (distinct from the Buffer Pool).
* **Resource Semaphore:** Manages memory grant queues (FIFO). Includes a dedicated **Small-Query Resource Semaphore** for queries requiring $<5\text{MB}$ with cost $<3$.
* **Failure Modes:**
  * *Insufficient Memory:* Queries wait on `RESOURCE_SEMAPHORE`.
  * *Underestimation (Bad Cardinality):* Operators spill to `tempdb` (tracked via `sort_warning`, `hash_warning`, `exchange_spill`).

### Latches vs. Locks

| Feature | Latches | Locks | 
| ----- | ----- | ----- | 
| **Purpose** | Protect physical memory structures (pages/buffers) for thread safety. | Protect logical transactional consistency (ACID). | 
| **Duration** | Held only for the physical operation in memory. | Held for the duration of the transaction (based on isolation level). | 
| **Control** | Internal to SQL Server engine (cannot be manually controlled). | Influenced by developer queries, hints, and isolation levels. | 
| **Categories** | `PAGELATCH_*` (in-memory 8KB pages), `PAGEIOLATCH_*` (disk-to-memory I/O), `LATCH_*` (non-buffer structures). | Row (`RID`/`KEY`), `PAGE`, `EXTENT`, `OBJECT`/`TABLE`, `DATABASE` in modes `S`, `U`, `X`, `I*`, `Sch-*`. | 

# Part 2: Analyzing Wait Statistics (Chapter 2)

## 1. The Waits & Queues Methodology

Total query duration is split into two distinct phases:

$$
\text{Total Duration} = \text{Execution Time (CPU Work)} + \text{Wait Time (Suspended + Runnable)}
$$

* **Diagnostic Principle:** Tuning execution plans (e.g., converting scans to seeks) only reduces *Execution Time*. If *Wait Time* dominates duration, query tuning alone yields minimal improvement; root-cause analysis must target the specific bottleneck causing the wait.
* **Cumulative vs. Real-Time:**
  * `sys.dm_os_wait_stats` and `sys.dm_exec_session_wait_stats` accumulate metrics **only after a wait completes**.
  * `sys.dm_exec_requests` and `sys.dm_os_waiting_tasks` expose **in-flight (real-time)** waits.

## 2. Task Lifecycle & Wait Categories

### Task State Transitions (SQLOS Scheduler)

1. **RUNNING:** Task holds the logical processor (quantum $\approx 4\text{ms}$).
2. **SUSPENDED (Waiter List):** Task needs a resource (I/O, lock, latch) and voluntarily yields CPU. Placed in an unordered **Waiter List** (`sys.dm_os_waiting_tasks`).
3. **RUNNABLE (Runnable Queue):** Resource becomes available; task is signaled and placed at the end of the FIFO **Runnable Queue** waiting for CPU time.
   * **Signal Wait Time:** Time spent in the `RUNNABLE` queue waiting for a processor slice. High signal wait time ($>15\text{--}20\%$ of total wait time) indicates CPU pressure.
   * **Resource Wait Time:** $\text{Total Wait Time} - \text{Signal Wait Time}$.
   * *Note:* If a task exhausts its $4\text{ms}$ quantum without needing a resource, it transitions directly from `RUNNING` $\rightarrow$ `RUNNABLE` (`SOS_SCHEDULER_YIELD`).

### Wait Classifications

* **Resource Waits:** Waiting on unavailable hardware/engine resources (I/O, locks, latches, memory).
* **Queue Waits:** Idle background/system workers waiting for work assignments (typically benign).
* **External Waits:** Waiting on external components outside SQLOS control (linked servers, extended stored procedures, client network reads).

## 3. Diagnostic Tools & Telemetry

### Primary DMVs & DMFs

* `sys.dm_os_wait_stats`: Instance-wide cumulative waits since startup or last `DBCC SQLPERF('sys.dm_os_wait_stats', CLEAR)`. Requires filtering out benign background waits and baseline/delta comparisons.
* `sys.dm_exec_session_wait_stats` *(SQL Server 2016+)*: Session-level cumulative completed waits (same schema as `sys.dm_os_wait_stats`).
* `sys.dm_os_waiting_tasks`: Real-time snapshot of all currently suspended tasks, showing `wait_type`, `resource_description`, `blocking_session_id`, and `exec_context_id` (crucial for parallel queries).
* `sys.dm_exec_requests`: Real-time active requests (only displays parent thread `exec_context_id = 0` for parallel queries). Join with `sys.dm_exec_sessions` filtering `is_user_process = 1`.
* `sys.dm_exec_input_buffer(session_id, request_id)` *(SQL Server 2014 SP2+)*: Modern DMF replacement for `DBCC INPUTBUFFER` to retrieve the last executed SQL statement of a sleeping/blocking session.

### Extended Events & `system_health`

* **Wait Events:** `sqlos.wait_info` (captures `Begin` and `End` opcodes + scheduler yields), `sqlos.wait_completed` (captures `End` only), `sqlos.wait_info_external` (preemptive external waits).
* **`system_health` Session:** Enabled by default with negligible overhead. Automatically captures:
  * Non-page/page latches, I/O, memory, and `WRITELOG` waits $> 15\text{s}$.
  * Lock waits (`LCK_M_*`) $> 30\text{s}$.
  * Preemptive OS waits $> 5\text{s}$ or $> 45\text{s}$.
  * Outputs to a rolling `event_file` (`system_health.xel`, max $4 \times 5\text{MB}$) and `ring_buffer` (max 5,000 events / $4\text{MB}$).

## 4. Common Wait Types & Remediation Matrix

| Wait Type | Cause / Mechanism | Diagnostic & Remediation Strategy | 
| ----- | ----- | ----- | 
| **`CXPACKET`** | Parallel query synchronization; parent/fast threads waiting for slower sibling threads to finish. | **Do not blindly disable parallelism (`MAXDOP 1`).** Query `sys.dm_os_waiting_tasks` for the `session_id` to find the underlying wait on the slowest `exec_context_id` (often `LCK_M_*` or `PAGEIOLATCH_*`). Update stale stats or tune indexes to fix data skew. | 
| **`PAGEIOLATCH_*`** | Task waiting for an 8KB data/index page to be read from disk into the Buffer Pool. | Indicates I/O subsystem latency or memory pressure (low Page Life Expectancy). Tune missing indexes to reduce physical reads, check storage latency, or add RAM. | 
| **`PAGELATCH_*`** | Contention on 8KB pages **already in memory** (e.g., `PFS`, `GAM`, `SGAM` allocation pages or hot index pages). | Commonly `tempdb` allocation contention (add multiple equally sized `tempdb` data files) or monotonically increasing clustered index insert hotspots. | 
| **`ASYNC_NETWORK_IO`** | SQL Server waiting for the client application to acknowledge/consume fetched result sets. | **Usually an application bottleneck**, not network latency. Check for row-by-row client processing (RBAR), unbuffered UI rendering, or large unconstrained `SELECT` queries. | 
| **`SOS_SCHEDULER_YIELD`** | Task voluntarily yielded CPU after exhausting its $4\text{ms}$ quantum; waiting in `RUNNABLE` queue. | Normal if `signal_wait_time_ms` is low. If signal waits are high ($>20\%$), indicates CPU saturation; tune high-CPU queries (excessive logical reads) or add CPU cores. | 
| **`THREADPOOL`** | No free worker threads available in SQLOS pool to service incoming tasks (`max worker threads` exhausted). | Often caused by massive blocking chains or runaway parallel queries consuming all threads. Resolve blocking/tune queries; **rarely** solved by increasing `max worker threads`. | 
| **`WRITELOG`** | Waiting for log buffer blocks to flush to the physical transaction log file (`.ldf`) on commit/checkpoint. | Move `.ldf` to faster low-latency storage (NVMe/SSD), batch small autocommit transactions into larger explicit transactions, or reduce unnecessary index writes. | 
| **`IO_COMPLETION`** | Non-data-page I/O operations (e.g., `tempdb` sort/hash spill workfiles, eager spools, log reads). | Check for memory grant spills (`sort_warning`/`hash_warning`), update statistics for accurate cardinality, and optimize `tempdb` I/O performance. | 
| **`OLEDB`** | Waiting on an OLE DB provider (linked servers, SSIS, or internal `DBCC CHECKDB` / DMV calls). | Optimize remote linked server queries, network throughput, or SSIS data flow transformations. | 
| **`PREEMPTIVE_*`** | SQLOS switched to preemptive mode for external OS/Windows calls (e.g., file growth, XP, security). | Inspect specific suffix (e.g., `PREEMPTIVE_OS_WRITEFILEGATHER` indicates autogrowth/zero-initialization—enable Instant File Initialization). | 
| **`LCK_M_*`** | Session blocked waiting to acquire a lock (`S`, `U`, `X`, etc.) held by another transaction. | Identify head blocker via `sys.dm_os_waiting_tasks` + `sys.dm_exec_input_buffer`. Keep transactions short, add covering indexes, or evaluate `READ_COMMITTED_SNAPSHOT` (RCSI). **Avoid blanket `NOLOCK` abuse.** | 

## 5. Advanced Synchronization: Spinlocks & Deadlocks

### Spinlocks (`sys.dm_os_spinlock_stats`)

* **Mechanism:** Ultra-lightweight synchronization primitives protecting internal engine structures (e.g., `LOCK_HASH`, `SOS_SCHEDULER`) held for nanoseconds.
* **Behavior:** Instead of yielding CPU (expensive context switch), a thread loops (*spins*) burning CPU cycles while polling the resource. After repeated failed attempts (*collisions*), it performs a *backoff* (sleeps).
* **Symptom:** High CPU utilization coupled with high concurrency on multi-core servers (without proportional query work).

### Blocking & Deadlock Detection

* **Blocked Process Report:** Controlled via `sp_configure 'blocked process threshold', <seconds>` (Default `0` = disabled). Uses the background **Lock Monitor** thread to emit Extended Events/Trace reports when a session is blocked longer than the threshold.
* **Deadlocks:** Cyclic blocking dependencies. Detected automatically by the Lock Monitor (every $\le 5\text{s}$), which selects and rolls back a deadlock victim (Error `1205`). Prevent by keeping transactions brief and accessing objects in a consistent order.
* **In-Memory OLTP (Hekaton):** Eliminates `LCK_M_*` and `PAGELATCH_*` waits entirely via lock-free, latch-free optimistic multi-version concurrency control (MVCC) in memory.

# Part 3: The Query Store & Live Query Statistics (Chapter 3)

## 1. Purpose & Core Use Cases

The **Query Store** (introduced in SQL Server 2016 across all editions) acts as a database-scoped "flight data recorder," persisting query text, execution plan history, and aggregated runtime metrics directly inside the user database's `PRIMARY` filegroup. Unlike `sys.dm_exec_query_stats` (which only reflects volatile plan cache state), Query Store survives restarts, recompiles, and cache evictions.

### Primary Diagnostic & Operational Workflows

1. **Plan Regression Detection & Remediation:** Identifies queries whose performance degraded after a plan change (e.g., parameter sniffing, data skew, statistics updates) and allows immediate mitigation via **Plan Forcing**.
2. **Low-Risk Upgrades & Patching:** Upgrade SQL Server while keeping `COMPATIBILITY_LEVEL` at the prior version (e.g., `120`) to capture a baseline, then switch to the new level (e.g., `130`) and force baseline plans if optimizer changes cause regressions.
3. **Expensive Query Identification:** Ranks top resource consumers across historical time intervals by Duration, CPU, Logical/Physical Reads, Writes, or Memory.
4. **Ad Hoc Workload Detection:** Identifies single-use query bloat (`count_executions = 1`). Mitigated by enabling `optimize for ad hoc workloads` (stores plan stubs on first compile) or `ALTER DATABASE ... SET PARAMETERIZATION FORCED`.
5. **Incomplete Query Tracking:** Captures execution metrics and termination states (`Aborted` via client timeout/cancel vs. `Exception` via runtime error) for queries that compiled and began executing but never finished. *(Note: Compile failures and maintenance commands like `DBCC CHECKDB` or `BACKUP` are not captured).*

## 2. Internal Architecture & Data Flow

* **Compilation & Execution Hook:** Every compile, recompile, or plan-force event sends query text and plan XML to Query Store. Upon query completion (or abort/exception), runtime stats are recorded.
* **Memory-to-Disk Persistence:** Data is buffered in memory first (immediately queryable via catalog views) and flushed asynchronously to disk based on `DATA_FLUSH_INTERVAL_SECONDS` (or earlier under memory pressure).
* **Query Identity Boundaries:**
  * Text boundaries span from the first character of the first token to the last character of the last token (internal whitespace/comments matter; leading/trailing ones do not).
  * Queries are scoped to their parent `object_id`. Identical SQL inside two different stored procedures or ad hoc batches is tracked as distinct `query_id` entries. Always use `ALTER PROCEDURE` instead of `DROP`/`CREATE` to preserve `object_id` continuity.
  * Distinct plan-affecting `SET` options (e.g., `ARITHABORT`, `ANSI_NULLS`, `QUOTED_IDENTIFIER`) generate separate entries in `sys.query_context_settings`.

## 3. Configuration & Lifecycle Management

### Key Configuration Options (`sys.database_query_store_options`)

| Option | Default | Recommended / Operational Guidance | 
| ----- | ----- | ----- | 
| **`OPERATION_MODE`** | `OFF` | Set to `READ_WRITE` to collect data, `READ_ONLY` to pause collection while retaining data, or `OFF` to disable. | 
| **`MAX_STORAGE_SIZE_MB`** | `100` MB | **Increase to** $\ge 1024$ **MB** for production. If exceeded, Query Store silently switches `actual_state_desc` to `READ_ONLY` (`readonly_reason = 65536`). Increasing the limit automatically restores `READ_WRITE`. | 
| **`INTERVAL_LENGTH_MINUTES`** | `60` min | Time bucket granularity for aggregating runtime stats. Lower values increase resolution but consume more disk space. | 
| **`DATA_FLUSH_INTERVAL_SECONDS`** | `900` sec | Asynchronous disk flush interval (15 min default). Use `sp_query_store_flush_db` to force an immediate flush. | 
| **`STALE_QUERY_THRESHOLD_DAYS`** | `367` days | Retention window (`CLEANUP_POLICY`). Reduce (e.g., `30` days) to control storage growth. | 
| **`MAX_PLANS_PER_QUERY`** | `200` | Maximum distinct execution plans retained per `query_id`. | 
| **`QUERY_CAPTURE_MODE`** | `ALL` | `ALL` captures everything; `AUTO` ignores infrequent/trivial queries (recommended for heavy ad hoc workloads); `NONE` stops capturing new queries. | 
| **`SIZE_BASED_CLEANUP_MODE`** | `OFF` (SQL 2016) | Set to `AUTO` so SQL Server automatically purges oldest/cheapest queries at 90% capacity down to 80%. | 

## 4. Plan Forcing & Failure Diagnostics

* **Mechanism:** `EXEC sys.sp_query_store_force_plan @query_id = <id>, @plan_id = <id>` instructs the optimizer to use the specified historical plan XML (functioning similarly to an implicit `USE PLAN` plan guide).
* **Caveat:** Plan forcing is a **temporary tactical fix**, not a substitute for proper indexing or query refactoring, as data distributions evolve.
* **Persistence Behavior:** Purging Query Store (`CLEAR ALL`) permanently deletes forced plans. Disabling Query Store (`= OFF`) suspends forcing, but re-enabling it resumes forcing retained plans.
* **Plan Force Failure Reasons (`sys.query_store_plan.last_force_failure_reason`):**
  * `8712` (`NO_INDEX`): An index referenced by the forced plan was dropped or disabled. (Rebuilding/re-enabling the index automatically restores forcing).
  * `8637` (`ONLINE_INDEX_BUILD`): Target table is undergoing an online index build during DML.
  * `8684` (`TIME_OUT`): Optimizer timed out trying to match the forced plan shape.
  * `8690` (`HINT_CONFLICT`): Forced plan conflicts with an explicit query hint.
  * `8694` (`DQ_NO_FORCING_SUPPORTED`): Distributed query or full-text operation conflict.
  * `8698` (`NO_PLAN`): Forced plan could not be verified as semantically legal for the query.

## 5. Catalog Views & Management Procedures

### Core Catalog Views

* `sys.query_store_query_text`: Stores SQL statement text (`query_sql_text`).
* `sys.query_store_query`: Stores query metadata, `query_hash`, `object_id`, and `context_settings_id`.
* `sys.query_store_plan`: Stores compiled plan XML, `is_forced_plan`, `force_failure_count`, and `last_force_failure_reason_desc`.
* `sys.query_store_runtime_stats`: Stores interval-aggregated execution metrics (`count_executions`, `avg_duration`, `avg_cpu_time`, `avg_logical_io_reads`, `execution_type_desc`: `Regular`, `Aborted`, `Exception`).
* `sys.query_store_runtime_stats_interval`: Maps `runtime_stats_interval_id` to `start_time` and `end_time`.
* `sys.query_context_settings`: Tracks plan-affecting `SET` options.

### Management Stored Procedures

* `sp_query_store_force_plan` / `sp_query_store_unforce_plan`: Enable or disable plan forcing for a `(query_id, plan_id)` pair.
* `sp_query_store_remove_query` / `sp_query_store_remove_plan`: Purge specific queries or plans from Query Store.
* `sp_query_store_reset_exec_stats`: Clear runtime metrics for a specific `plan_id`.
* `sp_query_store_flush_db`: Force in-memory Query Store buffers to disk.

## 6. Live Query Statistics (`sys.dm_exec_query_profiles`)

* **Purpose:** Real-time visibility into in-flight execution plans (operator progress %, actual rows flowing between iterators, elapsed time) without waiting for query completion. Essential for long-running, hung, or timing-out queries where actual plans cannot be captured.
* **Requirements & Scope:**
  * Backed by `sys.dm_exec_query_profiles` (available in SQL Server 2014+ when `SET STATISTICS PROFILE ON` or `SET STATISTICS XML ON` is active on the target session, or via SSMS "Include Live Query Statistics").
  * Incurs significant CPU/profiling overhead—use strictly for active troubleshooting, not continuous monitoring.
  * Does **not** support In-Memory OLTP (Hekaton) natively compiled stored procedures.

# Part 4: SQL Server Configuration (Chapter 4)

## 1. Configuration Hierarchy & Mechanisms

SQL Server behavior is governed across multiple layers:

1. **Instance Level:** `sp_configure` (`sys.configurations` catalog view; requires `RECONFIGURE` or restart depending on `is_dynamic`) and Startup Parameters / Trace Flags (`DBCC TRACEON`).
2. **Database Level:** `ALTER DATABASE ... SET <option>` (e.g., `COMPATIBILITY_LEVEL`, `AUTO_UPDATE_STATISTICS`) and `ALTER DATABASE SCOPED CONFIGURATION` *(SQL Server 2016+)* for per-database optimizer/execution tuning.
3. **Query / Session Level:** `SET` statements (e.g., `SET QUERY_GOVERNOR_COST_LIMIT`) and Query Hints (e.g., `OPTION (MAXDOP 4)`, `OPTION (QUERYTRACEON 9481)`).
4. **Operating System Level:** Windows Security Policies (e.g., Instant File Initialization, Lock Pages in Memory) and Hardware/Edition boundaries (Enterprise vs. Standard: Standard is capped at the lesser of 4 sockets / 24 cores and 128 GB Buffer Pool).

## 2. Statistics Maintenance & Cardinality Estimation

### Automatic Statistics Update Thresholds

* **Legacy Algorithm (Pre-2016 default without TF 2371):** Triggers auto-update on tables $>500$ rows when leading column modifications (`colmodctr`) reach:

$$
\text{Threshold}_{\text{legacy}} = 500 + (0.20 \times \text{Rows})
$$

* **Dynamic Threshold Algorithm (TF 2371 / Default in Compatibility Level 130+):** Uses the lesser of the legacy formula or:

$$
\text{Threshold}_{\text{dynamic}} = \sqrt{1000 \times \text{Rows}}
$$

* *Crossover Point:* Both formulas yield $5,000$ changes at $25,000$ rows. For a $1\text{B}$-row table, threshold drops from $200\text{M}$ rows to $1\text{M}$ rows.
* **Operational Rule:** Auto-update runs synchronously during query optimization using a **small sample**. Always keep `AUTO_CREATE_STATISTICS` and `AUTO_UPDATE_STATISTICS` enabled, **and** run proactive scheduled maintenance jobs (`UPDATE STATISTICS ... WITH FULLSCAN` or higher sample rates) driven by `sys.dm_db_stats_properties.modification_counter`.
* **Index Maintenance Interaction:** `ALTER INDEX ... REBUILD` automatically updates index statistics with the equivalent of a `FULLSCAN` (do not redundantly update stats immediately after a rebuild). `ALTER INDEX ... REORGANIZE` **does not** update statistics.

### Cardinality Estimator (CE) Versions

* **Legacy CE (CE 70):** Used under `COMPATIBILITY_LEVEL` $\le 110$.
* **New CE (CE 120/130):** Introduced in SQL Server 2014 (`120`) and refined in 2016 (`130`). Fixes multi-predicate correlation and join estimation flaws, though occasional plan regressions occur ("two wrongs made a right" in Legacy CE).
* **Granular Rollback Options (without downgrading database `COMPATIBILITY_LEVEL`):**
  * *Database Scope (SQL 2016+):* `ALTER DATABASE SCOPED CONFIGURATION SET LEGACY_CARDINALITY_ESTIMATION = ON;`
  * *Instance/Session Scope:* `DBCC TRACEON(9481, -1);`
  * *Query Scope:* `OPTION (QUERYTRACEON 9481)`

### Query Optimizer Hotfixes (Trace Flag 4199 Servicing Model)

| Compatibility Level | Trace Flag 4199 | Pre-SQL 2016 RTM Optimizer Fixes | Post-SQL 2016 RTM Optimizer Fixes | 
| ----- | ----- | ----- | ----- | 
| **`120`** | `OFF` | Disabled | Disabled | 
| **`120`** | `ON` | Enabled | Disabled | 
| **`130`** | `OFF` | **Enabled by default** | Disabled | 
| **`130`** | `ON` | **Enabled by default** | Enabled | 

* *Database-Scoped Override (SQL 2016+):* `ALTER DATABASE SCOPED CONFIGURATION SET QUERY_OPTIMIZER_HOTFIXES = ON;`

## 3. Instance & OS Performance Configurations

| Setting / Feature | Default | Scope | Operational Guidance & Caveats | 
| ----- | ----- | ----- | ----- | 
| **`max degree of parallelism` (`MAXDOP`)** | `0` (all CPUs up to 64) | Instance / DB Scoped / Query Hint | **Guideline (KB 2806535):** Set to logical processor count per NUMA node, up to a **maximum of 8** for general OLTP/mixed workloads (adjust down to 4 for high-concurrency OLTP or up to 16 for DW). **Never set to `1`** globally unless required by vendor (e.g., SharePoint). Hard limits require Resource Governor. | 
| **`cost threshold for parallelism`** | `5` | Instance | Minimum estimated serial plan cost required before the optimizer evaluates parallel plans. Often raised (e.g., `25`–`50`) on OLTP systems after testing to prevent trivial queries from incurring parallelism overhead. | 
| **`max server memory (MB)`** | `2147483647` | Instance | **Always configure explicitly** on production servers to reserve RAM for the Windows OS, drivers, and non-Buffer Pool SQL allocations (thread stacks, linked server providers, external DLLs). `min server memory` sets a floor below which SQL Server will not release memory once acquired. | 
| **Instant File Initialization (IFI)** | Disabled | Windows OS Policy (`SE_MANAGE_VOLUME_NAME`) | Grant **Perform Volume Maintenance Tasks** to the SQL Server service account. Skips zero-initialization for **data files** (`.mdf`/`.ndf`) during DB creation, restore, and autogrowth. **Does not apply to transaction log files (`.ldf`)**. Trade-off: minor security risk of exposing unzeroed disk blocks. | 
| **Lock Pages in Memory (LPIM)** | Disabled | Windows OS Policy (`SE_LOCK_MEMORY_NAME`) | Prevents Windows from paging SQL Server's Buffer Pool to disk (`pagefile.sys`). Recommended when `max server memory` is properly capped. (TF 845 is no longer needed in Standard Edition 2012+). | 
| **`optimize for ad hoc workloads`** | `0` (Disabled) | Instance | Recommended for workloads with heavy single-use ad hoc SQL. Stores a tiny **compiled plan stub** on first execution; caches the full execution plan only if executed a second time, preventing plan cache bloat. | 
| **`backup compression default`** | `0` (Disabled) | Instance | Set to `1` on Enterprise/Standard editions. Dramatically reduces backup I/O and storage footprint at the cost of slight CPU overhead. | 
| **`blocked process threshold (s)`** | `0` (Disabled) | Instance | Threshold in seconds before the Lock Monitor emits a `blocked_process_report` event (e.g., set to `5` or `10` alongside an Extended Events session). | 
| **`query governor cost limit`** | `0` (Disabled) | Instance / Session | Aborts queries whose estimated plan cost exceeds the configured threshold before execution begins. | 

## 4. Advanced Workload Trace Flags (KB 920093)

> **Warning:** Use only after exhausting standard indexing, query tuning, and configuration best practices, and validate under load in a staging environment.

* **Memory & Buffer Pool:**
  * `TF 834`: Enables Windows Large-Page allocations for the Buffer Pool (requires Lock Pages in Memory). **Incompatible with Columnstore Indexes** in SQL Server 2016.
  * `TF 8020`: Disables working set monitoring.
* **I/O & Scan Behavior:**
  * `TF 652`: Disables page pre-fetching (read-ahead reads) during scans.
  * `TF 8744`: Disables range pre-fetching for Nested Loops joins.
  * `TF 661`: Disables the background ghost-record cleanup task (improves DML throughput at the cost of increased disk usage and slower scans).
* **Optimizer & Diagnostic Ring Buffers:**
  * `TF 2301`: Enables advanced Decision Support / Data Warehouse query processor modeling extensions.
  * `TF 8011` / `8012` / `8018` / `8019`: Disable internal diagnostic ring buffers (Resource Monitor, Scheduler, Exception, Exception Stack). Generally **not recommended** as they blind root-cause diagnostics.

# Part 5: `tempdb` Troubleshooting & Configuration (Chapter 5)

## 1. `tempdb` Object Categories

`tempdb` (`database_id = 2`) is recreated on every SQL Server startup and shared across the entire instance. Its storage allocations fall into three categories:

1. **User Objects:** Explicitly created temporary structures (`#temp` local tables, `##temp` global tables, `@table` variables, temporary stored procedures).
2. **Internal Objects:** System-generated worktables and workfiles for sorts, hash joins/aggregates, spools, cursors, and Service Broker.
3. **Version Store Objects:** Row versions supporting `SNAPSHOT` isolation, `READ_COMMITTED_SNAPSHOT` (RCSI), online index builds, `AFTER` triggers, and MARS.

## 2. Database Allocation Architecture & Page Map

SQL Server manages space using 8 KB pages and 64 KB extents (8 contiguous pages). Extents are either **Mixed** (shared by up to 8 small objects) or **Uniform/Dedicated** (owned by a single object).

| Page Type (`m_type`) | Location / Interval | Function | 
| ----- | ----- | ----- | 
| **File Header** (`15`) | Page `0` of every data file | Stores file metadata. | 
| **PFS** (`11` - Page Free Space) | Page `1`, then every `8,088` pages ($\approx 64\text{ MB}$) | Tracks individual page allocation status and free space percentage (1 byte per page). | 
| **GAM** (`8` - Global Allocation Map) | Page `2` (or `3`), then every `511,232` pages ($\approx 4\text{ GB}$) | Bitmap tracking allocated extents (`1` = free extent, `0` = allocated). | 
| **SGAM** (`9` - Shared GAM) | Page `3` (or `4`), then every `511,232` pages ($\approx 4\text{ GB}$) | Bitmap tracking mixed extents with at least one free page (`1` = mixed with free space). | 
| **DCM** (`16` - Differential Changed Map) | Page `6`, then every `511,232` pages | Tracks extents modified since last full backup. | 
| **BCM** (`17` - Bulk Changed Map) | Page `7`, then every `511,232` pages | Tracks extents modified by minimally logged operations since last log backup. | 
| **IAM** (`10` - Index Allocation Map) | Dynamically allocated | Tracks extents belonging to a specific table/index allocation unit across a 4 GB interval. | 

* *Inspection Command:* `DBCC TRACEON(3604); DBCC PAGE('tempdb', 1, 1, 0);`

## 3. Allocation Contention (DML vs. DDL Contention)

### Mechanism & Detection

* **DML Contention (Allocation Bitmap Contention):** Occurs under high concurrency when multiple threads rapidly create/drop `#temp` tables and insert rows, competing for exclusive/update latches (`PAGELATCH_UP` or `PAGELATCH_EX`) on in-memory `PFS` (`2:1:1`) and `SGAM` (`2:1:3`) pages. *(Note: Temporary table caching introduced in SQL 2005 caches 1 IAM + 1 data page on drop to mitigate this, but heavy workloads still saturate bitmaps).*
* **DDL Contention:** Less common; contention on `tempdb` system catalog pages (`sysobjvalues`, `syscolpars`) caused by massive concurrent creation/dropping of temporary objects. Fixed only by reducing object creation frequency in application code.
* **Diagnostic Signature:** `PAGELATCH_UP` or `PAGELATCH_EX` waits in `sys.dm_os_waiting_tasks` with `resource_description` matching `2:<file_id>:1` (PFS), `2:<file_id>:2` (GAM), or `2:<file_id>:3` (SGAM).

### Remediation & SQL Server 2016 Defaults

1. **Multiple Equal-Sized Data Files:** Create 1 `tempdb` data file per logical processor up to **8 files** (add in multiples of 4 if contention persists). All files **must have identical initial size and autogrowth increments** so SQL Server's proportional fill algorithm distributes allocations evenly in round-robin fashion rather than favoring the largest file.
2. **Pre-allocate Storage & Enable IFI:** Pre-size `tempdb` files to fill their dedicated disk (leaving autogrowth enabled only as a safety net) and enable Instant File Initialization (IFI) to eliminate zero-initialization stalls during file growth.
3. **Uniform Extent Allocations (TF 1118) & Proportional Autogrowth (TF 1117):**
   * **Pre-SQL 2016:** Required global instance trace flags `TF 1118` (forces uniform 64 KB extent allocations instead of mixed extents, bypassing `SGAM` contention at the cost of minor space overhead for tiny tables) and `TF 1117` (grows all files in a filegroup simultaneously).
   * **SQL Server 2016+ Defaults:** Both behaviors are built-in and locked on for `tempdb` (`AUTOGROW_ALL_FILES` is ON and `MIXED_PAGE_ALLOCATION` is OFF; neither can be altered for `tempdb`). Setup also automatically configures up to 8 `tempdb` files (`/SQLTEMPDBFILECOUNT`). *(Note: Azure VM marketplace images may still default to 1 file and require manual adjustment).*

## 4. `tempdb` Spills (Memory Grant Underestimation)

When the query optimizer underestimates row counts (bad cardinality), memory-consuming operators receive insufficient memory grants and spill intermediate worktables/workfiles to `tempdb` disk, severely degrading latency and consuming disk space.

| Spill Event / Warning | Triggering Operator | Failure Mechanics & Remediation | 
| ----- | ----- | ----- | 
| **`sort_warning`** | `Sort` (`ORDER BY`, `DISTINCT`, `Merge Join` sort) | Single-pass or multi-pass spill to `tempdb` worktable. **Fix:** Update statistics (`FULLSCAN`), or create a covering index providing pre-sorted data. | 
| **`hash_warning`** | `Hash Join` / `Hash Aggregate` | Build input exceeds memory grant, triggering **Hash Recursion** (partitioning into sub-files) and eventually **Hash Bailout** (at max recursion depth). **Fix:** Update statistics, increase server memory, or evaluate alternative join hints (`LOOP`/`MERGE`). | 
| **`exchange_spill`** | Parallel `Exchange` (`Distribute`/`Repartition Streams`) | Parallel communication buffers spill to `tempdb` during plans with multiple ordered range scans. **Fix:** Avoid unnecessary `ORDER BY` or multiple range scans, use index hints, or lower `MAXDOP`. | 

# Part 6: SQL Server In-Memory Technologies (Chapter 6)

## 1. Paradigm Comparison: In-Memory OLTP vs. Columnstore

SQL Server provides two distinct in-memory engines targeting opposite ends of the workload spectrum (which can be combined for real-time Operational Analytics):

| Dimension | In-Memory OLTP (Hekaton) | Columnstore Indexes | 
| ----- | ----- | ----- | 
| **Target Workload** | High-throughput transactional OLTP. | Data Warehousing, Analytics, & Hybrid HTAP. | 
| **Storage Structure** | Memory-resident row structures (not 8KB data pages); must fit entirely in RAM. | Column-segmented compressed storage; resides on disk and caches hot segments in memory (does **not** need to fit entirely in RAM). | 
| **Concurrency Control** | **Lock-free & latch-free** optimistic Multi-Version Concurrency Control (MVCC) in memory. | Traditional locks and latches still apply. | 
| **Execution Model** | **Natively compiled machine code (C** $\rightarrow$ **DLL)** for modules; row-based memory access. | **Batch Mode Processing** (vectorized execution processing up to $\approx 900$ rows per batch). | 

## 2. In-Memory OLTP (Hekaton) Architecture

### Core Storage & Schema Rules

* **Filegroup Requirement:** Database requires a dedicated `MEMORY_OPTIMIZED_DATA` filegroup (`CONTAINS MEMORY_OPTIMIZED_DATA`) storing checkpoint data/delta files for durability (unless `DURABILITY = SCHEMA_ONLY` is used for non-durable staging/session state).
* **Table Constraints & Migration:** Created with `WITH (MEMORY_OPTIMIZED = ON)`. Does not support clustered indexes, computed columns, or `ROWGUIDCOL`. Every memory-optimized table **must have at least 1 index** and supports a **maximum of 8 indexes** (Error `1910` if exceeded). Indexes are never persisted to disk; they are rebuilt in memory on startup.
* **Migration Advisors:** Use SSMS **Table Memory Optimization Advisor**, **Stored Procedure Native Compilation Advisor**, and the **Transaction Performance Analysis Overview** report.

### Memory-Optimized Index Types

1. **Hash Indexes (`NONCLUSTERED HASH WITH (BUCKET_COUNT = N)`):**
   * Maps index keys via a deterministic hash function to an array of buckets (rounded up to the next power of 2).
   * **Optimal Use:** $O(1)$ point lookups using **equality predicates (`=`)**. Cannot be used for range scans (`>`, `<`, `BETWEEN`) or ordered sorting.
   * **Sizing & Collisions:** Configure `BUCKET_COUNT` to $1\times\text{--}2\times$ the expected unique key cardinality. Too few buckets cause hash collisions (long linked-list chains per bucket, monitored via `sys.dm_db_xtp_hash_index_stats.avg_chain_length`). Can be resized via `ALTER TABLE ... ALTER INDEX ... REBUILD WITH (BUCKET_COUNT = ...)`.
2. **Memory-Optimized Nonclustered Indexes (`NONCLUSTERED`):**
   * Implemented as lock-free **Bw-Trees** in memory.
   * **Optimal Use:** Range predicates, inequality searches, and ordered scans (behaves like a disk B-tree without page latches).

### Natively Compiled Modules & Compilation

* **Supported Modules (SQL 2016+):** Stored procedures, scalar UDFs, inline/multi-statement TVFs, and triggers (only natively compiled triggers are permitted on memory-optimized tables).
* **Mandatory Clauses:** Must specify `WITH NATIVE_COMPILATION, SCHEMABINDING, EXECUTE AS <context>` and an `BEGIN ATOMIC WITH (TRANSACTION ISOLATION LEVEL = <SNAPSHOT|REPEATABLE READ|SERIALIZABLE>, LANGUAGE = '<lang>')` block.
* **Compilation Pipeline:** Translated into C source code (`.c`), compiled via `cl.exe` / `link.exe` into a native `.dll`, and loaded into SQL Server memory (`sys.dm_os_loaded_modules WHERE description = 'XTP Native DLL'`).
* **Statistics Caveat:** Auto-stats updates do **not** automatically trigger recompilation of natively compiled modules; run `EXEC sp_recompile '<module_name>'` manually after major data changes.
* **Memory-Optimized Table Variables:** Defined via `CREATE TYPE ... AS TABLE (...) WITH (MEMORY_OPTIMIZED = ON)`. Eliminates `tempdb` I/O and allocation latch contention completely.

## 3. Columnstore Indexes

### Evolution & Capabilities (SQL Server 2012 $\rightarrow$ 2016)

* **SQL Server 2012:** Read-only Nonclustered Columnstore Index (NCCI) + Batch Mode execution.
* **SQL Server 2014:** Updatable Clustered Columnstore Index (CCI) as primary table storage (no secondary indexes allowed).
* **SQL Server 2016:** Updatable NCCI on disk-based tables (supports filtered predicates), CCI on memory-optimized tables, secondary rowstore nonclustered indexes on CCI tables, and **Aggregate Pushdown** (pre-calculates aggregates inside the storage engine scan). *Note: Only **one** columnstore index (either CCI or NCCI) is permitted per table (Error `35339`).*

### Performance Accelerators

* **Columnar I/O & High Compression:** Reads only columns referenced by the query; homogeneous data per column achieves $\approx 10\times$ compression.
* **Batch Mode Execution:** Processes vectors of $\approx 900$ rows per CPU cycle instead of single-row `GetRow()` iterator calls.
* **Segment Elimination:** Rowgroups ($\approx 1\text{M}$ rows) are divided into column segments with min/max metadata headers; storage engine skips segments outside query filter predicates.
* **Fragmentation Maintenance:** Soft-deleted rows accumulate in delta stores/deleted bitmaps. Monitor `sys.dm_db_column_store_row_group_physical_stats`; run `ALTER INDEX ... REORGANIZE` (or `REBUILD`) when deleted row fragmentation reaches $\ge 20\%$.

## 4. Operational Analytics (Hybrid HTAP Architecture)

Enables real-time analytical queries directly against live OLTP tables without ETL latency or separate data warehouse infrastructure.

* **On Disk-Based OLTP Tables:** Create an updatable **Nonclustered Columnstore Index (NCCI)**.
  * *Hot-Data Optimization 1 (Filtered NCCI):* Exclude frequently modified rows (e.g., `WHERE Status = 5`) from the NCCI and pair with a small rowstore index on the filter column (`Status`). The optimizer transparently combines both indexes.
  * *Hot-Data Optimization 2 (`COMPRESSION_DELAY`):* Delays compressing newly inserted/updated rows in the delta store for $N$ minutes so volatile rows stabilize before compression.
  * *Offloading:* Run analytical queries against an **Always On Availability Group secondary replica** to isolate primary OLTP CPU/I/O.
  * *Query Hint Override:* Use `OPTION (IGNORE_NONCLUSTERED_COLUMNSTORE_INDEX)` if the optimizer suboptimally selects the NCCI for an OLTP point query.
* **On Memory-Optimized OLTP Tables:** Create a **Clustered Columnstore Index (CCI)** via `CREATE TABLE ... INDEX <name> CLUSTERED COLUMNSTORE` or `ALTER TABLE ... ADD INDEX <name> CLUSTERED COLUMNSTORE`.
  * *Constraints:* Must include **all columns** of the memory-optimized table (filtered NCCIs are not supported on Hekaton tables), and the entire CCI must fit in memory (typically adds only $\approx 10\%$ memory footprint due to compression).

# Part 7: Performance Troubleshooting & Telemetry (Chapter 7)

## 1. Core Troubleshooting Principles

* **Proactive Baselines over "Magic Numbers":** Real-time troubleshooting often fails because transient spikes disappear before inspection. Establish historical baselines rather than chasing outdated static thresholds (e.g., the legacy `300`-second rule for Page Life Expectancy is obsolete on modern large-RAM systems).
* **Telemetry Pillars:**
  1. **Performance Counters:** Low-overhead OS (`Processor`, `System`, `PhysicalDisk`, `Memory`) and SQL Server (`SQLServer:*` or `MSSQL$<instance>:*`) metrics via PerfMon, PAL (Performance Analysis of Logs), or `sys.dm_os_performance_counters`.
  2. **Dynamic Management Objects (DMVs/DMFs):** Low-overhead real-time and cumulative engine state queries.
  3. **Event Tracing:** **Extended Events** (`sys.dm_xe_objects`, 1,303 events in SQL 2016) for targeted, filtered diagnostic capture. *(Note: SQL Trace / SQL Profiler and the default trace are deprecated).*
  4. **SQL Server Data Collector (MDW):** Built-in automated framework persisting **Disk Usage**, **Query Statistics**, and **Server Activity** (DMV snapshots + PerfMon counters) into a Management Data Warehouse database.

## 2. Key Performance Counters Matrix

| Object | Counter | Diagnostic Meaning & Remediation Guidance | 
| ----- | ----- | ----- | 
| **`SQLServer:SQL Statistics`** | `Batch Requests/sec` & `SQL Compilations/sec` / `Re-Compilations/sec` | Primary throughput indicator. High compilations relative to batch requests indicate ad hoc workload bloat (`optimize for ad hoc workloads`) or frequent plan invalidations (stats updates, `RECOMPILE` hints, `SET` option mismatches). | 
| **`SQLServer:Databases`** | `Transactions/sec`, `Log Growths`, `Log File(s) Size (KB)`, `Data File(s) Size (KB)` | `Log Growths > 0` signals improperly sized `.ldf` files causing synchronous zero-initialization stalls (`PREEMPTIVE_OS_WRITEFILEGATHER`). Pre-size data and log files appropriately. | 
| **`SQLServer:Databases`** | `Log Flushes/sec`, `Log Flush Waits/sec`, `Log Flush Wait Time`, `Log Flush Write Time (ms)` | Measures transaction log write latency. High wait times indicate log I/O bottlenecks or excessive small autocommit transactions. | 
| **`SQLServer:Buffer Manager`** | `Page Life Expectancy (PLE)` & `Buffer Cache Hit Ratio` | Average seconds a page stays in the Buffer Pool. **On NUMA servers, monitor `SQLServer:Buffer Node:Page life expectancy` per node** rather than the instance average. Sustained drops (not brief maintenance dips) indicate memory pressure or missing indexes causing large table scans. | 
| **`SQLServer:Buffer Manager`** | `Page reads/sec`, `Page writes/sec`, `Checkpoint pages/sec` | Physical disk page I/O and background dirty-page flushing activity. Correlate high physical reads with `sys.dm_io_virtual_file_stats` and `sys.dm_db_index_usage_stats`. | 
| **`SQLServer:Memory Manager`** | `Total Server Memory (KB)`, `Target Server Memory (KB)`, `Free Memory (KB)`, `Memory Grants Pending` | `Total < Target` means SQL Server is still ramping up cache; `Total == Target` with low `Free Memory` and `Memory Grants Pending > 0` indicates internal memory pressure. | 
| **`SQLServer:Access Methods`** | `Page Splits/sec` | High rates indicate random inserts/updates into full 8KB index pages (causing 50/50 page splits, I/O overhead, and fragmentation). Mitigate with sequential keys (`IDENTITY`) or tuned `FILLFACTOR`. | 
| **`SQLServer:General Statistics` / `Locks` / `Latches`** | `Processes Blocked`, `Lock Waits/sec`, `Average Latch Wait Time (ms)` | Tracks concurrency contention and SuperLatch promotions/demotions. | 
| **`Processor` / `Process` / `System`** | `% Processor Time` (`sqlservr`), `Processor Queue Length` | Verify `sqlservr.exe` is the primary CPU consumer before tuning SQL queries. Elevated `Processor Queue Length` indicates CPU thread saturation. | 
| **`PhysicalDisk` / `LogicalDisk`** | `Avg. Disk Queue Length`, `Avg. Disk sec/Read`, `Avg. Disk sec/Write` | Storage subsystem queuing and latency metrics. | 

### Interpreting `sys.dm_os_performance_counters` (`cntr_type`)

Raw values in `sys.dm_os_performance_counters` require calculation based on `cntr_type`:

* `65792` (`PERF_COUNTER_LARGE_RAWCOUNT`): Point-in-time raw value (use directly).
* `272696576` (`PERF_COUNTER_BULK_COUNT`): Cumulative counter since startup; calculate rate per second by taking two snapshots divided by elapsed seconds.
* `537003264` (`PERF_LARGE_RAW_FRACTION`): Ratio counter; must be divided by its matching `1073939712` (`PERF_LARGE_RAW_BASE`) row (e.g., $100 \times \frac{\text{Buffer cache hit ratio}}{\text{Buffer cache hit ratio base}}$).

## 3. Essential Diagnostic DMVs & DMFs

* **`sys.dm_io_virtual_file_stats(db_id, file_id)`:** Cumulative physical I/O counts, bytes, and wait stalls (`io_stall_read_ms`, `io_stall_write_ms`) per data/log file. Use to calculate average read/write latency ($\frac{\text{io\_stall\_ms}}{\text{num\_of\_reads/writes}}$) and identify I/O hotspots.
* **`sys.dm_os_volume_stats(db_id, file_id)`:** Returns OS disk volume mount points, file system types, total capacity, and available free space for database files.
* **`sys.dm_db_index_usage_stats`:** Tracks query processor access patterns (`user_seeks`, `user_scans`, `user_lookups`, `user_updates`) per table/index since startup. Identifies unused indexes (high updates, zero reads) and scan-heavy tables.
* **`sys.dm_db_index_physical_stats(db_id, obj_id, idx_id, part_num, mode)`:** Measures page fullness (`avg_page_space_used_in_percent`) and logical/extent fragmentation (`avg_fragmentation_in_percent`).
  * *Defragmentation Thresholds:* Ignore $<10\%$; `ALTER INDEX ... REORGANIZE` for $10\%\text{--}30\%$ (or $40\%$); `ALTER INDEX ... REBUILD` for $>30\%$ (or $40\%$). *(Note: Heaps can be defragmented by creating and dropping a clustered index).*
* **`sys.dm_exec_query_stats`:** Cached plan execution metrics (CPU, logical/physical reads, elapsed time, memory grants, DOP). In SQL Server 2016+, includes `total_dop`, `total_grant_kb`, `total_used_grant_kb`, and `total_ideal_grant_kb`.
* **`sys.dm_exec_query_optimizer_info`:** Instance-wide cumulative optimizer telemetry (total optimizations, `trivial plan` count, `timeout` count, `memory limit exceeded`, subquery/indexed view optimizations).
* **`sys.dm_os_sys_info` & `sys.dm_os_windows_info`:** Hardware, OS version/SKU, VM hypervisor detection (`virtual_machine_type_desc`), Soft-NUMA configuration, CPU count, physical RAM, and SQL Server startup timestamp.

## 4. SQL Server 2016 Execution Plan Diagnostics

* **Per-Operator Runtime Statistics (`RunTimeCountersPerThread`):** Available in actual XML execution plans (SQL 2014 SP2+ and SQL 2016+) and via the lightweight `query_thread_profile` Extended Event. Exposes exact per-thread metrics: `ActualRows`, `ActualRowsRead` (distinguishes rows scanned vs. rows returned after residual predicates), `ActualLogicalReads`, `ActualPhysicalReads`, `ActualReadAheads`, `ActualCPUms`, and `ActualElapsedms`.
* **Trace Flags on Execution Plans:** Actual and estimated XML plans embed active instance, session, and query-level (`QUERYTRACEON`) trace flags active during compilation and execution, simplifying remote plan troubleshooting.

# Part 8: Indexing & Index Tuning Tools (Chapter 8)

## 1. Core Indexing Mechanics & Access Patterns

* **Primary Role:** Accelerate row navigation via B-tree structures (random disk I/O for selective lookups), eliminate expensive `Sort` operators (delivering pre-ordered data for `ORDER BY`, `GROUP BY`, `Stream Aggregate`, and `Merge Join`), and cover queries to avoid base-table lookups.
* **The Tipping Point (Random vs. Sequential I/O):**
  * **Index Seeks + Key/RID Lookups:** Optimal only for **highly selective** queries returning a small fraction of rows. Because each non-covering lookup requires traversing the base table's B-tree (or heap RID), random I/O cost scales linearly with row count and rapidly becomes more expensive than a full sequential scan.
  * **Covering Indexes:** Eliminate `Key Lookup` / `RID Lookup` operations entirely, making range scans efficient across larger row counts.
* **Predicate Matching & Optimizer Rules:**
  * *Index-Friendly Predicates:* Equality (`=`), inequality (`>`, `<`, `>=`, `<=`), `IN`, and `BETWEEN` on raw columns.
  * *Non-Indexable Expressions:* Wrapping indexed columns in functions or arithmetic expressions (e.g., `ABS(ProductID) = 898`) prevents index seeks and degrades cardinality estimation. Remediate by indexing a **computed column**.
  * *Multi-Column Key Ordering:* Default `ASC` sorting can be navigated forward or backward, but mixed-direction `ORDER BY col1 ASC, col2 DESC` requires matching `ASC`/`DESC` key definitions to avoid a `Sort` operator.
  * *Index Intersection:* The optimizer can combine multiple nonclustered indexes on the same table when cost-effective.
* **Write & Maintenance Overhead:** Every additional index slows DML (`INSERT`, `UPDATE`, `DELETE`, `MERGE`), consumes disk/buffer pool memory, and lengthens index defragmentation and statistics maintenance windows. Avoid `WITH (INDEX(...))` query hints in production as they break declarative optimization and cause query failures if the index is dropped.

## 2. Physical Table & Index Structures

| Structure | Key Characteristics & Best Practices | 
| ----- | ----- | 
| **Heaps** | Unordered data pages; rows located via an 8-byte **RID** (Row Identifier). Useful for small lookup tables or high-speed staging tables without ordering requirements, though prone to extent fragmentation and forwarding pointers on updates. | 
| **Clustered Indexes** | Defines the physical/logical order of the table itself (1 per table; default for `PRIMARY KEY`). **Best Practice Key Properties:** **Unique** (avoids 4-byte hidden *uniqueifier*), **Narrow** (clustering key is duplicated inside every nonclustered index), **Static** (prevents expensive row movement/page splits), and **Ever-Increasing** (e.g., `IDENTITY` to prevent page splits—note that extreme concurrency on ever-increasing keys can cause *last-page insert contention*, solvable via In-Memory OLTP). | 
| **Nonclustered Indexes** | Secondary B-trees containing key columns (up to 16 columns / 900 bytes) + clustering key (or RID). Use the **`INCLUDE`** clause to append non-key columns at the leaf level to cover queries without bloating B-tree navigation levels. *(Do not redundantly list clustering key columns in `INCLUDE`)*. | 
| **Filtered Indexes** | Nonclustered indexes with a `WHERE` predicate. Ideal for **sparse columns**, high `NULL` ratios, or heterogeneous status distributions—reducing index storage size, maintenance overhead, and improving statistics accuracy. | 

## 3. Missing Indexes Feature (DMVs & Limitations)

SQL Server automatically tracks potential nonclustered indexes during full query optimization and surfaces them in execution plans and DMVs with zero performance overhead.

* **Core DMVs:** `sys.dm_db_missing_index_group_stats`, `sys.dm_db_missing_index_groups`, `sys.dm_db_missing_index_details`, and `sys.dm_db_missing_index_columns(index_handle)` (categorizes columns as `EQUALITY`, `INEQUALITY`, or `INCLUDE`).
* **Critical Limitations (Never Apply Blindly):**
  1. **Ignored on Trivial Plans:** Queries qualifying for simple *Trivial Optimization* generate no missing index warnings.
  2. **No Clustered or Filtered Indexes:** Recommends only standard nonclustered indexes.
  3. **Over-Inclusive `INCLUDE` Lists:** Often suggests including every column in `SELECT *`, duplicating the entire table.
  4. **Single-Query Scope & Volatility:** Does not consolidate overlapping recommendations across a workload, is capped at \~500 index groups, and resets on instance restart.

## 4. Database Engine Tuning Advisor (DTA)

Unlike the Missing Indexes feature, **DTA** evaluates holistic multi-query workloads using the Query Optimizer's cost model to recommend **clustered indexes, nonclustered indexes, filtered indexes, indexed views, partitioning, and multi-column statistics**.

* **Hypothetical Indexes:** DTA tests candidate designs without physically building indexes by creating lightweight statistics-only metadata objects (`CREATE INDEX ... WITH STATISTICS_ONLY`, visible via `sys.indexes.is_hypothetical = 1`).
* **Workload Sources:**
  1. `.sql` script files.
  2. SQL Trace files/tables (using the *Tuning* template).
  3. **Plan Cache** *(SQL Server 2012+)*: Automatically extracts top resource-consuming queries (e.g., top 1,000 by `total_elapsed_time`) directly from `sys.dm_exec_query_stats` without manual trace collection.
* **Operational Rule:** Always validate DTA recommendations (`_dta_index_*`, `_dta_stat_*`) in a staging environment before production deployment to eliminate redundant indexes and balance read gains against write overhead.

# Part 9: SQL Server Storage (Chapter 9)

## 1. Storage Architecture & Hardware Trends

* **The I/O Bottleneck:** Disk remains the slowest component in traditional relational database systems. Storage optimization requires a dual approach: (1) tuning physical storage infrastructure and (2) minimizing unnecessary I/O inside SQL Server via proper indexing, `tempdb` configuration, and in-memory technologies.
* **Storage Topologies:**
  * **SAN (Storage Area Network):** Dedicated high-speed storage network (most common for enterprise production and required for shared-storage Windows Failover Clustering). Coordinate closely with storage admins to avoid redundant compression/snapshot overhead.
  * **PCIe SSDs / Flash Storage:** Semiconductor storage attached via PCIe bus or SAN/DAS. Eliminates mechanical seek latency ($\approx 0.1\text{--}1\text{ms}$), dramatically accelerating **random read I/O** (OLTP workloads), though gains are more modest for sequential reads/writes. Enterprise flash (SLC/eMLC) offers higher program-erase endurance than consumer flash (MLC/TLC). *Note: Flash does not eliminate the need for index tuning or defragmentation.*
  * **Internal Storage / DAS (Direct-Attached Storage):** Local server bays or HBA-connected SAS/SATA enclosures.
  * **SMB File Shares:** Network file shares supported for standalone and clustered SQL Server instances.

## 2. Database File Layout, Sizing & VLF Management

* **Physical File Separation:** Isolate **Data files (`.mdf`/`.ndf`)**, **Transaction Log files (`.ldf`)**, and **`tempdb` files** onto separate physical volumes/LUNs.
  * *Data Files:* Use multiple equal-sized data files per filegroup to leverage SQL Server's round-robin proportional fill algorithm.
  * *Transaction Log Files:* Use **one `.ldf` file per database** on dedicated storage to preserve fast **sequential write I/O**. Placing multiple active database logs on the same volume degrades sequential writes into random I/O.
* **Pre-Sizing & Autogrowth Rules:**
  * Pre-allocate data and log files to their anticipated maximum size upfront (leaving autogrowth enabled with fixed MB increments only as a safety net).
  * **Never shrink** active data or transaction log files unless growth was a one-time anomaly.
  * Remember that **Instant File Initialization (IFI)** accelerates data file growth, **not** transaction log growth.
* **Read-Ahead & Fragmentation:** SQL Server's read-ahead mechanism pre-fetches up to **64 contiguous pages ($512\text{ KB}$)** into the Buffer Pool ahead of sequential scans. Logical/extent fragmentation breaks contiguity and degrades sequential read-ahead efficiency even on flash storage.
* **Virtual Log Files (VLFs):** Transaction logs are internally subdivided into VLFs. Frequent small autogrowth events generate hundreds or thousands of tiny VLFs (internal log fragmentation), slowing log backups, replication, and crash recovery. Inspect via `DBCC LOGINFO` (or `sys.dm_db_log_info` in newer versions).

## 3. Storage Optimization Features & RAID Configurations

### SQL Server Storage Features

* **Data & Backup Compression:** **Row** and **Page** compression (Enterprise/Standard 2016 SP1+) reduce physical I/O and storage footprint in exchange for modest CPU overhead. **Backup compression** (`backup compression default = 1`) accelerates backups and reduces I/O.
* **Delayed Durability:** `ALTER DATABASE ... SET DELAYED_DURABILITY = FORCED | ALLOWED` flushes transaction log buffers asynchronously to bypass `WRITELOG` latency, trading strict ACID durability for throughput (risking recent committed data loss on crash).

### RAID Levels Comparison

| RAID Level | Mechanism | Redundancy / Fault Tolerance | Storage Efficiency | SQL Server Workload Suitability | 
| ----- | ----- | ----- | ----- | ----- | 
| **RAID 0** | Striping only | None (1 drive failure = total loss) | $100\%$ ($N$ drives) | **Never use for database/log files.** Suitable only for scratch/temp backup staging. | 
| **RAID 1** | Mirroring | Survives 1 drive failure | $50\%$ ($2$ drives) | OS/SQL binaries volume, or small/medium dedicated transaction log volumes. | 
| **RAID 5** | Striping + single distributed parity | Survives 1 drive failure (min 3 drives) | $\frac{N-1}{N}$ | Budget-friendly read-heavy workloads; suffers write amplification penalty on heavy random OLTP writes. | 
| **RAID 6** | Striping + double distributed parity | Survives 2 simultaneous drive failures (min 4 drives) | $\frac{N-2}{N}$ | High-capacity archive/read-dominant storage requiring extra fault tolerance. | 
| **RAID 10** | Mirroring + Striping (`1+0`) | Survives 1 drive failure per mirrored pair (min 4 drives) | $50\%$ ($2N$ drives) | **Gold standard for mission-critical OLTP data and transaction log files** (high random/sequential write performance without parity penalty). | 

## 4. Storage Benchmarking & Volume Alignment

### Core Storage Metrics & PerfMon Counters (`PhysicalDisk` / `LogicalDisk`)

* **Latency (Response Time):** `Avg. Disk sec/Read`, `Avg. Disk sec/Write`, `Avg. Disk sec/Transfer` (target $<1\text{--}5\text{ms}$ on flash/SAN; $<10\text{--}15\text{ms}$ on spindle).
* **IOPS:** `Disk Reads/sec`, `Disk Writes/sec`, `Disk Transfers/sec` ($\text{Max IOPS} \approx \frac{1000}{\text{Latency in ms}}$ per queue depth).
* **Throughput (Bandwidth):** `Disk Read Bytes/sec`, `Disk Write Bytes/sec`, `Disk Bytes/sec`.
* **Queuing:** `Avg. Disk Queue Length`.

### Volume Formatting & Stress Testing Tools

* **NTFS Allocation Unit Size & Alignment:** Format volumes hosting SQL Server `.mdf`, `.ndf`, and `.ldf` files with a **64 KB NTFS allocation unit size** (matching SQL Server's 64 KB extent size) and verify proper partition offset alignment.
* **`Diskspd` (Replaces `sqlio`):** Command-line I/O benchmarking utility for measuring raw IOPS, throughput, and latency percentiles across configurable block sizes (`-b8K`, `-b64K`, `-b512K`), thread counts (`-t`), queue depths (`-o`), and read/write ratios (`-w`).
* **`SQLIOSim` (Replaces `SQLIOStress`):** Simulates authentic SQL Server I/O patterns (random/sequential reads, checkpoints, lazy writer, sort/backup/read-ahead) to validate storage **reliability, data integrity, and corruption resistance** prior to production deployment. *(Never run in production).*

# Part 10: Agent Diagnostic Queries (Cheat Sheet)

```sql
-- 1. Active User Requests & Real-Time Waits
SELECT r.session_id, r.status, r.command, r.blocking_session_id,
       r.wait_type, r.wait_time, r.wait_resource, r.cpu_time, r.logical_reads
FROM sys.dm_exec_requests r
JOIN sys.dm_exec_sessions s ON r.session_id = s.session_id
WHERE s.is_user_process = 1;

-- 2. Inspect Parallel Thread Waits & Root Blockers
SELECT session_id, exec_context_id, wait_duration_ms, wait_type,
       blocking_session_id, blocking_exec_context_id, resource_description
FROM sys.dm_os_waiting_tasks
WHERE session_id = <target_session_id>;

-- 3. Retrieve SQL Text of a Sleeping Head Blocker (SQL 2014 SP2+)
SELECT * FROM sys.dm_exec_input_buffer(<blocking_session_id>, NULL);

-- 4. Top Cumulative Instance Waits (Filtering Benign Background Waits)
SELECT wait_type, waiting_tasks_count, wait_time_ms,
       CAST(wait_time_ms * 100.0 / SUM(wait_time_ms) OVER() AS DECIMAL(5,2)) AS pct,
       CAST(signal_wait_time_ms * 100.0 / wait_time_ms AS DECIMAL(5,2)) AS signal_pct
FROM sys.dm_os_wait_stats
WHERE wait_time_ms > 0
  AND wait_type NOT IN (
    'BROKER_DISPATCHER','BROKER_EVENTHANDLER','BROKER_RECEIVE_WAITFOR','BROKER_TASK_STOP',
    'BROKER_TO_FLUSH','BROKER_TRANSMITTER','CHECKPOINT_QUEUE','CHKPT','CLR_AUTO_EVENT',
    'CLR_MANUAL_EVENT','CLR_SEMAPHORE','DBMIRROR_DBM_EVENT','DBMIRROR_DBM_MUTEX',
    'DBMIRROR_EVENTS_QUEUE','DBMIRROR_WORKER_QUEUE','DBMIRRORING_CMD','DIRTY_PAGE_POLL',
    'DISPATCHER_QUEUE_SEMAPHORE','EXECSYNC','FSAGENT','FT_IFTS_SCHEDULER_IDLE_WAIT',
    'FT_IFTSHC_MUTEX','HADR_CLUSAPI_CALL','HADR_FILESTREAM_IOMGR_IOCOMPLETION',
    'HADR_LOGCAPTURE_WAIT','HADR_NOTIFICATION_DEQUEUE','HADR_TIMER_TASK','HADR_WORK_QUEUE',
    'KSOURCE_WAKEUP','LAZYWRITER_SLEEP','LOGMGR_QUEUE','ONDEMAND_TASK_QUEUE',
    'PWAIT_ALL_COMPONENTS_INITIALIZED','QDS_ASYNC_QUEUE','QDS_PERSIST_TASK_MAIN_LOOP_SLEEP',
    'QDS_SHUTDOWN_QUEUE','QDS_CLEANUP_STALE_QUERIES_TASK_MAIN_LOOP_SLEEP',
    'REQUEST_FOR_DEADLOCK_SEARCH','RESOURCE_QUEUE','SERVER_IDLE_CHECK','SLEEP_BPOOL_FLUSH',
    'SLEEP_BUFFERPOOL_HELPLW','SLEEP_DBSTARTUP','SLEEP_DCOMSTARTUP','SLEEP_MASTERDBREADY',
    'SLEEP_MASTERMDREADY','SLEEP_MASTERUPGRADED','SLEEP_MSDBSTARTUP','SLEEP_SYSTEMTASK',
    'SLEEP_TASK','SLEEP_TEMPDBSTARTUP','SLEEP_WORKSPACE_ALLOCATEPAGE','SNI_HTTP_ACCEPT',
    'SP_SERVER_DIAGNOSTICS_SLEEP','SQLTRACE_BUFFER_FLUSH','SQLTRACE_INCREMENTAL_FLUSH_SLEEP',
    'SQLTRACE_WAIT_ENTRIES','WAIT_FOR_RESULTS','WAITFOR','WAITFOR_TASKSHUTDOWN',
    'WAIT_XTP_HOST_WAIT','WAIT_XTP_OFFLINE_CKPT_NEW_LOG','WAIT_XTP_CKPT_CLOSE',
    'XE_DISPATCHER_JOIN','XE_DISPATCHER_WAIT','XE_TIMER_EVENT'
  )
ORDER BY wait_time_ms DESC;

-- 5. Queries Waiting on Memory Grants
SELECT * FROM sys.dm_exec_query_memory_grants WHERE grant_time IS NULL;

-- 6. Spinlock Contention Check
SELECT name, collisions, spins, spins_per_collision, sleep_time, backoffs
FROM sys.dm_os_spinlock_stats
ORDER BY spins DESC;

-- 7. Query Store Health & State Verification
SELECT actual_state_desc, desired_state_desc, current_storage_size_mb,
       max_storage_size_mb, readonly_reason
FROM sys.database_query_store_options;

-- 8. Top Resource Consuming Queries & Plan Regression Check (Query Store)
SELECT TOP 25
       q.query_id,
       qt.query_sql_text,
       COUNT(DISTINCT p.plan_id) AS distinct_plans,
       SUM(rs.count_executions) AS total_executions,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / 1000.0 AS DECIMAL(18,2)) AS total_cpu_ms,
       CAST(AVG(rs.avg_logical_io_reads) AS DECIMAL(18,2)) AS avg_logical_reads
FROM sys.query_store_runtime_stats rs
JOIN sys.query_store_plan p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query q ON q.query_id = p.query_id
JOIN sys.query_store_query_text qt ON q.query_text_id = qt.query_text_id
GROUP BY q.query_id, qt.query_sql_text
ORDER BY total_cpu_ms DESC;

-- 9. Check Failed Forced Plans & Aborted/Exception Queries
SELECT p.query_id, p.plan_id, p.is_forced_plan, p.force_failure_count,
       p.last_force_failure_reason, p.last_force_failure_reason_desc,
       rs.execution_type_desc, rs.count_executions, qt.query_sql_text
FROM sys.query_store_plan p
JOIN sys.query_store_query q ON p.query_id = q.query_id
JOIN sys.query_store_query_text qt ON q.query_text_id = qt.query_text_id
JOIN sys.query_store_runtime_stats rs ON p.plan_id = rs.plan_id
WHERE p.force_failure_count > 0 OR rs.execution_type <> 0;

-- 10. Monitor In-Flight Query Operator Progress (Live Query Statistics DMV)
SELECT session_id, node_id, physical_operator_name, row_count,
       estimate_row_count, cpu_time_ms, logical_read_count, elapsed_time_ms
FROM sys.dm_exec_query_profiles
WHERE session_id = <target_session_id>
ORDER BY node_id;

-- 11. Inspect Non-Default Instance Configurations & Active Trace Flags
SELECT name, value, value_in_use, is_dynamic, is_advanced
FROM sys.configurations
WHERE value <> value_in_use OR name IN (
    'max degree of parallelism', 'cost threshold for parallelism',
    'max server memory (MB)', 'min server memory (MB)',
    'optimize for ad hoc workloads', 'backup compression default',
    'blocked process threshold (s)', 'query governor cost limit'
);
DBCC TRACESTATUS(-1);

-- 12. Inspect Database-Scoped Configurations & Compatibility Levels (SQL 2016+)
SELECT name, compatibility_level, is_auto_create_stats_on, is_auto_update_stats_on, is_auto_update_stats_async_on
FROM sys.databases;
SELECT * FROM sys.database_scoped_configurations;

-- 13. Check Statistics Staleness & Modification Counters
SELECT OBJECT_SCHEMA_NAME(s.object_id) AS schema_name,
       OBJECT_NAME(s.object_id) AS table_name,
       s.name AS stats_name,
       sp.last_updated,
       sp.rows,
       sp.rows_sampled,
       sp.modification_counter
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECTPROPERTY(s.object_id, 'IsUserTable') = 1
ORDER BY sp.modification_counter DESC;

-- 14. Detect Real-Time tempdb Allocation Latch Contention (PFS/GAM/SGAM)
SELECT session_id, exec_context_id, wait_type, wait_duration_ms,
       blocking_session_id, resource_description
FROM sys.dm_os_waiting_tasks
WHERE wait_type LIKE 'PAGELATCH%'
  AND resource_description LIKE '2:%';

-- 15. Inspect tempdb Space Usage Breakdown (User, Internal, Version Store)
SELECT SUM(user_object_reserved_page_count) * 1.0 / 128 AS user_objects_mb,
       SUM(internal_object_reserved_page_count) * 1.0 / 128 AS internal_objects_mb,
       SUM(version_store_reserved_page_count) * 1.0 / 128 AS version_store_mb,
       SUM(unallocated_extent_page_count) * 1.0 / 128 AS free_space_mb,
       SUM(mixed_extent_page_count) * 1.0 / 128 AS mixed_extents_mb
FROM tempdb.sys.dm_db_file_space_usage;

-- 16. Identify Top Active Sessions Consuming tempdb Internal Objects (Spills/Worktables)
SELECT t1.session_id, t1.request_id,
       (t1.task_alloc_pages * 8.0 / 1024) AS allocated_mb,
       (t1.task_dealloc_pages * 8.0 / 1024) AS deallocated_mb,
       r.sql_handle, r.statement_start_offset, r.statement_end_offset, r.plan_handle
FROM (
    SELECT session_id, request_id,
           SUM(internal_objects_alloc_page_count) AS task_alloc_pages,
           SUM(internal_objects_dealloc_page_count) AS task_dealloc_pages
    FROM tempdb.sys.dm_db_task_space_usage
    GROUP BY session_id, request_id
) AS t1
JOIN sys.dm_exec_requests AS r
  ON t1.session_id = r.session_id AND t1.request_id = r.request_id
ORDER BY t1.task_alloc_pages DESC;

-- 17. Inspect Hekaton Hash Index Bucket Sizing & Chain Collisions
SELECT OBJECT_NAME(hs.object_id) AS table_name,
       i.name AS index_name,
       hs.total_bucket_count,
       hs.empty_bucket_count,
       CAST(hs.empty_bucket_count * 100.0 / hs.total_bucket_count AS DECIMAL(5,2)) AS empty_pct,
       hs.avg_chain_length,
       hs.max_chain_length
FROM sys.dm_db_xtp_hash_index_stats hs
JOIN sys.indexes i ON hs.object_id = i.object_id AND hs.index_id = i.index_id;

-- 18. List Loaded In-Memory OLTP Native DLLs
SELECT name, file_version, description
FROM sys.dm_os_loaded_modules
WHERE description = 'XTP Native DLL';

-- 19. Check Columnstore Row Group Health & Deleted-Row Fragmentation
SELECT OBJECT_NAME(object_id) AS table_name,
       index_id,
       row_group_id,
       state_desc,
       total_rows,
       deleted_rows,
       CAST(100.0 * ISNULL(deleted_rows, 0) / NULLIF(total_rows, 0) AS DECIMAL(5,2)) AS fragmentation_pct
FROM sys.dm_db_column_store_row_group_physical_stats
ORDER BY fragmentation_pct DESC;

-- 20. File-Level I/O Latency & Stall Analysis
SELECT DB_NAME(mf.database_id) AS database_name,
       mf.type_desc,
       mf.physical_name,
       fs.num_of_reads,
       CAST(fs.io_stall_read_ms * 1.0 / NULLIF(fs.num_of_reads, 0) AS DECIMAL(10,2)) AS avg_read_latency_ms,
       fs.num_of_writes,
       CAST(fs.io_stall_write_ms * 1.0 / NULLIF(fs.num_of_writes, 0) AS DECIMAL(10,2)) AS avg_write_latency_ms,
       CAST(fs.size_on_disk_bytes / 1048576.0 AS DECIMAL(12,2)) AS size_mb
FROM sys.dm_io_virtual_file_stats(NULL, NULL) fs
JOIN sys.master_files mf
  ON mf.database_id = fs.database_id AND mf.file_id = fs.file_id
ORDER BY (fs.io_stall_read_ms + fs.io_stall_write_ms) DESC;

-- 21. Top Cached Queries by Average CPU Time (Plan Cache)
SELECT TOP 20
       qstats.query_hash,
       SUM(qstats.execution_count) AS total_executions,
       SUM(qstats.total_worker_time) / SUM(qstats.execution_count) AS avg_cpu_us,
       SUM(qstats.total_logical_reads) / SUM(qstats.execution_count) AS avg_logical_reads,
       MIN(qstats.statement_text) AS sample_statement_text
FROM (
    SELECT qs.*,
           SUBSTRING(st.text, (qs.statement_start_offset / 2) + 1,
               ((CASE qs.statement_end_offset
                   WHEN -1 THEN DATALENGTH(st.text)
                   ELSE qs.statement_end_offset
                 END - qs.statement_start_offset) / 2) + 1) AS statement_text
    FROM sys.dm_exec_query_stats qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
) AS qstats
GROUP BY qstats.query_hash
ORDER BY avg_cpu_us DESC;

-- 22. Index Fragmentation & Page Fullness Check (Current Database)
SELECT OBJECT_SCHEMA_NAME(ips.object_id) AS schema_name,
       OBJECT_NAME(ips.object_id) AS table_name,
       i.name AS index_name,
       ips.index_type_desc,
       CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS fragmentation_pct,
       CAST(ips.avg_page_space_used_in_percent AS DECIMAL(5,2)) AS page_fullness_pct,
       ips.page_count
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i
  ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.avg_fragmentation_in_percent > 10
  AND ips.page_count > 1000
ORDER BY ips.avg_fragmentation_in_percent DESC;

-- 23. Inspect Query Optimizer Counters & Timeouts
SELECT counter, occurrence, value
FROM sys.dm_exec_query_optimizer_info
WHERE counter IN ('optimizations', 'trivial plan', 'timeout', 'memory limit exceeded', 'contains subquery', 'unnest failed');

-- 24. Ranked Missing Index Recommendations (Current Database)
SELECT d.statement AS table_name,
       d.equality_columns,
       d.inequality_columns,
       d.included_columns,
       s.user_seeks,
       s.user_scans,
       CAST(s.avg_total_user_cost AS DECIMAL(10,2)) AS avg_cost,
       CAST(s.avg_user_impact AS DECIMAL(5,2)) AS avg_impact_pct,
       CAST((s.user_seeks + s.user_scans) * s.avg_total_user_cost * (s.avg_user_impact / 100.0) AS DECIMAL(18,2)) AS improvement_measure
FROM sys.dm_db_missing_index_group_stats s
JOIN sys.dm_db_missing_index_groups g ON s.group_handle = g.index_group_handle
JOIN sys.dm_db_missing_index_details d ON g.index_handle = d.index_handle
WHERE d.database_id = DB_ID()
ORDER BY improvement_measure DESC;

-- 25. Inspect Index Usage (Unused/Write-Heavy Indexes) & Hypothetical DTA Indexes
SELECT OBJECT_SCHEMA_NAME(i.object_id) AS schema_name,
       OBJECT_NAME(i.object_id) AS table_name,
       i.name AS index_name,
       i.type_desc,
       i.is_hypothetical,
       ISNULL(us.user_seeks, 0) AS user_seeks,
       ISNULL(us.user_scans, 0) AS user_scans,
       ISNULL(us.user_lookups, 0) AS user_lookups,
       ISNULL(us.user_updates, 0) AS user_updates
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats us
  ON i.object_id = us.object_id AND i.index_id = us.index_id AND us.database_id = DB_ID()
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
ORDER BY user_updates DESC, (ISNULL(us.user_seeks, 0) + ISNULL(us.user_scans, 0)) ASC;

-- 26. Inspect Transaction Log Virtual Log File (VLF) Count & Volume Space
DBCC LOGINFO;
SELECT vs.volume_mount_point, vs.file_system_type,
       CAST(vs.total_bytes / 1073741824.0 AS DECIMAL(10,2)) AS total_gb,
       CAST(vs.available_bytes / 1073741824.0 AS DECIMAL(10,2)) AS free_gb
FROM sys.master_files mf
CROSS APPLY sys.dm_os_volume_stats(mf.database_id, mf.file_id) vs
GROUP BY vs.volume_mount_point, vs.file_system_type, vs.total_bytes, vs.available_bytes;
```