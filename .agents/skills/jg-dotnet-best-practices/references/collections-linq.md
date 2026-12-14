# Collections and LINQ

## Dictionaries

- Use `dict.TryGetValue(key, out var value)` instead of `ContainsKey(key)` followed by `dict[key]`; the pair hashes and searches twice.
- Remove entries with `dict.Remove(key)`. `dict[key] = null` keeps the key with a `null` value, so `ContainsKey` still returns `true`.
- Create string-keyed dictionaries with an explicit comparer when keys are case-insensitive: `new Dictionary<string, T>(StringComparer.OrdinalIgnoreCase)`.
- `ConcurrentDictionary.GetOrAdd(key, factory)` can run the factory more than once when threads race on a cache miss. When the factory is expensive or has side effects, store `Lazy<TValue>` with `LazyThreadSafetyMode.ExecutionAndPublication` and read `.Value`:

  ```csharp
  private static readonly ConcurrentDictionary<string, Lazy<Report>> Cache =
      new ConcurrentDictionary<string, Lazy<Report>>();

  public Report Get(string key) =>
      Cache.GetOrAdd(key, k => new Lazy<Report>(() => Build(k), LazyThreadSafetyMode.ExecutionAndPublication)).Value;
  ```

## Read-only collections

- Keep the backing `List<T>` private and expose `list.AsReadOnly()` (or `IReadOnlyList<T>`) so callers cannot add or remove items.
- A read-only collection is shallow: callers can still mutate the reference-type elements inside it. Use immutable element types when that matters.

## LINQ

- Queries are deferred: they run every time they are enumerated. Materialize with `.ToList()` / `.ToArray()` when the result is enumerated more than once or must not change afterwards. Watch for multiple enumeration of an `IEnumerable<T>` parameter.
- `Cast<T>()` only performs reference casts and unboxing; it throws `InvalidCastException` for numeric conversions such as `int` → `decimal`. Use `.Select(x => (decimal)x)`.
- `ToDictionary()` throws `ArgumentException` on duplicate keys. Use `ToLookup()` (or `GroupBy`) when duplicates are possible.
- `Concat()` keeps duplicates; `Union()` removes them. Pick deliberately.
- Keep LINQ pure. Use a `foreach` loop for side effects instead of `.ToList().ForEach(...)`, which also allocates a throwaway list.
- `All()` returns `true` on an empty sequence. Guard with `Any()` when "empty" must not mean "valid".
