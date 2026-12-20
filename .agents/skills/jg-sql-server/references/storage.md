# Storage and transaction log

## Principles

- Disk is the slowest component: optimize the storage infrastructure **and** reduce I/O inside SQL Server (indexes, sargable queries, tempdb, compression, in-memory technologies).
- Topologies: SAN (enterprise standard, needed for shared-storage failover clusters), PCIe/flash (removes seek latency, great for random reads, does not remove the need for index tuning), DAS, SMB shares. Coordinate with storage admins on caching, compression and snapshots.

## File layout and sizing

- Separate **data** (`.mdf`/`.ndf`), **log** (`.ldf`) and **tempdb** on different volumes/LUNs.
- Data: multiple equal-sized files per filegroup benefit from proportional fill.
- Log: **one log file per database**, on storage tuned for sequential writes. Several busy logs on the same volume turn sequential writes into random I/O.
- Pre-size data and log files for expected growth; keep autogrowth in **fixed MB** as a safety net (never percent on large files).
- **Never shrink** routinely: it fragments indexes and the file grows again.
- IFI speeds up data file growth only; log growth is always zeroed (small growths up to 64 MB excepted in 2022+).
- Read-ahead reads up to 64 contiguous pages (512 KB); fragmentation reduces its efficiency.

## Virtual log files (VLFs)

- Many small autogrowths create thousands of VLFs, slowing log backups, replication, AG synchronization and crash recovery.
- Inspect with `sys.dm_db_log_info` (2016 SP2+) or `DBCC LOGINFO`. Fix: back up the log, shrink the log once, regrow it in large fixed steps.
- Log reuse blockers: `sys.databases.log_reuse_wait_desc` (`LOG_BACKUP`, `ACTIVE_TRANSACTION`, `REPLICATION`, `AVAILABILITY_REPLICA`).

## Storage features

- **Row/page compression** (Standard edition from 2016 SP1): less I/O and memory for some CPU; estimate with `sp_estimate_data_compression_savings`.
- **Backup compression:** enable by default.
- **Delayed durability** (`ALLOWED` / `FORCED`): asynchronous log flush; removes `WRITELOG` latency at the risk of losing recently committed transactions on a crash. Only with explicit business acceptance.
- **Partitioning:** for manageability (sliding windows, partition switching, per-partition maintenance), not as a general performance fix.

## RAID

| Level | Redundancy | Efficiency | Suitability |
| --- | --- | --- | --- |
| RAID 0 | None | 100 % | Never for data or log. |
| RAID 1 | 1 drive | 50 % | Binaries, small log volumes. |
| RAID 5 | 1 drive | (N−1)/N | Read-heavy; write penalty for random OLTP writes. |
| RAID 6 | 2 drives | (N−2)/N | Archive / read-mostly. |
| RAID 10 | 1 per mirror pair | 50 % | Preferred for OLTP data and log. |

## Benchmarking and validation

- Latency targets: < 1–5 ms on flash/SAN, < 10–15 ms on spinning disks (`Avg. Disk sec/Read|Write`, or `sys.dm_io_virtual_file_stats`).
- IOPS ≈ 1000 / latency (ms) per outstanding I/O; also watch throughput (bytes/sec) and queue length.
- Format SQL Server volumes with a **64 KB NTFS allocation unit** and correct partition alignment.
- `Diskspd`: raw IOPS, throughput and latency percentiles by block size, threads, queue depth and read/write mix.
- `SQLIOSim`: validates reliability and integrity with SQL Server-like I/O patterns before go-live (never in production).

## Audit signals

- Data, log and tempdb on the same volume; multiple log files per database; RAID 0 or RAID 5 for write-heavy logs.
- Percent autogrowth, tiny fixed growth, frequent growth events, scheduled shrink jobs or `AUTO_SHRINK`.
- Hundreds or thousands of VLFs; `log_reuse_wait_desc` stuck on `LOG_BACKUP`.
- Average write latency on log files above a few ms; volumes not formatted with 64 KB clusters.
- Delayed durability enabled without documented acceptance of data loss.
