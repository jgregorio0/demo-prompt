# Data testing

UI and API tests alone do not prove data integrity: verify data directly in storage and processing systems with a fault-finding mindset, since most data defects appear in failure and edge cases.

## 1. Test cases by building block

| System | Key properties | Priority test cases |
|---|---|---|
| Databases | Durable storage, schemas, replication (leader/follower) | Length and boundary limits; apostrophes and special characters; partial writes on network failure; retry and timeout behavior; race conditions and lost updates; replication lag (reading your own writes, time travelling reads, inconsistent ordering, write conflicts) |
| Caches (Redis, Memcached) | In-memory, fast, weaker durability | TTL expiry and token refresh; fallback when the cache is down (it must not be a single point of failure); routing in distributed caches; DB–cache synchronization and eviction; behavior at peak load |
| Batch processing (Spring Batch, Spark) | Time-bounded offline transformations | Whole file processed (no silent truncation); corrupted or null records quarantined, not fatal; idempotent retries and cleanup after failure; data skew; resource contention |
| Event streams (Kafka, RabbitMQ, Pub/Sub) | Asynchronous publish/subscribe | Schema contracts and backward/forward compatibility; ordering; consumer replay and offsets; dead-letter queues; broker outages; consumer lag |

## 2. Strategy

- Cover four branches: exploratory testing (sampling, SQL queries), automated functional tests (unit and integration first, following the pyramid), performance, and security/privacy.
- Analyze concurrency during design: timing-dependent race conditions are very hard to reproduce later.
- Seed macro-level test data through APIs, so schema refactors do not break tests; query the database directly only when no API exposes the data.

## 3. Tools

- **SQL:** filtering, `GROUP BY`/`HAVING`, subqueries and joins for exploratory verification.
- **JDBC or repository tests:** direct DB assertions in Java suites; wrap connections in utilities and close resources.
- **Testcontainers:** ephemeral databases and brokers for isolated, repeatable integration tests and DB portability checks.
- **Kafka testing (e.g. Zerocode, embedded or containerized brokers with Schema Registry):** declarative producer/consumer tests.
- **Deequ:** data quality checks (completeness, uniqueness, allowed values, non-negativity) before and after batch jobs.
