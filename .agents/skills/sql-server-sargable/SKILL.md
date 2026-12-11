---
name: sqlserver-sargable-queries
description: Úsala al escribir, revisar u optimizar consultas T-SQL en SQL Server (WHERE, JOIN, MERGE): reglas de sargabilidad, antipatrones a evitar y cómo verificar el plan de ejecución.
---

# Consultas sargables en SQL Server

## Qué es sargable

**Sargable** (*Search ARGument ABLE*): un predicado es sargable cuando el optimizador puede usarlo para **buscar** directamente en un índice (Index Seek, eliminación de particiones, equi-join hash/merge) en vez de evaluar la condición fila a fila (Scan).

Regla de oro: **la columna debe quedar "desnuda" en un lado de la comparación**. Toda función, cálculo o conversión se aplica al parámetro o constante del otro lado.

## Antipatrones a evitar → alternativa sargable

| Evitar (no sargable) | Usar (sargable) |
|---|---|
| `WHERE YEAR(fecha) = 2024` | `WHERE fecha >= '20240101' AND fecha < '20250101'` |
| `WHERE CONVERT(varchar(8), fecha, 112) = '20240115'` | `WHERE fecha >= '20240115' AND fecha < '20240116'` |
| `WHERE DATEDIFF(day, fecha, GETDATE()) <= 30` | `WHERE fecha >= DATEADD(day, -30, CAST(GETDATE() AS date))` |
| `WHERE ISNULL(col, '') = @p` / `COALESCE(col, 'x') = @p` | `WHERE col = @p` (o `IS NOT DISTINCT FROM` en 2022+; si `@p` puede representar el valor por defecto: `(col = @p OR (col IS NULL AND @p = ''))` con cuidado del plan) |
| `WHERE LEFT(col, 3) = 'ABC'` / `SUBSTRING(col,1,3) = 'ABC'` | `WHERE col LIKE 'ABC%'` (escapando `_`, `%`, `[` si son literales) |
| `WHERE col LIKE '%ABC'` / `'%ABC%'` | Columna calculada persistida + índice, Full-Text Search, o columna invertida para sufijos |
| `WHERE UPPER(col) = 'X'` / `LTRIM(RTRIM(col)) = 'X'` | Usar collation CI y limpiar espacios en la carga (staging) |
| `WHERE col + 1 = 10` | `WHERE col = 10 - 1` (en multiplicación/división cuidar el truncamiento de enteros y conversión de tipos) |
| `WHERE dbo.fnScalar(col) = @x` | Lógica inline, TVF inline (`RETURNS TABLE AS RETURN`) o columna calculada indexada |
| `varchar` comparado con `nvarchar` (`N'...'`) o con `int` | Mismo tipo exacto y longitud en parámetro y columna (evitar `CONVERT_IMPLICIT` por precedencia de tipos) |
| `WHERE colA = @a OR colB = @b` (columnas distintas) | `UNION ALL` (si son excluyentes) o `UNION` de dos consultas sargables |
| `WHERE (@p IS NULL OR col = @p)` (catch-all) | `OPTION (RECOMPILE)` o SQL dinámico parametrizado con `sp_executesql` |
| `WHERE col NOT IN (SELECT ...)` | `WHERE NOT EXISTS (SELECT 1 ...)` (evita Scan costoso y el bug semántico con `NULL`) |
| `ON a.k = b.k OR (a.k IS NULL AND b.k IS NULL)` | `ON a.k IS NOT DISTINCT FROM b.k` (SQL Server 2022+), o claves sin `NULL` (miembro desconocido `-1` / `'N/A'`) |

Nota: `CAST(col_datetime AS date) = @fecha` es una excepción que SQL Server resuelve mediante rango dinámico con Seek, pero el patrón semiabierto `>= / <` sigue siendo preferible y universal.

## Reglas a seguir

1. **Columna desnuda**: nunca envolver la columna indexada en funciones, cálculos o conversiones.
2. **Tipos idénticos**: parámetros, variables y columnas de join con el mismo tipo, precisión/longitud y collation. Vigilar `varchar` vs `nvarchar` (ORMs) y comparaciones de texto contra números.
3. **Rangos de fecha semiabiertos**: `>= inicio AND < fin_siguiente`. Evitar `BETWEEN` con `datetime`/`datetime2`.
4. **Joins por igualdad pura**: condiciones `ON` basadas en equi-joins sin `OR` ni funciones para habilitar Hash/Merge Join o Index Seek.
5. **Evitar NULL en claves de negocio/join**: sustituir por miembro desconocido en staging (`-1`, `'N/A'`).
6. **Índices de cobertura**: clave del índice = columnas de igualdad primero, luego de rango (`WHERE`/`JOIN`); columnas proyectadas del `SELECT` en `INCLUDE` para eliminar Key Lookups.
7. **Proyección mínima**: evitar `SELECT *` para permitir índices cubrientes y reducir memoria concedida (*memory grants*) en `SORT`/`HASH`.
8. **Catch-all y parameter sniffing**: aplicar `OPTION (RECOMPILE)`, SQL dinámico con `sp_executesql` o `OPTIMIZE FOR` cuando la distribución de datos sea muy asimétrica.
9. **Tablas temporales (`#tmp`) frente a `@table_variable`**: preferir `#tmp` en volúmenes medianos/grandes por tener estadísticas reales de histograma.
10. **Evitar `NOLOCK`**: provoca lecturas sucias, filas duplicadas o saltadas (*allocation order scans*). Ante bloqueos de lectura/escritura, proponer `READ_COMMITTED_SNAPSHOT` (RCSI).
11. **Funciones escalares (UDF)**: evitarlas también en el `SELECT`, ya que se evalúan fila a fila e **inhiben el paralelismo** de toda la consulta si SQL Server (2019+) no logra inline-arlas.

## MERGE en particular

- El `ON` actúa como un JOIN: aplicar reglas 1, 2, 4 y 5, garantizando un índice único/adecuado en el destino sobre las columnas del `ON`.
- Deduplicar y filtrar el origen previamente (staging o `#tmp`); duplicados en el origen hacen fallar `MERGE`.
- En `WHEN MATCHED AND (...)`, detectar cambios reales usando `IS DISTINCT FROM` (2022+) o `HASHBYTES` precalculado para evitar escrituras vacías en el log de transacciones.
- En entornos concurrentes, añadir `WITH (HOLDLOCK)` (o `SERIALIZABLE`) sobre la tabla destino para evitar condiciones de carrera y violaciones de PK.
- En lotes masivos, considerar separar en `UPDATE` + `INSERT` dentro de una transacción explícita.

## Cómo verificar

1. Capturar el **plan de ejecución real** junto con métricas de E/S:
   ```sql
   SET STATISTICS IO, TIME ON;