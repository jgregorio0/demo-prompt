/*
  jg-sql-server: read-only diagnostic queries for SQL Server audits.
  - Run section by section, in the target database where noted ("current database").
  - Cumulative DMVs reset on restart: always report sqlserver_start_time with the results.
  - Targets SQL Server 2017+ (STRING_AGG); version-specific sections are noted.
  - Azure SQL Database: skip sections 2.6, 2.7, 5.2, 5.3, 8.1 and 8.2 (instance-scoped objects are
    not exposed); use sys.dm_db_resource_stats and sys.dm_db_wait_stats instead.
  - Requires VIEW SERVER STATE (VIEW SERVER PERFORMANCE STATE in 2022+) and VIEW DATABASE STATE.
*/

/* ===== 0. Context ===== */
SELECT @@VERSION AS version,
       SERVERPROPERTY('Edition') AS edition,
       SERVERPROPERTY('ProductVersion') AS product_version,
       si.sqlserver_start_time,
       si.cpu_count,
       si.hyperthread_ratio,
       si.physical_memory_kb / 1024 AS physical_memory_mb,
       si.virtual_machine_type_desc,
       si.softnuma_configuration_desc
FROM sys.dm_os_sys_info AS si;

/* ===== 1. Schema and indexing (current database) ===== */

-- 1.1 Tables without primary key or without clustered index (heaps)
SELECT OBJECT_SCHEMA_NAME(t.object_id) AS schema_name,
       t.name AS table_name,
       CASE WHEN i.type = 0 THEN 1 ELSE 0 END AS is_heap,
       OBJECTPROPERTY(t.object_id, 'TableHasPrimaryKey') AS has_primary_key,
       SUM(p.rows) AS row_count
FROM sys.tables AS t
JOIN sys.indexes AS i ON i.object_id = t.object_id AND i.index_id IN (0, 1)
JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id = i.index_id
WHERE t.is_ms_shipped = 0
  AND (i.type = 0 OR OBJECTPROPERTY(t.object_id, 'TableHasPrimaryKey') = 0)
GROUP BY t.object_id, t.name, i.type
ORDER BY row_count DESC;

-- 1.2 Clustered index keys: width and uniqueidentifier columns
SELECT OBJECT_SCHEMA_NAME(i.object_id) AS schema_name,
       OBJECT_NAME(i.object_id) AS table_name,
       i.name AS index_name,
       i.is_unique,
       SUM(c.max_length) AS key_bytes,
       STRING_AGG(c.name + ' ' + ty.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS key_columns,
       MAX(CASE WHEN ty.name = 'uniqueidentifier' THEN 1 ELSE 0 END) AS has_guid_key
FROM sys.indexes AS i
JOIN sys.index_columns AS ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.key_ordinal > 0
JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
JOIN sys.types AS ty ON ty.user_type_id = c.user_type_id
WHERE i.type = 1 AND OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
GROUP BY i.object_id, i.name, i.is_unique
ORDER BY key_bytes DESC;

-- 1.3 Foreign keys disabled or not trusted
SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id) AS schema_name,
       OBJECT_NAME(fk.parent_object_id) AS table_name,
       fk.name AS foreign_key_name,
       fk.is_disabled,
       fk.is_not_trusted
FROM sys.foreign_keys AS fk
WHERE fk.is_disabled = 1 OR fk.is_not_trusted = 1;

-- 1.4 Foreign keys without a supporting index (leading column match)
SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id) AS schema_name,
       OBJECT_NAME(fk.parent_object_id) AS table_name,
       fk.name AS foreign_key_name,
       COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS column_name
FROM sys.foreign_keys AS fk
JOIN sys.foreign_key_columns AS fkc
  ON fkc.constraint_object_id = fk.object_id AND fkc.constraint_column_id = 1
WHERE NOT EXISTS (
    SELECT 1
    FROM sys.index_columns AS ic
    WHERE ic.object_id = fkc.parent_object_id
      AND ic.column_id = fkc.parent_column_id
      AND ic.key_ordinal = 1
);

