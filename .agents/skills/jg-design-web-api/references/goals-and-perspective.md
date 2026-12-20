# Goals and the consumer's perspective

Use in workflow step 2, and whenever a goal list or contract seems shaped by the provider.

## API goals canvas

Build it iteratively: primary consumer and happy path first, then other roles (admins, operators, automated clients) and variations. Keep it high level; data schemas and error catalogs come later.

| Whos | Whats | Hows | Inputs (source) | Outputs (usage) | Goals |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Consumer, role or profile | High-level capability | Steps that achieve it | Data needed and where it comes from | Data returned and what it is used for | Concise goal: how + inputs + outputs |

Questions to fill it:

1. **Who** are the users (end users, consumer apps, roles)?
2. **What** can they do?
3. **How** do they do it? Split each "what" into steps so no goal is missed.
4. **Inputs:** what does each step need, and **where does it come from**? An input with no source reveals a missing upstream goal (e.g. a list goal to obtain IDs).
5. **Outputs:** what does each step return, and **how is it used**? An output with no use is noise; a use with no goal reveals a missing downstream goal.
6. **Guardrail:** is all this really the consumer's business?

Phrase goals as consumer outcomes ("update customer address", "heat food at power P for duration D"), not mechanisms ("deactivate address record", "turn magnetron on").

## Provider-perspective leaks (Conway's law)

Check every goal, input and output against these four leaks:

| Leak | Symptom | Consequence | Fix |
| :--- | :--- | :--- | :--- |
| Data model | Goals or fields mirror tables or columns (`readCUSA`, `readCUSB`, cryptic column names) | Several calls to assemble one entity; contract tied to storage | One domain goal that aggregates internally (`get customer information`) |
| Business logic | Consumers drive internal state machines or flags (list, deactivate old, create new) | Broken invariants, data corruption, complex clients | One intent-level goal that enforces invariants and atomicity server-side |
| Software architecture | One user task split by backend service (catalog vs. pricing) | Chatty clients, latency | Compose behind one goal (`search products`) |
| Human organization | Goals mirror departments or hand-offs (`prepare order`, `ship order`) | Irrelevant surface area; contract changes with reorganizations | Stop the contract at the consumer's completion point (`check out cart`) |

## Principles to keep in mind

- Treat private APIs with the same rigor as public ones: they end up used by people who did not build them.
- Hide implementation details and delegate complex calculations and validations to the provider.
- Principles transfer across styles (REST, gRPC, GraphQL); style-specific habits do not replace them.
- Design for security, context (consumers, performance, rate limits) and evolution from the start: fixing a published contract is expensive for every consumer.
- Keep a coherent look and feel across the organization's APIs.

## Canvas checklist

- [ ] All roles are covered, including non-obvious ones.
- [ ] Multi-step journeys have no input/output gaps.
- [ ] Each goal is understandable without knowing internal mechanics.
- [ ] No database names, status-flag mechanics, service splits or department steps appear.
