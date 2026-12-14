---
name: jg-dotnet-best-practices
description: Writes, reviews and refactors C# / .NET code (.NET Framework and modern .NET) following proven best practices for value vs reference types, IDisposable and SafeHandle, strings and culture, DateTime parsing, dictionaries and ConcurrentDictionary, LINQ, exception handling, async/await and the TPL, UI thread marshaling, ADO.NET, dependency injection, reflection and expression trees, file I/O, JSON/XML serialization, cryptography and HttpClient. Use it when the user asks to write or review C# code, audit a .NET project or pull request, fix memory leaks, deadlocks, lost stack traces, SQL injection or performance problems in .NET, or asks for .NET / C# best practices, idioms or anti-patterns.
---

# .NET best practices

Produce C# code that is correct, leak-free, culture-safe and efficient, and catch the classic .NET anti-patterns during review before they reach production.

Terminology: a **rule** is one practice from the references; a **finding** is a place in the code that breaks a rule.

## Workflow

1. **Detect the target framework.** Read the `.csproj` files (`<TargetFramework>`, `<TargetFrameworks>`, `<LangVersion>`), `packages.config` or `Directory.Build.props`. Classify the code as **.NET Framework** (`net4x`) or **modern .NET** (`net5.0`+ / `netstandard`). The rules come from .NET Framework guidance; on modern .NET apply "Modern .NET overrides", because several legacy APIs are obsolete there.
2. **Identify the mode:**
   - **Write:** implement or change code.
   - **Review:** audit existing code, a diff or a pull request.
3. **Map the code to areas** and read only the references that apply:

   | Area in the code | Read |
   | --- | --- |
   | `struct`/`class` design, `IDisposable`, finalizers, `IntPtr`, caches, `string`, `StringBuilder`, `DateTime` | `references/types-memory-strings.md` |
   | `Dictionary`, `ConcurrentDictionary`, read-only collections, LINQ queries | `references/collections-linq.md` |
   | `try`/`catch`, `throw`, `Task`, `async`/`await`, `Parallel`, pipelines, WinForms/WPF updates | `references/exceptions-async.md` |
   | `SqlConnection`/`SqlCommand`, files and directories, JSON/XML, encryption, HTTP | `references/data-io-security.md` |
   | Constructors and dependencies, reflection, `System.Linq.Expressions`, timing and benchmarks | `references/architecture-performance.md` |

4. **Apply the rules.**
   - **Write:** follow the project's existing conventions first, then the rules. Do not refactor unrelated code.
   - **Review:** check each changed file against the rules of its areas. Rank findings by severity: **high** (security hole, data loss, leak, deadlock, crash), **medium** (wrong results in some cultures or edge cases, lost diagnostics, avoidable performance cost), **low** (readability, idiom).
5. **Verify.** Build the solution (`dotnet build`, or `msbuild` for .NET Framework projects) and run the affected tests (`dotnet test`). Report any step you could not run.

## Modern .NET overrides

Apply these only when the target is modern .NET; on .NET Framework keep the rule as written in the references.

| Legacy rule | Modern .NET replacement |
| --- | --- |
| `RNGCryptoServiceProvider` for random IV/salt | `RandomNumberGenerator.GetBytes(...)` (the provider class is obsolete) |
| `Rfc2898DeriveBytes` constructor | `Rfc2898DeriveBytes.Pbkdf2(...)` with SHA-256 and a high iteration count |
| `Newtonsoft.Json` settings | `System.Text.Json` (`JsonNamingPolicy.CamelCase`, `DefaultIgnoreCondition`, `ReferenceHandler.IgnoreCycles`) unless the project already uses Newtonsoft |
| `ConfigurationManager.ConnectionStrings` | `IConfiguration` and the options pattern (`appsettings.json`, user secrets, environment variables) |
| Third-party IoC container | Built-in `Microsoft.Extensions.DependencyInjection` unless the project already uses another container |
| `new HttpClient()` per call | `IHttpClientFactory` or a long-lived shared `HttpClient` |
| `System.Data.SqlClient` | `Microsoft.Data.SqlClient` |
| `BlockingCollection<T>` / TPL Dataflow for simple async pipelines | A bounded `System.Threading.Channels` channel |

## Output format

- **Write mode:** the code changes, then a short list of the rules applied that are not obvious from the code (for example "used `TryParseExact` with `InvariantCulture` because the input is ISO 8601").
- **Review mode:** findings grouped by severity, each as `file:line` — the problem — why it matters — the concrete fix (a code snippet when the fix is not a one-liner). End with a one-line verdict. If there are no findings, say so and list the areas checked.

## Common mistakes

- **Applying legacy APIs to modern .NET:** recommending `RNGCryptoServiceProvider`, `WebClient` or `ConfigurationManager` in a `net8.0` project produces obsolete-API warnings and rework. Do step 1 first.
- **Flagging rules out of context:** a `Dictionary` without a comparer, or `DateTime.Parse` on a trusted ISO constant, is not a finding. Report a finding only when the code path can actually hit the failure (user input, several cultures, concurrency, large data).
- **Fixing sync-over-async partially:** replacing one `.Result` with `await` without making the callers async only moves the deadlock. Propagate `async` up the call chain, or leave it and report it.
- **Disposing injected dependencies:** a class must not dispose an `IDisposable` it received through its constructor; the DI container owns its lifetime.
- **Noise in reviews:** do not report style issues that the project's `.editorconfig` or analyzers already enforce.
