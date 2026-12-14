# Architecture, reflection and performance

## Dependency injection

- Inject dependencies through the constructor as interfaces and store them in `private readonly` fields. Do not create infrastructure (database, file system, HTTP, clock) inside business classes; it makes them impossible to unit test with mocks or stubs.
- Let a DI container (Autofac, Castle Windsor, Unity…) build complex object graphs and own the lifetime and disposal of the components it resolves. Check lifetimes: a singleton must not capture a shorter-lived dependency (for example a per-request unit of work), or it will be shared across requests.

## Reflection and expression trees

- Reflection (`GetField`, `GetProperty`, `GetCustomAttributes`) is slow. Cache the results in a static dictionary (for example enum value → attribute description) when they are read repeatedly.
- Build dynamic predicates with `System.Linq.Expressions` (`Expression.Parameter`, `Expression.Property`, `Expression.Equal`, `Expression.Lambda`) so ORMs such as Entity Framework can translate them to SQL. A compiled delegate (`Func<T, bool>`) cannot be translated and forces in-memory filtering.
- Combine conditions with `Expression.AndAlso` / `Expression.OrElse` (short-circuit), not `Expression.And` / `Expression.Or` (bitwise, both sides always evaluated).

## Diagnostics and timing

- Measure elapsed time with `System.Diagnostics.Stopwatch` (`Stopwatch.StartNew()`), never with `DateTime.Now` differences or `System.Windows.Forms.Timer` (single-threaded, about 55 ms resolution).
- For micro-benchmarks prefer a benchmarking harness (BenchmarkDotNet) over ad-hoc loops, to account for JIT warm-up and GC noise.
