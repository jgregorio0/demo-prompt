# {API name} — API design

## 1. Need and context

- **Problem:** {root problem in one sentence}
- **Consumers:** {who, visibility (public/partner/private), client types and constraints}
- **Provider constraints:** {functional limits; technical limits and how they are handled}
- **Standards and guidelines applied:** {organization guidelines, domain standards}

## 2. API goals canvas

| Whos | Whats | Hows | Inputs (source) | Outputs (usage) | Goals |
| :--- | :--- | :--- | :--- | :--- | :--- |
| {role} | {capability} | {step} | {input (source goal or consumer)} | {output (usage)} | {goal} |

**Leaks removed:** {provider-perspective items found and how they were reshaped, or "none"}

## 3. Style and interaction model

{Chosen style and why; async, webhook, streaming or batch goals and their pattern}

## 4. Resources and operations

| Goal | Method and path | Success | Main errors | Scopes |
| :--- | :--- | :--- | :--- | :--- |
| {goal} | {GET /resources} | {200} | {400, 401, 403} | {resource:read} |

## 5. Data and feedback conventions

- **Naming and formats:** {conventions}
- **Representations:** {list vs. detail, expansion}
- **Error model:** {schema and code catalog}
- **Pagination, filtering, sorting:** {parameters, defaults, limits}

## 6. Security

- **Authentication and scopes:** {schemes, scope list and strategy}
- **Sensitive data and goals:** {what is removed, masked, opaque or step-up protected}
- **Decisions for the security team:** {open items}

## 7. Efficiency

{Caching and conditional requests, pagination type, aggregation decisions, layers (BFF) if any}

## 8. Documentation and evolution

- **Versioning:** {strategy}
- **Deprecation policy:** {fields, headers, timelines}
- **Other docs to produce:** {user guide, implementer notes, change log}

## 9. Verification checklist results

| Item | Result | Note |
| :--- | :--- | :--- |
| {checklist item} | {pass / exception} | {justification} |

## 10. Open questions and trade-offs

- {question or trade-off}
