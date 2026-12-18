# Sargable queries

## Definition

A predicate is **sargable** (*Search ARGument ABLE*) when the optimizer can use it to seek into an index, eliminate partitions or drive an equality hash/merge join, instead of evaluating it row by row in a scan.

Rule: **leave the column bare on one side of the comparison**. Apply every function, calculation or conversion to the parameter or constant on the other side.

## Anti-patterns and sargable rewrites

| Avoid (non-sargable) | Use (sargable) |
| --- | --- |
| `WHERE YEAR(order_date) = 2024` | `WHERE order_date >= '20240101' AND order_date < '20250101'` |
| `WHERE CONVERT(varchar(8), order_date, 112) = '20240115'` | `WHERE order_date >= '20240115' AND order_date < '20240116'` |
| `WHERE DATEDIFF(day, order_date, GETDATE()) <= 30` | `WHERE order_date >= DATEADD(day, -30, CAST(GETDATE() AS date))` |
| `WHERE ISNULL(col, '') = @p` / `COALESCE(col, 'x') = @p` | `WHERE col = @p`; if `@p` can stand for the default value: `(col = @p OR (col IS NULL AND @p = ''))`, then check the plan. |
| `WHERE LEFT(col, 3) = 'ABC'` / `SUBSTRING(col, 1, 3) = 'ABC'` | `WHERE col LIKE 'ABC%'` (escape `_`, `%` and `[` when they are literals). |
| `WHERE col LIKE '%ABC'` / `'%ABC%'` | Persisted computed column with an index (e.g. `REVERSE(col)` for suffixes) or Full-Text Search. |
| `WHERE UPPER(col) = 'X'` / `LTRIM(RTRIM(col)) = 'X'` | Case-insensitive collation; trim values on load (staging). |
| `WHERE col + 1 = 10` | `WHERE col = 10 - 1` (with multiplication or division, watch integer truncation and type conversion). |
| `WHERE dbo.fnScalar(col) = @x` | Inline logic, inline TVF (`RETURNS TABLE AS RETURN`) or an indexed computed column. |
| `varchar` column compared with `nvarchar` (`N'...'`) or with `int` | Same type, length and collation on parameter and column; data type precedence converts the column (`CONVERT_IMPLICIT`). |
| `WHERE colA = @a OR colB = @b` (different columns) | `UNION ALL` of two sargable queries when the branches are mutually exclusive, otherwise `UNION`. |
| `WHERE (@p IS NULL OR col = @p)` (catch-all) | `OPTION (RECOMPILE)` or parameterized dynamic SQL with `sp_executesql`. |
| `WHERE col NOT IN (SELECT ...)` | `WHERE NOT EXISTS (SELECT 1 ...)`: avoids the `NULL` semantic trap and the extra anti-join work. |
| `ON a.k = b.k OR (a.k IS NULL AND b.k IS NULL)` | `ON a.k IS NOT DISTINCT FROM b.k` (2022+), or keys without `NULL` (unknown member `-1` / `'N/A'`). |

Exception: `CAST(datetime_col AS date) = @d` still gets a seek through a dynamic range, but the half-open `>= / <` range remains the portable choice.

## Query rules

1. **Bare columns:** never wrap an indexed column in functions, calculations or conversions.
2. **Identical types:** parameters, variables and join columns share type, precision/length and collation. Watch `varchar` vs `nvarchar` from ORMs and text compared with numbers.
3. **Half-open date ranges:** `>= start AND < next_start`. Avoid `BETWEEN` with `datetime`/`datetime2`.
4. **Pure equality joins:** `ON` conditions without `OR` or functions, so hash/merge joins and index seeks stay available.
5. **No `NULL` in business or join keys:** replace with an unknown member in staging (`-1`, `'N/A'`).
6. **Minimal projection:** no `SELECT *`, so covering indexes work and `Sort`/`Hash` memory grants stay small.
7. **Scalar UDFs also in `SELECT`:** they run row by row and, unless inlined (2019+), force a serial plan for the whole query.

## MERGE

- `ON` behaves like a join: apply rules 1, 2, 4 and 5, with a unique or suitable index on the target over the `ON` columns.
- Deduplicate and filter the source first (staging or `#temp`): duplicate source rows make `MERGE` fail.
- In `WHEN MATCHED AND (...)`, detect real changes with `IS DISTINCT FROM` (2022+) or a precomputed `HASHBYTES`, so unchanged rows do not generate log writes.
- Under concurrency, add `WITH (HOLDLOCK)` on the target to avoid race conditions and primary key violations.
- For large batches, consider a separate `UPDATE` + `INSERT` inside an explicit transaction.

## Verification

1. Capture the **actual execution plan** with I/O and time metrics:

   ```sql
   SET STATISTICS IO, TIME ON;
   -- run the query
   SET STATISTICS IO, TIME OFF;
   ```

2. Confirm `Index Seek` (or partition elimination) on the predicate; a `Seek Predicate` is sargable, a residual `Predicate` on the same operator is not.
3. Look for `CONVERT_IMPLICIT` warnings and for `ActualRowsRead` much larger than `ActualRows`.
4. Compare logical reads and CPU time before and after the rewrite with the same parameter values, including a skewed value when parameter sniffing is suspected.
