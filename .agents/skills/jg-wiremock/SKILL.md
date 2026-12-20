---
name: jg-wiremock
description: Creates, reviews and runs WireMock mock servers for HTTP APIs, as version-controlled JSON stub mappings (mappings/ and __files/) or as Java/JUnit tests with WireMockServer, @WireMockTest or Spring Boot. Covers request matching, stub priority for overlapping routes, externalized response payloads (bodyFileName), Handlebars response templating, error and edge-case stubs (404, 409, 5xx), delays and faults, stateful scenarios, the admin API, request verification, and running WireMock standalone (JAR) or in Docker. Use it when the user asks to mock, stub or simulate a third-party or backend API, write WireMock stubs or mappings, test an HTTP client against a fake server, reproduce timeouts or error responses, fix a stub that does not match, or set up WireMock in Docker, Testcontainers, CI or a Spring Boot test.
---

# WireMock

Build deterministic, version-controlled fakes of HTTP APIs so clients can be developed and tested without the real backend, and so every behavior the client must handle (success, errors, slowness, faults) is reproducible on demand.

Terminology: a **stub** is one request→response mapping; a **mapping file** is its JSON form under `mappings/`; a **body file** is a payload under `__files/`; the **SUT** is the client code under test.

## Workflow

1. **Gather context.** Inspect the repository: the API contract (OpenAPI spec, client interfaces, DTOs, base URL configuration), the HTTP client in use, the existing test setup and any existing stubs or WireMock dependency. Follow existing conventions over the defaults here. Ask at most 3 questions, only for what changes the result (which endpoints and behaviors to cover, standalone vs in-test usage); record every other assumption explicitly.
2. **Choose the delivery mode** (default first):
   - **JSON mappings** (`mappings/` + `__files/`), run standalone or in Docker: when the mock is shared by frontend, QA, other services or manual testing.
   - **In-test stubs** (Java DSL in JUnit, or JSON mappings loaded from `src/test/resources`): when the mock only serves automated tests of this codebase. Prefer loading the same JSON mappings in tests when both are needed, so there is one source of truth.
3. **List the behaviors to stub** per endpoint before writing anything: happy path, each documented error status (400, 401/403, 404, 409, 422, 429, 5xx), slow responses and network faults the client must survive, and multi-step flows (create then read). Each behavior the client handles needs a stub; otherwise that code path is untested.
4. **Write the stubs** following "Stub rules" and the syntax in [`references/stub-mappings.md`](references/stub-mappings.md) (read it whenever you write or fix a mapping, matcher, template, delay, fault or scenario).
5. **Wire it up and verify.** Read [`references/running-and-testing.md`](references/running-and-testing.md) when you need to run WireMock (JAR, Docker, Testcontainers), configure JUnit or Spring Boot, use the admin API or debug a non-matching stub. Point the SUT's base URL at WireMock through configuration, never by editing production URLs in code. Run the tests or hit the server and confirm every stub matches: no near-miss report in the test output and `GET /__admin/requests/unmatched` returns no requests. Compile generated test code before delivering; integration library signatures (Testcontainers, Spring Boot) vary between versions.
6. **Check** the result against "Common mistakes" and deliver per "Output format".

## Stub rules

- **Match strictly on writes, loosely on reads.** For `POST`/`PUT`/`PATCH` match method, path, `Content-Type` and, where it matters, the body (`equalToJson`, `matchesJsonPath`); a loose matcher lets a malformed request receive a success response and hides client bugs.
- **Prefer `urlPath`/`urlPathPattern` plus `queryParameters`** over `url`/`urlPattern`: `url` matches the query string literally, so parameter order or an extra parameter breaks the match.
- **Set `priority` explicitly whenever stubs overlap** (lower number wins): specific cases (a known ID returning 404, a duplicate returning 409) get a lower number than the generic pattern. Without it, the most recently added stub wins, which depends on load order.
- **Externalize large or reused payloads** to `__files/` with `bodyFileName`; keep small, stub-specific bodies inline with `jsonBody`.
- **Make templating opt-in per stub** (`"transformers": ["response-template"]`) and use it only where the response must echo request data. Global templating makes every body a template, so literal `{{` in payloads breaks and behavior becomes harder to reason about.
- **Return realistic HTTP semantics:** correct status, `Content-Type`, `Location` on `201`, no body on `204`, `Retry-After` on `429`/`503`, and error bodies in the API's real error format (e.g. `application/problem+json`), so the client's error parsing is exercised.
- **Keep stubs deterministic:** fixed data, fixed IDs, fixed delays in automated tests (random delays only for exploratory or resilience runs).
- **One stub per file, named by method and behavior** (`get-book-by-id.json`, `get-book-by-id-not-found.json`), so reviews and diffs map to behaviors.
- **Never record or commit real secrets or personal data** in mappings, body files or recordings; replace them with fakes.

## Output format

Deliver the files directly in the repository:

- JSON mode: `mappings/*.json` and `__files/*` under a dedicated directory (default `src/test/resources/wiremock/` for JVM projects, or a top-level `wiremock/` if the mock is shared), plus the run command.
- In-test mode: the test class(es) and any dependency added to the build file.

Then reply with: the file tree, a table of stubs (method, path, matcher highlights, priority, status, behavior), how to run it, and the assumptions made. If the user only asks for a single stub or a review, deliver just that stub or the findings (problem, impact, fix) instead.

## Common mistakes

- **Stub that never matches:** check the near-miss report before changing the stub; typical causes are listed in `references/running-and-testing.md` §7 (header `equalTo` against a value with charset is the most frequent: use `contains`).
- **Templated numeric field turns into a string:** `"id": "{{request.pathSegments.[3]}}"` inside `jsonBody` yields `"123"`, not `123`. If the type matters, use a templated `body` string instead of `jsonBody`.
- **Wrong path segment index:** `request.pathSegments` is zero-based and counts every segment of the base path (`/api/v1/books/7` → index 3). Recompute when the base path changes.
- **Only happy-path stubs:** the client's error handling, retries and timeouts stay untested. Add error, delay and fault stubs for each behavior the client claims to handle.
- **Tests that do not verify the request:** a stub can respond correctly while the client sends the wrong body or headers. Assert interactions with `verify(...)` for writes and for anything with side effects.
- **State leaking between tests:** reset stubs, request journal and scenarios between tests (`@WireMockTest` does it per test; a shared `WireMockServer` needs `resetAll()`).
- **Fixed port in tests:** collides in parallel or CI runs; use a dynamic port and inject it into the SUT's base URL.
