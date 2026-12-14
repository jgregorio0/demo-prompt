# Stub mappings reference

JSON stub syntax and a complete worked example. The examples use a Book API at `/api/v1/books`; adapt paths, fields and error formats to the API being mocked.

## Contents

1. Directory layout
2. Request matching
3. Responses and body files
4. Priority for overlapping routes
5. Response templating
6. Error, delay and fault stubs
7. Stateful scenarios
8. Worked example: Book API

## 1. Directory layout

```text
wiremock/                 # root passed to --root-dir, or src/test/resources/wiremock
├── mappings/             # one stub per JSON file (a file may also hold {"mappings": [...]})
│   ├── get-books.json
│   ├── get-book-by-id.json
│   ├── get-book-by-id-not-found.json
│   ├── create-book.json
│   └── delete-book.json
└── __files/              # payloads referenced by bodyFileName (path relative to __files/)
    └── books-list.json
```

## 2. Request matching

| Need | Use |
|---|---|
| Exact path, any query | `"urlPath": "/api/v1/books"` |
| Path regex (whole path must match) | `"urlPathPattern": "/api/v1/books/([0-9]+)"` |
| Path with named variables (WireMock 3) | `"urlPathTemplate": "/api/v1/books/{id}"` + `"pathParameters": {"id": {"matches": "[0-9]+"}}` |
| Exact path and query string | `"url"` (avoid: query order and extra params break it) |
| Query parameter | `"queryParameters": {"page": {"equalTo": "2"}}` |
| Header | `"headers": {"Content-Type": {"contains": "application/json"}}` |
| Header absent | `"headers": {"Authorization": {"absent": true}}` |
| JSON body, semantically equal | `"bodyPatterns": [{"equalToJson": {"title": "Clean Code"}, "ignoreExtraElements": true}]` |
| JSON body field | `"bodyPatterns": [{"matchesJsonPath": "$.isbn"}]` or `{"matchesJsonPath": {"expression": "$.title", "equalTo": "Clean Code"}}` |

Other string matchers: `equalTo`, `contains`, `matches` (regex), `doesNotMatch`, `caseInsensitive: true`, `and` / `or`.

## 3. Responses and body files

- `jsonBody`: inline JSON object; `body`: inline string; `bodyFileName`: file under `__files/`.
- Always set `Content-Type` explicitly; WireMock does not infer it.
- `201` responses carry `Location`; `204` responses carry no body.

## 4. Priority for overlapping routes

Lower number = matched first (1 is highest). Unset priority defaults to 5; ties are resolved by most recently added stub.

| Stub | Priority |
|---|---|
| Specific case: `GET /api/v1/books/999` → 404 | 1 |
| Generic pattern: `GET /api/v1/books/([0-9]+)` → 200 | 5 |
| Catch-all fallback (e.g. any unmatched path → 404 problem JSON) | 10 |

## 5. Response templating

Enable per stub with `"transformers": ["response-template"]` (standalone WireMock 2 also needs `--local-response-templating`). Use templating only to echo request data.

Useful helpers:

| Expression | Value |
|---|---|
| `{{request.pathSegments.[3]}}` | 4th path segment (zero-based) |
| `{{request.path.id}}` | named path variable (with `urlPathTemplate`) |
| `{{request.query.page}}` | query parameter |
| `{{request.headers.X-Request-Id}}` | header value |
| `{{jsonPath request.body '$.title'}}` | field from the request JSON body |
| `{{randomValue type='UUID'}}` | random UUID (avoid in deterministic tests) |
| `{{now format='yyyy-MM-dd'}}` | current date |

To keep a templated number numeric, template a string `body` instead of `jsonBody`:

```json
"body": "{ \"id\": {{request.pathSegments.[3]}}, \"title\": \"Mocked Book\" }"
```

## 6. Error, delay and fault stubs

Not found for a known ID, `mappings/get-book-by-id-not-found.json` (higher priority than the generic stub):

```json
{
  "priority": 1,
  "request": { "method": "GET", "urlPath": "/api/v1/books/999" },
  "response": {
    "status": 404,
    "headers": { "Content-Type": "application/problem+json" },
    "jsonBody": { "type": "about:blank", "title": "Not Found", "status": 404, "detail": "Book 999 not found" }
  }
}
```

Conflict on a duplicate field:

