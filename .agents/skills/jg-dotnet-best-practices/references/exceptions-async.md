# Exceptions, async and threading

## Exception handling

- Rethrow with `throw;`, never `throw ex;`, which resets the stack trace to the current line.
- To rethrow on another thread or later, capture with `ExceptionDispatchInfo.Capture(ex)` and call `.Throw()`; the original stack trace is preserved.
- Wrap an exception only to change its type and add domain context, and always pass the original as the inner exception: `throw new OrderImportException("Cannot import order 42", ex);`.
- Use exception filters (`catch (SqlException ex) when (ex.Number == 1205)`) instead of catch-and-rethrow; when the filter is `false` the stack is not unwound, which keeps crash dumps useful.
- Catch only what you can handle: recover, clean up, or add context. Do not catch `Exception` just to log and swallow it in library code.

## Tasks and async

- Use `Task.Run(...)` for CPU-bound background work, not `new Task(...)` + `Start()`.
- In async code, await `Task.WhenAll` / `Task.WhenAny`; do not block with `Task.WaitAll`, `.Wait()` or `.Result`, which waste threads and deadlock under a `SynchronizationContext` (UI, classic ASP.NET).
- Support cancellation cooperatively: accept a `CancellationToken`, pass it to `Task.Run` (or the `Task` constructor) and to the delegate body, and call `token.ThrowIfCancellationRequested()` inside loops. Passing the token to `Task.Run` makes the task end as `Canceled` instead of `Faulted`.
- Use `AsyncLocal<T>` to flow ambient data (correlation IDs, tenant) through async calls. Store value types or immutable objects; mutations of a shared object leak across parallel branches.
- For CPU-heavy loops over collections use `Parallel.For` / `Parallel.ForEach`. Aggregate shared results with `Interlocked` or the thread-local overloads (`localInit` / `localFinally`), never with unsynchronized writes.
- Producer/consumer:
  - Simple and synchronous: `BlockingCollection<T>`; call `CompleteAdding()` when the producer finishes so consumers exit.
  - Asynchronous with backpressure: TPL Dataflow (`BufferBlock<T>`, `TransformBlock<TInput, TOutput>`, `ActionBlock<T>`) with `BoundedCapacity` set.

## UI thread (WinForms / WPF)

- Never update UI controls from a background thread.
- Report progress with `IProgress<T>` / `Progress<T>`; create the `Progress<T>` on the UI thread so it captures the UI `SynchronizationContext`. `Report()` posts asynchronously, so updates can arrive out of order: report complete state, not deltas.
- Legacy WinForms: check `control.InvokeRequired` and marshal with `BeginInvoke` (asynchronous, preferred) or `Invoke` (synchronous; it can deadlock if the UI thread is waiting on the caller).