-- 1.5 Duplicate or left-prefix overlapping indexes (same leading key columns)
WITH index_keys AS (
    SELECT i.object_id, i.index_id, i.name, i.type_desc,
           STRING_AGG(CAST(ic.column_id AS varchar(10)) + CASE WHEN ic.is_descending_key = 1 THEN 'D' ELSE 'A' END, ',')
               WITHIN GROUP (ORDER BY ic.key_ordinal) AS key_list
    FROM sys.indexes AS i
    JOIN sys.index_columns AS ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.key_ordinal > 0
    WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.type IN (1, 2) AND i.has_filter = 0
    GROUP BY i.object_id, i.index_id, i.name, i.type_desc
)
SELECT OBJECT_SCHEMA_NAME(a.object_id) AS schema_name,
       OBJECT_NAME(a.object_id) AS table_name,
       a.name AS index_name, a.key_list,
       b.name AS overlapped_by, b.key_list AS overlapped_by_keys
FROM index_keys AS a
JOIN index_keys AS b
  ON a.object_id = b.object_id AND a.index_id <> b.index_id
 AND (b.key_list = a.key_list OR b.key_list LIKE a.key_list + ',%')
 AND (b.key_list <> a.key_list OR a.index_id > b.index_id)
ORDER BY schema_name, table_name;

-- 1.6 Index usage: unused or write-heavy indexes, leftover hypothetical/DTA indexes
SELECT OBJECT_SCHEMA_NAME(i.object_id) AS schema_name,
       OBJECT_NAME(i.object_id) AS table_name,
       i.name AS index_name,
       i.type_desc,
       i.is_hypothetical,
       ISNULL(us.user_seeks, 0) AS user_seeks,
       ISNULL(us.user_scans, 0) AS user_scans,
       ISNULL(us.user_lookups, 0) AS user_lookups,
       ISNULL(us.user_updates, 0) AS user_updates
FROM sys.indexes AS i
LEFT JOIN sys.dm_db_index_usage_stats AS us
  ON us.object_id = i.object_id AND us.index_id = i.index_id AND us.database_id = DB_ID()
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.index_id > 0
ORDER BY user_updates DESC, (ISNULL(us.user_seeks, 0) + ISNULL(us.user_scans, 0) + ISNULL(us.user_lookups, 0)) ASC;

-- 1.7 Ranked missing index suggestions (consolidate before applying)
SELECT d.statement AS table_name,
       d.equality_columns,
       d.inequality_columns,
       d.included_columns,
       s.user_seeks,
       s.user_scans,
       CAST(s.avg_total_user_cost AS decimal(10,2)) AS avg_cost,
       CAST(s.avg_user_impact AS decimal(5,2)) AS avg_impact_pct,
       CAST((s.user_seeks + s.user_scans) * s.avg_total_user_cost * (s.avg_user_impact / 100.0) AS decimal(18,2)) AS improvement_measure
FROM sys.dm_db_missing_index_group_stats AS s
JOIN sys.dm_db_missing_index_groups AS g ON s.group_handle = g.index_group_handle
JOIN sys.dm_db_missing_index_details AS d ON g.index_handle = d.index_handle
WHERE d.database_id = DB_ID()
ORDER BY improvement_measure DESC;

-- 1.8 Fragmentation and page density (indexes > 1000 pages)
--     I/O intensive: run off-peak; on large databases use 'LIMITED' instead of 'SAMPLED' (no page density).
SELECT OBJECT_SCHEMA_NAME(ips.object_id) AS schema_name,
       OBJECT_NAME(ips.object_id) AS table_name,
       i.name AS index_name,
       ips.index_type_desc,
       CAST(ips.avg_fragmentation_in_percent AS decimal(5,2)) AS fragmentation_pct,
       CAST(ips.avg_page_space_used_in_percent AS decimal(5,2)) AS page_density_pct,
       ips.page_count,
       ips.forwarded_record_count
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'SAMPLED') AS ips
JOIN sys.indexes AS i ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.page_count > 1000
  AND (ips.avg_fragmentation_in_percent > 10 OR ips.avg_page_space_used_in_percent < 70 OR ips.forwarded_record_count > 0)
