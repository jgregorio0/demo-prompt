# Usability: straightforward, predictable, concise

Use in workflow step 5 (data and feedback) and when organizing or sizing the API.

## 1. Straightforward representations

- **Names:** clear words, no cryptic abbreviations or code names (`POST /transfers`, not `/trf`; `source`/`destination`, not `src`/`dst`). Widely known shorthands (`min`, `max`) are fine. No technical affixes (`bln`, `dto`, `sz`, `m_`). Drop words the type or context already conveys (`bankAccountOverdraftProtectionFeatureActiveBln` → `overdraftProtection`).
- **Types and formats:** data is a UI for developers who read samples and debug.
  - ISO 8601 strings, not UNIX timestamps; date only (`2015-02-07`) when time is irrelevant, to avoid time zone bugs.
  - Explicit string enums (`"checking"`, `"weekly"`), not numeric codes.
  - Strings for identifiers that may have leading zeros or formatting.
- **Ready-to-use data:** return precalculated values the consumer would otherwise compute (`safeToSpend`, `currency`). If a legacy code must stay, add a human-readable companion (`typeName`). Meaningful identifiers in paths are fine when unique and not sensitive.

## 2. Straightforward interactions

- **Inputs:** easy to supply (an occurrence count instead of computing an end date), human-friendly formats, and no field the server can infer unambiguously.
- **Error categories per goal:**
  1. Malformed request (missing field, wrong type or format) → `400`.
  2. Functional error (valid request rejected by a business rule) → `400`, `403`, `409` or `422` according to the organization's convention.
  3. Server error → a single generic `500`; no internals.
- **Error body:** one schema everywhere, for humans and machines. Prefer RFC 9457 Problem Details (`application/problem+json`) unless the organization has its own format; extend it with an `errors` array:

  ```json
  {
    "type": "https://api.example.com/problems/validation",
    "title": "Invalid request",
    "status": 400,
    "errors": [
      { "source": "amount", "type": "AMOUNT_OVER_SAFE", "message": "Amount exceeds safe to spend" },
      { "source": "date", "type": "BAD_FORMAT", "message": "Expected ISO 8601 date (YYYY-MM-DD)" }
    ]
  }
  ```

  Return **all** errors at once, categorized (`MISSING_MANDATORY_PROPERTY`, `BAD_FORMAT_OR_TYPE`, `BUSINESS_RULE`) and sorted by severity; reuse generic codes across operations.
- **Success feedback:** `200` read/update, `201` synchronous creation with `Location`, `202` accepted for async/scheduled processing, `204` no body. Return the resource with server-computed fields and the IDs or links needed for the next step (e.g. the ID to cancel a delayed transfer).

## 3. Straightforward flows

- Chain goals so each output feeds the next input.
- **Prevent errors:** expose eligibility or discovery data (allowed sources, maximum amount) by enriching responses or adding a dedicated goal. Server-side validation in the target operation stays mandatory.
- **Aggregate goals** only when it removes friction or prevents invalid combinations, and watch payload size.
- **Stateless:** never carry parameters across calls in a server session.

## 4. Consistency (predictability)

Levels: within the API, across the organization, with the domain, with the rest of the world. Consistency never justifies hurting usability; document deliberate exceptions.

- Same name, type and format for the same concept in paths, inputs, outputs and summaries (`accountNumber`, `sourceAccountNumber`).
- Uniform affixes (`*Date` for every date), collection naming (plural), URL depth and envelope shape (do not wrap most lists in `{ "items": [] }` and return one as a bare array).
- Uniform operation verbs, parameter names and ranges (`fromDate`/`toDate`), status code usage and error codes; reuse established multi-step patterns (e.g. `control <action>` then `do <action>`) for similar sensitive operations.
- Standards: ISO 8601 (dates), ISO 4217 (currencies), E.164 (phones), RFC 5646 (languages such as `en-US`), RFC 9110 (HTTP semantics, e.g. `DELETE` to cancel, `410 Gone`), RFC 8288 (link relations). Copy proven URL, pagination and filtering conventions.

## 5. Adaptability and discoverability

- **Content negotiation:** `Accept`/`Content-Type` with a sensible default; `406` when the requested type cannot be produced, `415` when the sent type cannot be parsed. Offer a query parameter (`?format=csv`) only for clients that cannot set headers.
- **i18n/l10n:** `Accept-Language` in, `Content-Language` out; localized messages next to stable codes. If deferred, keep the design ready to add it without breaking changes.
- **Pagination, filtering, sorting:** optional parameters with defaults (`pageSize`), query filters (`?category=restaurant`), explicit sort (`?sort=-amount,+date`); they must combine cleanly; choose cursor or offset pagination in step 7 (efficiency).
- **Metadata and hypermedia:** return paging metadata and available actions (e.g. `cancel` only when allowed); links (`self`, `next`, `last`) in a known format (HAL, Siren, JSON:API) when they add value. `OPTIONS` + `Allow` and the `Link` header only if documented for non-HTTP experts.

## 6. Organization and sizing (concise)

- **Organize data:** group related fields (common prefix or sub-object `overdraftProtection: { active, limit }`), most important first. An optional object with required inner fields can express conditional requirements.
- **Organize feedback:** rely on status code classes; categorize and sort errors.
- **Organize goals:** group by functionality with OpenAPI `tags` ordered by user journey; list before detail; same method order across resources. Add path prefixes only if they clarify.
- **Data granularity:** separate list and detail representations. Beyond roughly 20 properties, challenge each field; keep nesting at 3 levels or fewer.
- **Goal granularity:** no do-it-all operations. Move unbounded sub-collections to their own paginated resource (`/accounts/{id}/transactions`); keep updates with distinct lifecycles separate. Read and write granularity may differ.
- **API granularity:** split into several APIs when goal clusters have distinct audiences or lifecycles; decide it during goal discovery.
