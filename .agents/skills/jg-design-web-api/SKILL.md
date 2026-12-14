---
name: jg-design-web-api
description: Designs or redesigns web API contracts (REST/HTTP, also gRPC, GraphQL, webhooks or streaming when the context calls for it) from the consumer's perspective, and delivers a design document plus an OpenAPI 3 specification. It covers goal discovery with an API goals canvas, resources and HTTP methods, data and naming, error and success feedback, consistency, pagination and filtering, granularity, security and scopes, sensitive data, network efficiency and caching, async and batch operations, documentation, versioning and deprecation. Use it when the user asks to design, model, define, draft, review the design of, or improve an API, endpoints, resources, an OpenAPI/Swagger spec, an API contract or interface, API style guidelines, or asks "how should this API look". Not for auditing HTTP client code that consumes an API (use jg-audit-http-client-api).
---

# API Contract Designer (consumer-first)

Design web API contracts that hide provider internals, let consumers reach their goals with few, predictable, safe calls, and can evolve without breaking them. The contract is a control panel for consumers, not a window into the implementation: every decision below is checked against "is this really the consumer's business?".

Terminology: a **goal** is what a consumer wants to achieve (from the canvas); an **operation** is the method + path (or RPC, query, event) that implements one goal.

## Workflow

Follow the steps in order. Designing endpoints before the goals are known is the main cause of provider-shaped, chatty APIs. For a change to an existing contract (e.g. adding one operation), follow its existing conventions and run only steps 2, 4–9 for the affected goals.

Infer context from the conversation and the repository first. Ask at most 3 questions, only about what changes the design (consumers, sensitive data, constraints); record every other assumption in the design document's "Open questions and trade-offs".

1. **Challenge the need.** State the root problem in one sentence (ask "why" until it is a business outcome). Confirm an API is the right answer; an event or pub/sub flow may decouple better. Collect the context: consumers (public, partner or private; web, mobile, server, legacy), existing APIs and guidelines in the organization, domain standards, provider constraints. If the repository has API guidelines or existing specs, read them first and follow them over the defaults in this skill.
2. **Discover goals with the API goals canvas.** Read `references/goals-and-perspective.md`. Fill whos → whats → hows → inputs (source) → outputs (usage) → goals, starting with the primary consumer and the happy path, then add roles (admins, operators) and variations. Every input must have a source goal and every output a use; gaps reveal missing goals. Remove anything that leaks the data model, business logic, architecture or org chart.
3. **Choose the style and interaction model.** Read `references/context-and-style.md`. Default to REST over HTTP; justify any other style (gRPC, GraphQL, messaging) from the context, never from habit. Flag goals that need async processing (`202 Accepted`), webhooks, streaming or batch operations.
4. **Model resources and operations.** Map goals to resources and HTTP methods (`GET` read, `POST` create/process, `PUT` replace, `PATCH` partial update, `DELETE` remove). Use plural collections and `/resources/{resourceId}`; nest paths only to express real ownership (avoid more than two levels); keep no session state between calls: each goal declares all its inputs.
5. **Design data and feedback.** Read `references/usability.md`. Apply clear names, standard formats, ready-to-use data, list vs. detail representations, structured error bodies with all errors at once, and accurate `2xx`/`4xx`/`5xx` codes. Keep the same name, type and format for a concept everywhere.
6. **Secure the design.** Read `references/security.md`. Define scopes, decide how each sensitive goal is controlled, minimize and mask sensitive data, use opaque IDs, keep PII and secrets out of URLs, and make errors leak nothing.
7. **Make it network-efficient.** Read `references/efficiency.md`. Add pagination (cursor-based for live feeds), filtering, sorting, `Cache-Control`/`ETag`, and direct entry points only where realistic workloads need them. Push hyper-specific needs to a BFF or experience layer instead of distorting the core API.
8. **Plan documentation and evolution.** Read `references/documentation-and-evolution.md`. Choose the versioning strategy, list breaking-change risks, and write the reference docs inside the spec (descriptions that add value, constraints, examples, errors, scopes per operation).
9. **Write the deliverables** (see "Output format") and run the "Verification checklist". Fix every failed item or record it as a deliberate, justified exception.

When the user asks to review or improve an existing API design, run the same steps against the existing contract (build the canvas from the current operations) and deliver, instead of the files below:

1. **Overall assessment**, including strengths.
2. **Findings** by severity (high, medium, low), each with step, location in the spec, problem, impact on consumers and proposal.
3. **Proposed changes** as a diff of the spec, flagging breaking changes.

Apply the changes or produce the design document only if the user confirms.

## Output format

Deliver two files by default, in the project's docs or API folder (ask only if no sensible location exists):

1. **Design document** named after the API (e.g. `payments-design.md`), following `assets/design-doc-template.md`; replace every `{...}` field of the template.
2. **OpenAPI specification** with the same base name (e.g. `payments.openapi.yaml`), OpenAPI 3.1 unless the project's tooling requires 3.0, with `info` (description and contact), `tags` ordered by user journey, operations ordered by importance, reusable `components` (schemas, error schema, parameters, responses, `securitySchemes`), per-operation `security`, constraints and realistic `examples`.

The only exception: if the chosen style is not REST/HTTP, replace the OpenAPI file with the style's standard description (`.proto`, GraphQL SDL or AsyncAPI) and explain why in the design document.

## Verification checklist

- [ ] Every operation traces back to a canvas goal phrased in consumer terms; no table names, internal flags, service boundaries or department steps leak.
- [ ] Every input of every goal can be obtained from a previous goal or the consumer; every output has a use.
- [ ] Names are clear, unabbreviated and consistent; dates use ISO 8601, currencies ISO 4217, phones E.164, languages RFC 5646.
- [ ] One error schema is used everywhere, with machine-readable `type`/code, `source` and human message, and returns all validation errors at once.
- [ ] Status codes are accurate (`201` with `Location`, `202` for async, `204` without body, `400`/`401`/`403`/`404`/`406`/`409`/`415`/`422`/`429`/`500`).
- [ ] Collections are paginated and filterable with consistent parameters; list and detail representations are sized for their use.
- [ ] Scopes are documented and applied per operation; sensitive data is removed, masked or opaque; no PII or secrets in paths or query strings; errors do not reveal existence of unauthorized resources.
- [ ] Caching and conditional request headers are defined where data allows it; long-running and bulk goals use `202`/`207` patterns deliberately.
- [ ] Objects stay below roughly 20 properties and 3 nesting levels, or the exception is justified.
- [ ] The spec validates (run the project's linter, e.g. Spectral or Redocly, if available) and every operation has examples and error responses.
- [ ] Versioning and deprecation (`deprecated: true`, `Sunset` header) are defined.

## Common mistakes

- **Starting from the database or the code:** produces CRUD-on-tables APIs that force consumers to orchestrate several calls and know internal states. Start from the canvas.
- **Inventing conventions:** custom date formats, ad hoc error bodies or pagination schemes raise the learning cost. Reuse standards and the organization's existing patterns.
- **Overfitting one consumer:** embedding a single screen's needs into the core API ruins reuse; propose a BFF or experience API.
- **Trusting the consumer:** pre-filtered choices or UI hints never replace server-side validation in the target operation.
- **Breaking consumers silently:** renaming, removing or retyping fields, adding required inputs or changing status codes are breaking changes; version them or keep them backward compatible.
- **Copying the reference examples:** the examples in the references (mostly banking) only illustrate principles; derive the design from the user's domain.