ORDER BY ips.page_count DESC;

-- 1.9 Columns whose type or length differs between FK and referenced PK/unique key
SELECT OBJECT_NAME(fkc.parent_object_id) AS table_name,
       pc.name AS column_name, TYPE_NAME(pc.user_type_id) AS column_type, pc.max_length,
       OBJECT_NAME(fkc.referenced_object_id) AS referenced_table,
       rc.name AS referenced_column, TYPE_NAME(rc.user_type_id) AS referenced_type, rc.max_length AS referenced_max_length
FROM sys.foreign_key_columns AS fkc
JOIN sys.columns AS pc ON pc.object_id = fkc.parent_object_id AND pc.column_id = fkc.parent_column_id
JOIN sys.columns AS rc ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id
WHERE pc.user_type_id <> rc.user_type_id OR pc.max_length <> rc.max_length;

/* ===== 2. Waits and concurrency ===== */

-- 2.1 Active user requests and real-time waits
SELECT r.session_id, r.status, r.command, r.blocking_session_id,
       r.wait_type, r.wait_time, r.wait_resource, r.cpu_time, r.logical_reads,
       r.total_elapsed_time, DB_NAME(r.database_id) AS database_name
FROM sys.dm_exec_requests AS r
JOIN sys.dm_exec_sessions AS s ON r.session_id = s.session_id
WHERE s.is_user_process = 1 AND r.session_id <> @@SPID;

-- 2.2 Waits of every thread of a session (parallel queries, root blockers)
DECLARE @target_session_id int = NULL;   -- set to the session to inspect before running
SELECT session_id, exec_context_id, wait_duration_ms, wait_type,
       blocking_session_id, blocking_exec_context_id, resource_description
FROM sys.dm_os_waiting_tasks
WHERE session_id = @target_session_id;

-- 2.3 Head blockers and their last statement
SELECT DISTINCT r.blocking_session_id AS head_blocker,
       ib.event_info AS last_statement
FROM sys.dm_exec_requests AS r
CROSS APPLY sys.dm_exec_input_buffer(r.blocking_session_id, NULL) AS ib
WHERE r.blocking_session_id > 0
  AND r.blocking_session_id NOT IN (SELECT session_id FROM sys.dm_exec_requests WHERE blocking_session_id > 0);

-- 2.4 Top cumulative waits, excluding benign waits
SELECT wait_type, waiting_tasks_count, wait_time_ms,
       CAST(wait_time_ms * 100.0 / SUM(wait_time_ms) OVER () AS decimal(5,2)) AS pct,
       CAST(signal_wait_time_ms * 100.0 / NULLIF(wait_time_ms, 0) AS decimal(5,2)) AS signal_pct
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
    'SOS_WORK_DISPATCHER','SP_SERVER_DIAGNOSTICS_SLEEP','SQLTRACE_BUFFER_FLUSH',
    'SQLTRACE_INCREMENTAL_FLUSH_SLEEP','SQLTRACE_WAIT_ENTRIES','WAIT_FOR_RESULTS','WAITFOR',
    'WAITFOR_TASKSHUTDOWN','WAIT_XTP_HOST_WAIT','WAIT_XTP_OFFLINE_CKPT_NEW_LOG',
    'WAIT_XTP_CKPT_CLOSE','XE_DISPATCHER_JOIN','XE_DISPATCHER_WAIT','XE_TIMER_EVENT'
  )
ORDER BY wait_time_ms DESC;

-- 2.5 Queries waiting for memory grants
SELECT session_id, requested_memory_kb, granted_memory_kb, ideal_memory_kb, wait_time_ms, dop
FROM sys.dm_exec_query_memory_grants
WHERE grant_time IS NULL;

-- 2.6 Spinlock contention
SELECT TOP 20 name, collisions, spins, spins_per_collision, sleep_time, backoffs
FROM sys.dm_os_spinlock_stats
ORDER BY spins DESC;

