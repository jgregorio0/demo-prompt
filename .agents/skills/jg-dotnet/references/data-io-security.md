# Data access, I/O, serialization, security and HTTP

## ADO.NET

- Never share one `SqlConnection` (for example through a singleton). Create it per unit of work inside `using`, open it as late as possible and dispose it as early as possible; connection pooling makes this cheap.
- Read connection strings from configuration (`ConfigurationManager.ConnectionStrings["Name"]`, never the obsolete `ConfigurationSettings`). Never hard-code them.
- Always use parameters; never concatenate input into SQL. Concatenated input is a high-severity finding.
- Avoid `Parameters.AddWithValue()`. Declare the `SqlDbType` and `Size` (`-1` for `MAX`) so SQL Server avoids implicit conversions (which can disable indexes) and reuses cached execution plans:

  ```csharp
  cmd.Parameters.Add("@email", SqlDbType.NVarChar, 256).Value = email;
  cmd.Parameters.Add("@createdAt", SqlDbType.DateTime2).Value = (object)createdAt ?? DBNull.Value;
  ```

- Pass `DBNull.Value` for SQL `NULL`, and native .NET types (`DateTime`, `decimal`) instead of formatted strings.
- For vendor-agnostic code use `DbProviderFactories` and the `IDbConnection` / `IDbCommand` / `IDataReader` interfaces.

## File system

- `File.Exists` followed by `File.Delete` / `File.Move` is a race: another process can change the file in between. Call the operation directly, catch `IOException` and `UnauthorizedAccessException`, and retry briefly on transient locks.
- Do not load large files with `File.ReadAllText` / `ReadAllLines`. Stream with `File.ReadLines` or `StreamReader` / `StreamWriter`.
- Use `Directory.EnumerateFiles` instead of `Directory.GetFiles` to stream paths as they are found instead of building the whole array first.

## Serialization

- Newtonsoft.Json: use `CamelCasePropertyNamesContractResolver` for camelCase JSON; set `NullValueHandling.Ignore` to shrink payloads and `ReferenceLoopHandling.Ignore` to avoid failures on cyclic object graphs. Create the settings once and reuse them.
- `XmlSerializer`: creating serializers dynamically with extra types (`new XmlSerializer(type, knownTypes)`) has a high initialization cost and generates assemblies that are never unloaded, which leaks memory. Create them with `XmlSerializer.FromTypes(Type[])` and cache them in a `ConcurrentDictionary<Type, Lazy<XmlSerializer>>`.

## Cryptography

- Symmetric encryption: `Aes.Create()` with a 256-bit key, and a random IV per message and a random salt per password from a cryptographic RNG (`RNGCryptoServiceProvider`). Store the IV alongside the ciphertext.
- Never use `CipherMode.ECB`: identical plaintext blocks produce identical ciphertext blocks and leak data patterns.
- Derive keys from passwords with `Rfc2898DeriveBytes` (PBKDF2), never the legacy `PasswordDeriveBytes` (PBKDF1).
- Zero sensitive byte arrays (passwords, keys, salts) with `Array.Clear` immediately after use.

## HTTP

- Use `System.Net.Http.HttpClient` instead of `WebClient` / `HttpWebRequest`, with the async methods (`GetAsync`, `SendAsync`, `GetStreamAsync`).
- Reuse `HttpClient` instances; creating one per request exhausts sockets under load.
- Call `response.EnsureSuccessStatusCode()` before reading the content, so an error page is not parsed as data.
