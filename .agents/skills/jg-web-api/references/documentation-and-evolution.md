# Documentation, evolution and review

Use in workflow step 8, and when the user asks for API guidelines or a design review. If the design is hard to document clearly, treat that as a sign the design itself is flawed.

## Reference documentation (inside the OpenAPI spec)

- **Overview:** `info.description` in Markdown stating what the API does; `info.contact` (name, email or URL).
- **Data:** names, types, `required`, constraints (`minLength`, `maxLength`, `pattern`, `format`, `enum`, `minimum`, `maxItems`) and realistic `example`s. Descriptions only when they add information (not `amount: the amount`).
- **Operations:** summary, purpose, inputs, every success and error response, `tags`. Several realistic examples per scenario (e.g. immediate, delayed, recurring). Document the error schema, error codes and affected fields, not only status codes.
- **Security:** schemes and scopes at API level; required scopes per operation.
- **Spec-first over code-generated:** generated specs from annotations are often incomplete and provider-shaped. Write the contract first and automate drift checks against the implementation.

## Other documentation to plan (mention in the design document)

- **User guide:** end-to-end use cases (derived from the goals canvas), onboarding and token acquisition, cross-cutting behaviors (errors, formats, languages, pagination). Link long guides instead of stuffing `info.description`.
- **Implementer notes:** source systems, units and precision (e.g. ISO 4217 decimals), data freshness, mapping of internal errors to public errors, exact authorization checks (e.g. `404` for unauthorized resources). Vendor extensions (`x-implementation`) can hold them; standard renderers ignore them.
- **Change log:** added, modified, deprecated and retired elements per version.

## Evolution and versioning

- **Breaking changes:** removing or renaming fields, operations or enum values the consumer reads; changing types, formats or meaning; adding required inputs or tighter constraints; changing status codes, error codes or default behavior; changing security requirements.
- **Non-breaking:** adding optional inputs, new response fields, new operations. Document that consumers must ignore unknown fields.
- Design for extension: objects instead of bare values where growth is likely, string enums documented as extensible, envelopes for collections (`{ "items": [], ... }`) so metadata can be added.
- Pick one versioning strategy (path `/v1`, header or media type) consistent with the organization; version only on breaking changes.
- **Deprecation:** `deprecated: true` on operations, parameters or properties with the replacement and retirement date; runtime `Deprecation` and `Sunset` (RFC 8594) headers.

## Guidelines (when asked to write API design guidelines)

Layers: reference rules (vocabulary, methods, status codes, headers, error format, pagination), use-case recipes (e.g. "create an element": inputs, `201`, `Location`), process guidance (canvas, checklists), extended guidance (token claims, network constraints, frameworks). Start small, borrow public guidelines, explain the why of each rule, version the guidelines, allow documented exceptions.

## Review stages

1. **Need:** root problem validated; an API is the right solution.
2. **Lint:** documentation completeness, goal flows (every input obtainable), consistency with existing APIs and standards, breaking changes vs. versioning policy. Automate with Spectral or Redocly when available; linting checks form, not substance.
3. **Provider review:** goals trace to needs; correctness, error behavior, extensibility, implementability, performance.
4. **Consumer review:** clarity, minimal inputs, domain naming, short flows, error prevention, realistic performance.
5. **Implementation verification** (recommend to the team): authentication, scopes and resource-level authorization tests; data masking; real status codes, error bodies, required fields and bounds at runtime; tests through gateways, proxies and load balancers.