-- 2.7 Recent deadlocks captured by system_health
SELECT CAST(event_data AS xml).value('(event/@timestamp)[1]', 'datetime2') AS event_time_utc,
       CAST(event_data AS xml).query('(event/data/value/deadlock)[1]') AS deadlock_graph
FROM sys.fn_xe_file_target_read_file('system_health*.xel', NULL, NULL, NULL)
WHERE object_name = 'xml_deadlock_report';

/* ===== 3. Queries, plans and statistics ===== */

-- 3.1 Top cached queries by total CPU (grouped by query_hash)
SELECT TOP 20
       qs.query_hash,
       SUM(qs.execution_count) AS executions,
       SUM(qs.total_worker_time) / 1000 AS total_cpu_ms,
       SUM(qs.total_worker_time) / SUM(qs.execution_count) AS avg_cpu_us,
       SUM(qs.total_logical_reads) / SUM(qs.execution_count) AS avg_logical_reads,
       SUM(qs.total_elapsed_time) / SUM(qs.execution_count) AS avg_elapsed_us,
       MAX(qs.max_grant_kb) AS max_grant_kb,
       MAX(qs.max_used_grant_kb) AS max_used_grant_kb,
       MIN(SUBSTRING(st.text, (qs.statement_start_offset / 2) + 1,
           ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(st.text)
             ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2) + 1)) AS sample_statement
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
GROUP BY qs.query_hash
ORDER BY total_cpu_ms DESC;

-- 3.2 Cached plans with implicit conversions or missing indexes (expensive: limit to top plans)
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT TOP 20 qs.query_hash, qs.total_worker_time, qp.query_plan
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) AS qp
WHERE qp.query_plan.exist('//PlanAffectingConvert') = 1
   OR qp.query_plan.exist('//MissingIndexes') = 1
ORDER BY qs.total_worker_time DESC;

-- 3.3 Single-use plan cache bloat
SELECT objtype, COUNT(*) AS plans,
       SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END) AS single_use_plans,
       SUM(CAST(size_in_bytes AS bigint)) / 1048576 AS size_mb
FROM sys.dm_exec_cached_plans
GROUP BY objtype
ORDER BY size_mb DESC;

-- 3.4 Optimizer counters
SELECT counter, occurrence, value
FROM sys.dm_exec_query_optimizer_info
WHERE counter IN ('optimizations', 'trivial plan', 'timeout', 'memory limit exceeded', 'contains subquery', 'unnest failed');

-- 3.5 Statistics staleness (current database)
SELECT OBJECT_SCHEMA_NAME(s.object_id) AS schema_name,
       OBJECT_NAME(s.object_id) AS table_name,
       s.name AS stats_name,
       sp.last_updated,
       sp.rows,
       sp.rows_sampled,
       sp.modification_counter
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS sp
WHERE OBJECTPROPERTY(s.object_id, 'IsUserTable') = 1
ORDER BY sp.modification_counter DESC;

/* ===== 4. Query Store (current database) ===== */

-- 4.1 State and storage
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       current_storage_size_mb, max_storage_size_mb,
       query_capture_mode_desc, size_based_cleanup_mode_desc, stale_query_threshold_days
FROM sys.database_query_store_options;

-- 4.2 Top consumers and number of plans per query
SELECT TOP 25
       q.query_id,
       COUNT(DISTINCT p.plan_id) AS distinct_plans,
       SUM(rs.count_executions) AS executions,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / 1000.0 AS decimal(18,2)) AS total_cpu_ms,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS decimal(18,2)) AS total_duration_ms,
       CAST(AVG(rs.avg_logical_io_reads) AS decimal(18,2)) AS avg_logical_reads,
       MIN(qt.query_sql_text) AS query_sql_text
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
GROUP BY q.query_id
ORDER BY total_cpu_ms DESC;

-- 4.3 Forced plans, forcing failures and aborted/exception executions
SELECT p.query_id, p.plan_id, p.is_forced_plan, p.force_failure_count,
       p.last_force_failure_reason_desc,
       rs.execution_type_desc, SUM(rs.count_executions) AS executions
