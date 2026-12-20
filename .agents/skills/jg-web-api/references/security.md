# Security by design

Use in workflow step 6. Security is part of the contract: minimize the attack surface (least privilege) for public, partner and private APIs alike. Validate scopes, sensitive data rules, error leakage and logging assumptions with security and legal teams; do not pick OAuth flows or cryptography yourself, mark them as decisions for security experts.

## Access control model

Consumers are registered and get scopes; tokens carry consumer ID, end-user ID, roles and granted scopes. The resource server validates the token, checks scope against the goal, and filters by end user. This hidden context changes behavior on identical paths (`GET /accounts` returns different data per user), so document it.

## Scopes

| Strategy | Pros | Risks | Best fit |
| :--- | :--- | :--- | :--- |
| Per goal | Maximum precision | Configuration burden | Internal or restricted tooling |
| `{concept}:{action}` (CRUD) | Familiar, reusable | CRUD verbs blur critical actions (`transfer:update` vs. approving an unusual transfer) | Developer-facing contracts |
| Coarse, outcome-based | Easy consent screens | Over-privileging | End-user consent, third-party apps |
| Role-based (`*:admin`) | Convenient | Undue access if misassigned | Privileged contexts only |

- Tags (navigation) are not scopes (access).
- A goal may belong to several scopes (`beneficiary:read`, `beneficiary:manage`); offer different scope views to different audiences.
- Describe scopes in `components.securitySchemes` and reference them in each operation's `security`.

## Delegation and attribution

When a user can act for others (advisor on a joint account), make the subject explicit in the contract (`POST /customers/{customerId}/transfers`) rather than inferring it from the token. Use the goals canvas whos and inputs to surface authorization rules early.

## Sensitive data

1. Identify it, including regulatory rules (PCI DSS, HIPAA, GDPR).
2. Adapt representations before encrypting:
   - **Remove** fields not needed.
   - **Replace or truncate** (last four digits of a card number; a `vip` flag instead of revenue figures).
   - **Opaque IDs** instead of sequential or meaningful keys (prevents enumeration).
   - **Aggregate or generalize** into non-sensitive summaries.
   - **Encrypt** only when raw values are required and TLS is not enough.

## Sensitive goals

- Omit high-impact goals that are not required.
- Control the rest with: a dedicated goal + dedicated scope; an existing goal modulated by scope; modulated by end-user permissions; or scope + permission combined.
- Prefer a dedicated goal when representations diverge sharply or step-up authentication (MFA) is needed.

## Secure error feedback

| Case | Status |
| :--- | :--- |
| Missing or invalid credentials | `401` |
| Missing scope | `403` |
| Resource exists but the user may not see it | `404` (preferred, avoids existence leaks) or `403` |
| Malformed or missing parameter | `400` |
| Business rule violation | `400`, `403` or `422` per convention |
| Unexpected failure | `500` with an opaque correlation ID; no stack traces, versions or internal names |

Never echo PII or secrets in error messages.

## Transport and architecture leaks

- Proxies, gateways and monitoring log methods, paths and query strings: no PII, tokens or secrets in URIs. Use headers (`Authorization`) or the body; for searches by sensitive criteria use `POST /resources/search` with a body.
- Bound inputs (lengths, ranges, `maxItems`) to limit abuse.
- Webhook payloads carry IDs, not sensitive data; sign them (HMAC with timestamp, or mutual TLS).

## Checklist

- [ ] Only necessary goals and fields are exposed.
- [ ] Scopes are documented, unambiguous for critical actions and applied per operation.
- [ ] Delegated workflows carry explicit subject context.
- [ ] Sensitive values are removed, masked, aggregated or opaque.
- [ ] High-risk actions have dedicated goals or step-up requirements.
- [ ] Errors leak no existence, PII or internals.
- [ ] No sensitive data in paths or query strings.
