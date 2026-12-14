# Types, memory, strings and DateTime

## Value vs reference types

- `struct` and primitives are copied on assignment and on method calls; changing a copy does not change the original. Watch for mutations of a struct read from a property, a collection indexer or a `foreach` variable: they change a copy and are lost.
- `class` instances are shared through references; a change made through one reference is visible through all of them. Copy defensively when a caller must not see later changes.
- Keep `struct` types small and immutable (`readonly struct` where the language version allows it) to avoid the lost-mutation bug above.

## Disposal and unmanaged resources

- Implement `IDisposable` on any class that owns unmanaged handles or other `IDisposable` objects, so they are released deterministically instead of whenever the GC runs.
- Wrap every `IDisposable` you create (`StreamReader`, `SqlConnection`, `CryptoStream`…) in a `using` statement or declaration, so `Dispose()` runs even when an exception is thrown.
- If a class has both a finalizer and `Dispose()`, call `GC.SuppressFinalize(this)` in `Dispose()` and guard cleanup with a `disposed` flag, to avoid a double release.
- Wrap raw OS handles (`IntPtr`) in a `SafeHandle` subclass instead of writing a custom finalizer; `SafeHandle` guarantees the release and prevents handle leaks.
- Use `WeakReference<T>` for caches of large objects that can be recreated, so the GC can reclaim them under memory pressure. Always call `TryGetTarget(out var target)` and handle the `false` case.

## Strings

- Strings are immutable; every concatenation allocates a new string. Use `StringBuilder` for repeated concatenation in loops.
- `string.Length` counts UTF-16 code units, not visible characters. Use `StringInfo.GetTextElementEnumerator()` (or `StringInfo.LengthInTextElements`) to count or split user-visible characters (emoji, combining marks, surrogate pairs).
- Always pass a `StringComparison` to `string.Equals`, `StartsWith`, `EndsWith`, `IndexOf` and `Compare`:
  - `Ordinal` / `OrdinalIgnoreCase` for identifiers, keys, paths and protocol tokens.
  - `CurrentCulture` / `CurrentCultureIgnoreCase` for text shown to users.

  Do not short-circuit equality with a `.Length` check: culturally equivalent strings can have different lengths.
- Override `ToString()` or add `[DebuggerDisplay]` on domain classes to make debugging and logs readable.

## DateTime parsing and formatting

- Use `DateTime.TryParse` / `TryParseExact` on untrusted input instead of `DateTime.Parse`; a `FormatException` is expensive and is not validation.
- Always pass an `IFormatProvider` (`CultureInfo.InvariantCulture` for machine formats, a specific `CultureInfo` for user input). The overload without it uses the host's regional settings, so `03/04/2025` means March or April depending on the server.
- Format specifiers are case-sensitive: `MM` is month and `mm` is minutes; `HH` is the 24-hour clock and `hh` the 12-hour clock. Check every custom format string for these swaps.