FROM sys.query_store_plan AS p
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE p.is_forced_plan = 1 OR p.force_failure_count > 0 OR rs.execution_type <> 0
GROUP BY p.query_id, p.plan_id, p.is_forced_plan, p.force_failure_count,
         p.last_force_failure_reason_desc, rs.execution_type_desc;

/* ===== 5. Configuration ===== */

-- 5.1 Key instance settings and pending changes
SELECT name, value, value_in_use, is_dynamic, is_advanced
FROM sys.configurations
WHERE value <> value_in_use OR name IN (
    'max degree of parallelism', 'cost threshold for parallelism',
    'max server memory (MB)', 'min server memory (MB)',
    'optimize for ad hoc workloads', 'backup compression default',
    'blocked process threshold (s)', 'query governor cost limit', 'max worker threads'
);

-- 5.2 Active global trace flags
DBCC TRACESTATUS(-1);

-- 5.3 Instant File Initialization and service accounts
SELECT servicename, service_account, instant_file_initialization_enabled
FROM sys.dm_server_services;

-- 5.4 Database settings
SELECT name, compatibility_level, recovery_model_desc, page_verify_option_desc,
       is_auto_create_stats_on, is_auto_update_stats_on, is_auto_update_stats_async_on,
       is_auto_shrink_on, is_auto_close_on, is_read_committed_snapshot_on,
       snapshot_isolation_state_desc, is_query_store_on, log_reuse_wait_desc
FROM sys.databases;

-- 5.5 Database scoped configurations (current database)
SELECT name, value, value_for_secondary
FROM sys.database_scoped_configurations;

/* ===== 6. tempdb ===== */

-- 6.1 tempdb files: count, size and growth (must be equal)
SELECT name, type_desc, size * 8 / 1024 AS size_mb,
       CASE WHEN is_percent_growth = 1 THEN CAST(growth AS varchar(10)) + ' %'
            ELSE CAST(growth * 8 / 1024 AS varchar(10)) + ' MB' END AS growth,
       physical_name
FROM tempdb.sys.database_files;

-- 6.2 tempdb allocation latch contention (PFS/GAM/SGAM)
SELECT session_id, exec_context_id, wait_type, wait_duration_ms,
       blocking_session_id, resource_description
FROM sys.dm_os_waiting_tasks
WHERE wait_type LIKE 'PAGELATCH%' AND resource_description LIKE '2:%';

-- 6.3 tempdb space usage by category
SELECT SUM(user_object_reserved_page_count) / 128.0 AS user_objects_mb,
       SUM(internal_object_reserved_page_count) / 128.0 AS internal_objects_mb,
       SUM(version_store_reserved_page_count) / 128.0 AS version_store_mb,
       SUM(unallocated_extent_page_count) / 128.0 AS free_space_mb
FROM tempdb.sys.dm_db_file_space_usage;

-- 6.4 Sessions consuming tempdb internal objects (spills, worktables)
SELECT t.session_id, t.request_id,
       SUM(t.internal_objects_alloc_page_count) / 128.0 AS internal_alloc_mb,
       SUM(t.user_objects_alloc_page_count) / 128.0 AS user_alloc_mb
FROM tempdb.sys.dm_db_task_space_usage AS t
JOIN sys.dm_exec_sessions AS s ON s.session_id = t.session_id AND s.is_user_process = 1
GROUP BY t.session_id, t.request_id
HAVING SUM(t.internal_objects_alloc_page_count) + SUM(t.user_objects_alloc_page_count) > 0
ORDER BY internal_alloc_mb DESC;

-- 6.5 Oldest active snapshot transactions (block version store cleanup)
SELECT TOP 10 session_id, transaction_id, elapsed_time_seconds
FROM sys.dm_tran_active_snapshot_database_transactions
ORDER BY elapsed_time_seconds DESC;

/* ===== 7. In-memory and columnstore (current database) ===== */

