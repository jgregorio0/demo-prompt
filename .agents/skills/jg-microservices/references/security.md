# Security

## Principles

- **Microservices paradox:** larger attack surface (more network traffic and infrastructure) but finer-grained defense in depth and blast-radius isolation.
- **Least privilege:** minimum permissions for users and services, for the shortest time.
- **Defense in depth:** independent layers (network, zones, containers, application, data).
- **Control types:** preventive (encryption, secrets, authentication), detective (WAF, IDS, logs) and corrective (automated rebuild, backups, response plans).
- **Shift left:** static analysis, dynamic testing (OWASP ZAP) and dependency scanning (Snyk, GitHub code scanning) in CI/CD.

## NIST functions

1. **Identify:** threat modeling from the attacker's perspective; prioritize real risks, do not guard the front door and leave the back one open.
2. **Protect:** secure assets, secrets, communication and storage.
3. **Detect:** monitor anomalies and intrusions (container security tooling, log aggregation).
4. **Respond:** incident response plans, exposure assessment (e.g. GDPR 72-hour notification), blameless culture.
5. **Recover:** restore clean operation quickly through deployment automation and verified data restores.

## Operational fundamentals

- **User credentials:** password managers, long passphrases, MFA for critical access.
- **Secrets lifecycle:** creation, distribution, storage, monitoring and rotation with dedicated tools (HashiCorp Vault, cloud secret managers, Kubernetes secrets).
- **Rotation and scope:** short-lived credentials, automatic revocation on compromise, pre-commit secret scanning (`git-secrets`, `gitleaks`), **unique credentials per service instance**.
- **Patching:** keep every layer updated (OS, runtime, base images, libraries); delegate lower layers to managed services; automate dependency audits.
- **Backups:** restore them periodically to verify them (avoid "Schrödinger's backup"); isolate them in separate accounts/regions and encrypt them.
- **Immutable rebuild:** routinely destroy and rebuild servers/containers from version control to remove persistent threats.

## Implicit trust vs zero trust

| Model | Assumption | Implications |
| --- | --- | --- |
| Implicit trust | Traffic inside the perimeter is safe. | Critical lateral-movement risk once the perimeter is breached. |
| Zero trust | The internal network is already compromised. | Mutual authentication, fine-grained authorization on every call, encryption in transit and at rest. |

Apply zero trust in proportion to the threat model: classify data (public, private, secret) and place services in network zones according to the most sensitive data they handle.

## Data protection

- **In transit:** server identity (TLS), client identity (**mTLS** via mesh or Vault), confidentiality (TLS) and integrity (TLS or HMAC signatures).
- **At rest:** never roll your own crypto; hash and salt passwords (never reversible encryption); **data frugality** (collect and keep only what is needed, anonymize PII early); store keys apart from encrypted data (key vault, HSM); encrypt backups too.

## Authentication and authorization

- **SSO:** centralize human authentication with an identity provider (OpenID Connect / OAuth 2.0 preferred over SAML), typically behind an SSO gateway.
- **Confused deputy:** an intermediary (BFF, web shop) is tricked by an authenticated user into accessing another user's resources downstream. Downstream services must verify on whose behalf they act.
- **Authorization placement:** avoid fine-grained authorization in the gateway (couples teams and breaks independent deployability). Keep coarse roles in the directory and fine-grained rules in each service.
- **JWT:** the gateway exchanges the user session for a short-lived signed JWT with claims (identity, groups); each service validates the signature with the issuer's public key and decides locally. Manage key distribution/rotation, keep tokens small, handle expiry in long async flows.

## Audit signals

- Secrets in repositories, images or plain environment files; shared credentials across services.
- Plain HTTP between services handling private or secret data.
- Gateway-only authorization with downstream services trusting any caller.
- Untested backups stored in the same account as production.
