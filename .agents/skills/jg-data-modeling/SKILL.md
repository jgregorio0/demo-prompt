---
name: jg-data-modeling
description: Designs and audits conceptual, logical and relational data models and ER diagrams with proven data modeling patterns. Selects templates (trees, directed and undirected graphs, item description, homomorphism, star schema), applies archetypes (account, actor/party, address, contract, item, location, role), detects antipatterns (symmetric relationships, disguised fields, hardcoded levels, derived data, parallel attributes), chooses keys and identity, models translation, softcoded values (EAV) and state machines, and maps models to tables, foreign keys, constraints, indexes and JPA entities. Use it when the user asks to design, draw, review, audit, normalize or refactor a data model, ER diagram (ERD), database schema, DDL, Flyway/Liquibase migration or JPA/Hibernate entities; how to model a hierarchy, graph, history over time, metadata or roles; which primary key strategy to use; or to find flaws in a schema. For API contracts use jg-design-web-api.
---

# Data modeling: design and audit

Produce data models whose structure captures the real meaning of the domain, so the database enforces constraints, survives requirement changes and stays easy to query. Reuse proven patterns instead of inventing structure, and name the pattern you apply so reviewers can check it.

## Mode

Decide first whether the request is **design** (create or extend a model) or **audit** (review an existing model, diagram, DDL, ORM entities or migration). If the user gives existing artifacts and asks for changes, audit first and then design the changes.

## Design workflow

1. **Frame the scope.** Infer from the request, the codebase (DDL, migrations, ORM entities, OpenAPI schemas) and the specs: the domain concepts, the questions the data must answer, volatility of requirements, read/write profile (operational vs. data warehouse), history needs and the target DBMS. Ask at most 3 questions, only about what changes the model.
2. **Build the conceptual model first.** List entity types, relationships with multiplicity on both ends, and generalizations. Defer attributes and keys: structure first, then detail. Keep metadata (types, descriptions, definitions) visibly separate from data.
3. **Match patterns.** For every recurring structure, pick a template, archetype or canonical model and justify it with its "use when" condition:
   - hierarchy, network, graph, history over time, data vs. metadata, analytics: read [`references/templates.md`](references/templates.md);
   - common business concepts (account, actor/party, address, asset, contract, customer, document, event, item, location, payment, position, product, role, transaction, vendor...): read [`references/archetypes.md`](references/archetypes.md);
   - multilingual labels, open-ended attributes (EAV), diagrams with semantics, lifecycles and workflows: read [`references/canonical-models.md`](references/canonical-models.md).
4. **Settle identity.** Define candidate keys (intrinsic identity, what users search by) and the primary key strategy (design identity). Read [`references/identity.md`](references/identity.md).
5. **Self-audit the draft.** Run the antipattern checklist in [`references/antipatterns.md`](references/antipatterns.md) on your own model before delivering; a design that ships a known antipattern must say why (documented exception).
6. **Map to relational design** when a physical model, DDL or ORM mapping is in scope: tables, buried foreign keys vs. relationship tables, generalization tables, referential integrity actions, check constraints and foreign key indexes. Read [`references/relational-mapping.md`](references/relational-mapping.md).
7. **Draw it.** Use the notation conventions in [`references/notation.md`](references/notation.md).

## Audit workflow

1. **Collect the evidence.** Read the whole model: diagrams, DDL, migrations, ORM entities, sample data or row counts if available. Reverse engineer intent where it is implicit (names, comments, queries in code).
2. **Classify the context**: operational (OLTP) or data warehouse (star schema). Several antipatterns are acceptable only in warehouses, so the verdict depends on it.
3. **Check, in this order:**
   1. Antipatterns (universal, then non-data-warehouse): [`references/antipatterns.md`](references/antipatterns.md).
   2. Pattern misuse: a hierarchy or graph modeled with the wrong template, data mixed with metadata, missing history. [`references/templates.md`](references/templates.md).
   3. Archetype and canonical-model misuse: duplicated party data across role tables, per-language columns, EAV where structure is certain. [`references/archetypes.md`](references/archetypes.md), [`references/canonical-models.md`](references/canonical-models.md).
   4. Normalization: repeating groups (1NF), partial dependencies on a composite key (2NF), transitive dependencies (3NF), judged against the OLTP/warehouse context.
   5. Identity: missing candidate keys, value-based or propagated primary keys, missing uniqueness. [`references/identity.md`](references/identity.md).
   6. Relational mapping (and JPA mapping when entities are in scope): missing referential integrity, wrong delete actions, triggers used for integrity, unindexed foreign keys, generalization without discriminator check. [`references/relational-mapping.md`](references/relational-mapping.md).
4. **Rate each finding** by severity and give the fix as a model change, not only a description.

## Output format

**Design:** deliver, in this order:

1. **Assumptions and scope** (bullets, including OLTP vs. warehouse and history needs).
2. **Diagram** as a Mermaid `erDiagram` (or the notation the project already uses), metadata and data entities grouped and labeled.
3. **Entity catalog**: one table with entity type, meaning, primary key, candidate keys, key attributes.
4. **Relationships**: one table with both ends, multiplicity, mapping (buried FK or table) and delete action.
5. **Patterns applied**: pattern name → where → why (its "use when" condition).
6. **Constraints the schema cannot express** that application code must enforce (no cycles, one parent at a time, generalization partition...).
7. **DDL** only when a physical design was requested.

**Audit:** deliver a short overall assessment (with strengths), then a findings table ordered by severity:

| # | Severity | Finding (antipattern / rule) | Evidence (table, column, file:line) | Impact | Fix |

Severity: **High** (data corruption or loss of integrity possible, modeling error), **Medium** (brittleness, redundancy, wrong pattern), **Low** (naming, documentation, minor dead elements). Close with the proposed model changes (diagram or DDL diff). Apply changes only if the user confirms.

## Common mistakes

- **Jumping to tables and columns.** Attributes and keys chosen before the structure is right lock in the wrong shape; model entities and relationships first.
- **Modeling a self relationship directly** (`friendOf`, `relatedContract`). Symmetric relationships force double storage or ambiguous ordering; promote the relationship to an entity type.
- **One table per hierarchy level** (`Region`/`District`/`Branch` with identical columns). Use a tree template; levels become data, not schema.
- **Ignoring time.** If past, present or future versions matter, choose a "changing over time" template (tree, graph or plain entity) up front; retrofitting history is a schema rewrite.
- **Mixing data and metadata in one entity type.** Separate `ItemDescription` (types, catalog, definitions) from `Item` (occurrences); they differ in volatility, volume and authorization.
- **Using a natural key as primary key.** Keep natural keys as unique (candidate) keys and use existence-based IDs as primary keys; natural keys change, propagate into every foreign key and grow long. Only exception: mnemonic codes for small, stable lookup tables.
- **Trusting the schema to enforce everything.** Trees and graphs cannot prevent cycles, and relational generalization cannot enforce "exactly one subtype"; list these constraints explicitly for application code.
- **Flagging warehouse denormalization as a defect.** Derived data, parallel attributes and combined entity types are legitimate in star schemas; judge them against the context.
- **Softcoding by default.** EAV/softcoded values pay off only for genuinely uncertain structure; hardcode certain, indexed and system attributes.