```json
{
  "priority": 1,
  "request": {
    "method": "POST",
    "urlPath": "/api/v1/books",
    "headers": { "Content-Type": { "contains": "application/json" } },
    "bodyPatterns": [ { "matchesJsonPath": { "expression": "$.isbn", "equalTo": "978-0132350884" } } ]
  },
  "response": {
    "status": 409,
    "headers": { "Content-Type": "application/problem+json" },
    "jsonBody": { "title": "Conflict", "status": 409, "detail": "ISBN already exists" }
  }
}
```

Rate limiting: `"status": 429` with `"headers": {"Retry-After": "2"}`.

Delays (in `response`):

- Fixed: `"fixedDelayMilliseconds": 3000` (use a value above the client's read timeout to test timeouts).
- Log-normal: `"delayDistribution": {"type": "lognormal", "median": 200, "sigma": 0.4}`.
- Uniform: `"delayDistribution": {"type": "uniform", "lower": 100, "upper": 500}`.
- Dribbled body: `"chunkedDribbleDelay": {"numberOfChunks": 5, "totalDuration": 2000}`.

Network faults (in `response`, replaces status/body): `"fault": "CONNECTION_RESET_BY_PEER"`, `"EMPTY_RESPONSE"`, `"MALFORMED_RESPONSE_CHUNK"` or `"RANDOM_DATA_THEN_CLOSE"`.

## 7. Stateful scenarios

Use scenarios for multi-step flows (create then read, retry then succeed). Every scenario starts in state `Started`.

```json
{
  "mappings": [
    {
      "scenarioName": "create-then-get",
      "requiredScenarioState": "Started",
      "request": { "method": "GET", "urlPath": "/api/v1/books/101" },
      "response": { "status": 404 }
    },
    {
      "scenarioName": "create-then-get",
      "requiredScenarioState": "Started",
      "newScenarioState": "Created",
      "request": { "method": "POST", "urlPath": "/api/v1/books" },
      "response": { "status": 201, "headers": { "Location": "/api/v1/books/101" } }
    },
    {
      "scenarioName": "create-then-get",
      "requiredScenarioState": "Created",
      "request": { "method": "GET", "urlPath": "/api/v1/books/101" },
      "response": {
        "status": 200,
        "headers": { "Content-Type": "application/json" },
        "jsonBody": { "id": 101, "title": "New Book" }
      }
    }
  ]
}
```

The same pattern tests retries: first call → `503` and move to state `Recovered`; call in `Recovered` → `200`. Reset scenarios between tests (`POST /__admin/scenarios/reset`).

## 8. Worked example: Book API

`mappings/get-books.json` (generic list, externalized payload):

```json
{
  "priority": 5,
  "request": { "method": "GET", "urlPath": "/api/v1/books" },
  "response": {
    "status": 200,
    "headers": { "Content-Type": "application/json" },
    "bodyFileName": "books-list.json"
  }
}
```

`mappings/get-book-by-id.json` (templated, echoes the ID as a number, so it uses `body` instead of `jsonBody`):

```json
{
  "priority": 5,
  "request": { "method": "GET", "urlPathPattern": "/api/v1/books/([0-9]+)" },
  "response": {
    "status": 200,
    "headers": { "Content-Type": "application/json" },
    "transformers": ["response-template"],
    "body": "{ \"id\": {{request.pathSegments.[3]}}, \"title\": \"Mocked Book {{request.pathSegments.[3]}}\", \"author\": \"Jane Doe\", \"isbn\": \"978-0000000000\", \"available\": true }"
  }
}
```

`mappings/create-book.json` (strict write matcher, `201` with `Location`):

```json
{
  "request": {
    "method": "POST",
    "urlPath": "/api/v1/books",
    "headers": { "Content-Type": { "contains": "application/json" } },
    "bodyPatterns": [ { "matchesJsonPath": "$.title" }, { "matchesJsonPath": "$.isbn" } ]
  },
  "response": {
    "status": 201,
    "headers": { "Content-Type": "application/json", "Location": "/api/v1/books/101" },
    "jsonBody": { "id": 101, "status": "CREATED" }
  }
}
```

`mappings/delete-book.json`:

```json
{
  "request": { "method": "DELETE", "urlPathPattern": "/api/v1/books/[0-9]+" },
  "response": { "status": 204 }
}
```

`__files/books-list.json`:

```json
{
  "items": [
    { "id": 1, "title": "Clean Code", "author": "Robert C. Martin", "available": true },
    { "id": 2, "title": "Designing Data-Intensive Applications", "author": "Martin Kleppmann", "available": false }
  ],
  "total": 2
}
```