-- 7.1 Hash index bucket sizing
SELECT OBJECT_NAME(hs.object_id) AS table_name,
       i.name AS index_name,
       hs.total_bucket_count,
       hs.empty_bucket_count,
       CAST(hs.empty_bucket_count * 100.0 / hs.total_bucket_count AS decimal(5,2)) AS empty_pct,
       hs.avg_chain_length,
       hs.max_chain_length
FROM sys.dm_db_xtp_hash_index_stats AS hs
JOIN sys.indexes AS i ON i.object_id = hs.object_id AND i.index_id = hs.index_id;

-- 7.2 Memory used by memory-optimized tables
SELECT OBJECT_NAME(object_id) AS table_name,
       memory_used_by_table_kb / 1024 AS table_mb,
       memory_used_by_indexes_kb / 1024 AS indexes_mb
FROM sys.dm_db_xtp_table_memory_stats
WHERE object_id > 0;

-- 7.3 Columnstore rowgroup health
SELECT OBJECT_NAME(object_id) AS table_name,
       index_id, row_group_id, state_desc, total_rows, deleted_rows,
       trim_reason_desc,
       CAST(100.0 * ISNULL(deleted_rows, 0) / NULLIF(total_rows, 0) AS decimal(5,2)) AS deleted_pct
FROM sys.dm_db_column_store_row_group_physical_stats
ORDER BY deleted_pct DESC;

/* ===== 8. Storage and log ===== */

-- 8.1 File-level I/O latency
SELECT DB_NAME(mf.database_id) AS database_name,
       mf.type_desc,
       mf.physical_name,
       fs.num_of_reads,
       CAST(fs.io_stall_read_ms * 1.0 / NULLIF(fs.num_of_reads, 0) AS decimal(10,2)) AS avg_read_latency_ms,
       fs.num_of_writes,
       CAST(fs.io_stall_write_ms * 1.0 / NULLIF(fs.num_of_writes, 0) AS decimal(10,2)) AS avg_write_latency_ms,
       CAST(fs.size_on_disk_bytes / 1048576.0 AS decimal(12,2)) AS size_mb
FROM sys.dm_io_virtual_file_stats(NULL, NULL) AS fs
JOIN sys.master_files AS mf ON mf.database_id = fs.database_id AND mf.file_id = fs.file_id
ORDER BY (fs.io_stall_read_ms + fs.io_stall_write_ms) DESC;

-- 8.2 File layout, growth settings and volumes
SELECT DB_NAME(mf.database_id) AS database_name,
       mf.type_desc, mf.name, mf.physical_name,
       mf.size * 8 / 1024 AS size_mb,
       CASE WHEN mf.is_percent_growth = 1 THEN CAST(mf.growth AS varchar(10)) + ' %'
            ELSE CAST(mf.growth * 8 / 1024 AS varchar(10)) + ' MB' END AS growth,
       vs.volume_mount_point,
       CAST(vs.available_bytes / 1073741824.0 AS decimal(10,2)) AS volume_free_gb
FROM sys.master_files AS mf
CROSS APPLY sys.dm_os_volume_stats(mf.database_id, mf.file_id) AS vs
ORDER BY vs.volume_mount_point, database_name;

-- 8.3 VLF count per database (2016 SP2+)
SELECT d.name AS database_name, COUNT(li.database_id) AS vlf_count
FROM sys.databases AS d
CROSS APPLY sys.dm_db_log_info(d.database_id) AS li
WHERE d.state = 0   -- online databases only
GROUP BY d.name
ORDER BY vlf_count DESC;

/* ===== 9. Performance counters (point-in-time values) ===== */
SELECT RTRIM(object_name) AS object_name, RTRIM(counter_name) AS counter_name,
       RTRIM(instance_name) AS instance_name, cntr_value
FROM sys.dm_os_performance_counters
WHERE counter_name IN ('Page life expectancy', 'Memory Grants Pending',
                       'Total Server Memory (KB)', 'Target Server Memory (KB)',
                       'Processes blocked')
   OR (counter_name = 'Log Growths' AND instance_name <> '_Total');
