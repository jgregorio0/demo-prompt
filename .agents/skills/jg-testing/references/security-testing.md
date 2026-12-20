# Security testing

Build defense in depth and make security a daily habit, from requirements through CI; late fixes and breaches cost disproportionately more.

## 1. Threat modeling per story (STRIDE)

Run short sessions (about 15 minutes per story) with cross-functional roles:

1. Define feature scope, actors and data flows.
2. Identify assets and their sensitivity.
3. Brainstorm attacks with STRIDE: **S**poofing, **T**ampering, **R**epudiation, **I**nformation disclosure, **D**enial of service, **E**levation of privilege.
4. Prioritize by likelihood × impact, proportionate to asset value.
5. Write **abuser stories** and turn them into layered test cases (UI, API, DB, logs).

## 2. Vulnerabilities and what to test

| Vulnerability | Defense to verify |
|---|---|
| Injection (SQL, XSS) | Parameterized queries; strict input validation; output encoding |
| Vulnerable dependencies | Automated scanning and patching |
| Authentication and session flaws | Short-lived tokens, rotation and invalidation on logout; zero-trust verification on every call |
| Unencrypted data and secrets | Encryption in transit and at rest; salted strong hashing; secrets in a vault, never hardcoded or logged |
| Misconfiguration | Least privilege, RBAC, audited admin actions |

Authorization tests: every role against every operation, horizontal access (another user's resource), and that errors reveal nothing about unauthorized resources.

## 3. Security in the pipeline

| Stage | Checks | Example tools |
|---|---|---|
| Pre-commit / IDE | Secret scanning, SAST, SCA | Talisman, Snyk IDE plugin |
| CI build | Dependency scanning (SCA), container image and IaC scanning | OWASP Dependency-Check, Snyk, image scanners |
| Integration / nightly | Functional authorization tests; DAST passive and active scans | OWASP ZAP (baseline/full scans) |
| Manual and runtime | HTTPS/mixed content checks, token and authorization probing, penetration tests for high-risk releases, runtime protection | Browser DevTools, Postman, RASP |
