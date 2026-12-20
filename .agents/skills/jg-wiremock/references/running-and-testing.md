# Running WireMock and testing against it

Check the WireMock version already used in the project before adding dependencies; the coordinates below are for WireMock 3.x (package names stay `com.github.tomakehurst.wiremock`).

## Contents

1. Standalone JAR
2. Docker and Docker Compose
3. Testcontainers
4. JUnit 5
5. Spring Boot
6. Admin API
7. Debugging a stub that does not match

## 1. Standalone JAR

Run from the directory that contains `mappings/` and `__files/` (or pass `--root-dir`):

```bash
java -jar wiremock-standalone-3.13.0.jar --port 8080 --root-dir wiremock --verbose
```

Useful flags: `--https-port 8443`, `--global-response-templating` (only if every stub needs templating), `--disable-banner`, `--record-mappings` / `--proxy-all https://api.example.com` (recording; scrub secrets before committing).

## 2. Docker and Docker Compose

Pin the image version instead of `latest`.

```bash
docker run --rm -p 8080:8080 \
  -v "$(pwd)/wiremock/mappings:/home/wiremock/mappings" \
  -v "$(pwd)/wiremock/__files:/home/wiremock/__files" \
  wiremock/wiremock:3.13.0 --verbose
```

```yaml
services:
  wiremock:
    image: wiremock/wiremock:3.13.0
    ports: ["8080:8080"]
    volumes:
      - ./wiremock/mappings:/home/wiremock/mappings
      - ./wiremock/__files:/home/wiremock/__files
    command: ["--verbose"]
```

Health check: `GET /__admin/health` (WireMock 3).

## 3. Testcontainers

Dependency: `org.wiremock.integrations.testcontainers:wiremock-testcontainers-module` (test scope).

```java
@Container
static WireMockContainer wiremock = new WireMockContainer("wiremock/wiremock:3.13.0")
        .withMappingFromResource("books", "wiremock/mappings/get-books.json")
        .withFileFromResource("books-list.json", "wiremock/__files/books-list.json");

// base URL for the SUT: wiremock.getBaseUrl()
```

Use it when the mock must run exactly as in Docker (same image as shared environments), or from non-JVM test suites.

## 4. JUnit 5

Dependency: `org.wiremock:wiremock` (test scope; use `wiremock-standalone` if dependency conflicts appear, e.g. Jetty or Jackson).

Declarative, dynamic port, reset per test:

```java
@WireMockTest
class BookClientTest {

    @Test
    void returnsBook(WireMockRuntimeInfo wm) {
        stubFor(get(urlPathEqualTo("/api/v1/books/1"))
                .willReturn(okJson("""
                        {"id": 1, "title": "Clean Code"}
                        """)));

        var client = new BookClient(wm.getHttpBaseUrl());
        var book = client.findById(1);

        assertThat(book.title()).isEqualTo("Clean Code");
        verify(getRequestedFor(urlPathEqualTo("/api/v1/books/1"))
                .withHeader("Accept", containing("application/json")));
    }
}
```

Programmatic, needed to load JSON mappings from the classpath or set options:

```java
@RegisterExtension
static WireMockExtension wm = WireMockExtension.newInstance()
        .options(wireMockConfig().dynamicPort().usingFilesUnderClasspath("wiremock"))
        .build();
// base URL: wm.baseUrl()
```

Java DSL equivalents of the JSON rules: `.atPriority(1)`, `.withHeader("Content-Type", containing("application/json"))`, `.withRequestBody(matchingJsonPath("$.isbn"))`, `.withFixedDelay(3000)`, `.withFault(Fault.CONNECTION_RESET_BY_PEER)`, `.inScenario("x").whenScenarioStateIs(STARTED).willSetStateTo("y")`, `.withTransformers("response-template")`.

Verification: `verify(1, postRequestedFor(urlPathEqualTo("/api/v1/books")).withRequestBody(equalToJson("{\"title\": \"Clean Code\"}", true, true)))`, `verify(0, ...)` for calls that must not happen (e.g. no retry on 4xx), `findAll(...)` to inspect requests.

## 5. Spring Boot

Dependency: `org.wiremock.integrations:wiremock-spring-boot` (test scope).

```java
@SpringBootTest
@EnableWireMock(@ConfigureWireMock(
        baseUrlProperties = "clients.books.base-url",   // property the HTTP client reads
        filesUnderClasspath = "wiremock"))
class BookClientIT {

    @Test
    void createsBook() {
        // stubFor(...) and verify(...) work against the injected server
    }
}
```

Without that library: start a `WireMockExtension` and register its URL with `@DynamicPropertySource`. Either way, the client must read its base URL from configuration.

## 6. Admin API

| Action | Request |
|---|---|
| List stubs | `GET /__admin/mappings` |
| Add stub | `POST /__admin/mappings` (body: one mapping) |
| Reload mapping files | `POST /__admin/mappings/reset` |
| Requests received | `GET /__admin/requests` |
| Unmatched requests | `GET /__admin/requests/unmatched` |
| Closest stubs for unmatched requests | `GET /__admin/requests/unmatched/near-misses` |
| Reset scenarios | `POST /__admin/scenarios/reset` |
| Reset everything | `POST /__admin/reset` |

## 7. Debugging a stub that does not match

1. Read the near-miss report (logged by WireMock as a diff in tests, or `GET /__admin/requests/unmatched/near-misses`); it shows which matcher failed.
2. Check the usual causes: `url` vs `urlPath` with a query string, trailing slash, header value with charset against `equalTo`, body field order or extra fields (`ignoreExtraElements`), priority overlap with another stub, a scenario in the wrong state.
3. Confirm the mapping was loaded: `GET /__admin/mappings` (an invalid JSON file is skipped with an error in the log).
4. Confirm the SUT calls WireMock at all: wrong base URL or port shows as zero entries in `GET /__admin/requests`.
