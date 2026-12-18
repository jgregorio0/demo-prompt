# Query Store and live query statistics

## Purpose

Database-scoped flight recorder (2016+, all editions, on by default for new databases in 2022+). Persists query text, plan history and interval-aggregated runtime metrics in the user database; survives restarts and cache evictions, unlike `sys.dm_exec_query_stats`.

Use it for:

1. **Plan regression detection** and mitigation through plan forcing.
2. **Low-risk upgrades:** keep the old compatibility level, capture a baseline, raise the level and force baseline plans for regressions.
3. **Top consumers** over time by duration, CPU, logical/physical reads, writes or memory.
4. **Ad hoc workload detection** (`count_executions = 1`): mitigate with `optimize for ad hoc workloads` or `PARAMETERIZATION FORCED`.
5. **Aborted and failed queries:** `execution_type_desc` `Aborted` (client timeout/cancel) or `Exception`.

## Query identity

- Text is compared exactly (internal whitespace and comments matter).
- Queries are scoped by `object_id`: the same SQL in two procedures gives two `query_id`s. Use `ALTER PROCEDURE`, not drop/create, to keep history.
- Different plan-affecting `SET` options (`ARITHABORT`, `ANSI_NULLS`, `QUOTED_IDENTIFIER`) create separate contexts (`sys.query_context_settings`); a common cause of "fast in SSMS, slow in the application".

## Configuration (`sys.database_query_store_options`)

| Option | Default | Guidance |
| --- | --- | --- |
| `OPERATION_MODE` | `OFF` (2016–2019) | `READ_WRITE` in production. |
| `MAX_STORAGE_SIZE_MB` | 100 (1000 in 2019+) | ≥ 1024 MB for busy databases. When full it silently becomes `READ_ONLY` (`readonly_reason = 65536`). |
| `INTERVAL_LENGTH_MINUTES` | 60 | Lower for finer resolution at more storage. |
| `DATA_FLUSH_INTERVAL_SECONDS` | 900 | `sp_query_store_flush_db` forces a flush. |
| `STALE_QUERY_THRESHOLD_DAYS` | 367 (30 in 2019+) | Reduce to control growth. |
| `MAX_PLANS_PER_QUERY` | 200 | |
| `QUERY_CAPTURE_MODE` | `ALL` (`AUTO` in 2019+) | `AUTO` for heavy ad hoc workloads. |
| `SIZE_BASED_CLEANUP_MODE` | `OFF` in 2016 | `AUTO`: purges at 90 % down to 80 %. |

## Plan forcing

- `EXEC sys.sp_query_store_force_plan @query_id, @plan_id;` / `sp_query_store_unforce_plan`.
- A **temporary** fix: data evolves; fix statistics, indexes or the query and then unforce. Document every forced plan.
- `CLEAR ALL` deletes forced plans; turning Query Store `OFF` suspends forcing until it is re-enabled.
- Automatic plan correction (2017+): `ALTER DATABASE CURRENT SET AUTOMATIC_TUNING (FORCE_LAST_GOOD_PLAN = ON)`.
- Failure reasons (`last_force_failure_reason`): `8712` `NO_INDEX` (index dropped/disabled), `8637` `ONLINE_INDEX_BUILD`, `8684` `TIME_OUT`, `8690` `HINT_CONFLICT`, `8694` `DQ_NO_FORCING_SUPPORTED`, `8698` `NO_PLAN`.

## Catalog views and procedures

- Views: `sys.query_store_query_text`, `sys.query_store_query`, `sys.query_store_plan` (`is_forced_plan`, `force_failure_count`), `sys.query_store_runtime_stats` (`count_executions`, `avg_duration`, `avg_cpu_time`, `avg_logical_io_reads`, `execution_type_desc`), `sys.query_store_runtime_stats_interval`, `sys.query_context_settings`, `sys.query_store_wait_stats` (2017+).
- Procedures: `sp_query_store_force_plan`, `sp_query_store_unforce_plan`, `sp_query_store_remove_query`, `sp_query_store_remove_plan`, `sp_query_store_reset_exec_stats`, `sp_query_store_flush_db`.

## Live query statistics

- `sys.dm_exec_query_profiles` shows per-operator progress of running queries (actual vs estimated rows, elapsed, reads). Useful for queries that never finish.
- Requires `SET STATISTICS XML/PROFILE ON` or the lightweight profiling infrastructure (default in 2019+). Standard profiling has noticeable overhead; use it for active troubleshooting only. Not supported for natively compiled procedures.

## Audit signals

- Query Store `OFF`, or `actual_state_desc = READ_ONLY` while `desired_state_desc = READ_WRITE`.
- Queries with several plans and large variance in duration (regressions, parameter sniffing).
- Forced plans with `force_failure_count > 0` or forced plans with no documented reason.
- Many `Aborted` executions (client timeouts).
