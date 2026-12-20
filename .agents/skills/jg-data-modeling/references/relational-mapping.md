# Relational mapping

Process: conceptual and logical UML model → IDEF1X (or physical ER) model with design decisions → generated DDL. Apply one uniform policy and deviate only for good cause (measured performance), documenting the deviation.

## Entity types

- One table per entity type, one column per attribute. Add columns for the existence-based ID, buried FKs and generalization discriminators.
- Fragmentation (vertical or horizontal splits) only for distributed databases.
- Do not elide attribute-less tables: keep the conceptual and physical models in strict correspondence.

## Relationships

| Relationship | Mapping |
| ----- | ----- |
| Many-to-many | Distinct table; PK = both entity PKs; role names in FK names |
| One-to-many | FK buried in the "many" table |
| Optional-to-exactly-one | FK buried in the optional table, with a **unique** constraint |
| Other one-to-one | FK in either table |
| With attributes (any multiplicity) | Distinct table holding the attributes |
| Aggregation / composition | As the underlying relationship; composition implies cascade delete |
| Ordered | Same mapping + sequence column; unique (source FK, sequence) |
| Ternary / n-ary | Restate as binary if possible; otherwise promote to an entity type with uniqueness constraints |

Promote a one-to-many to a distinct table only to isolate dependencies between subject areas.

### Qualified relationships

| After qualification | Mapping | Uniqueness |
| ----- | ----- | ----- |
| One-to-optional (most common) | Bury source FK + qualifier in the "many" table | Unique (source, qualifier) |
| Optional-to-optional | Bury source FK + qualifier | Not unique (e.g., root with null parent); or promote to a table |
| Many-to-optional | Table with PK (source, qualifier) | Related pair not unique |
| Optional-to-many | Bury source FK + qualifier | Unique only with an order sequence |

## Generalization (single inheritance only)

- **Default**: one table for the supertype and one per subtype, sharing the PK value. A **discriminator** column in the supertype is backed by a `check` over the subtype names. Add views to consolidate an entity across levels.
- The DBMS cannot enforce "each supertype row has exactly one subtype row" or the two-way correspondence; enforce it in code.
- Alternatives:
  - **Eliminate attribute-less tables**: irregular.
  - **Push supertype attributes down**: structural redundancy; searches span several tables.
  - **Pull subtype attributes up**: one table, but breaks 3NF and adds many nullable columns.
  - **Generalization table**: useful when merging databases.

## Referential integrity

Declare a FK constraint for every reference, enforced by the DBMS, not by code or triggers. With existence-based IDs, only delete actions matter:

| Case | Delete action |
| ----- | ----- |
| Subtype → supertype | `on delete cascade` (deletes go down, never up: delete subtype-of-subtype rows first, or delete via the top supertype) |
| Buried FK, minimum multiplicity 0 | `set null` or `restrict`, by meaning (facility removed → locations unlinked; document with children → forbid) |
| Buried FK, minimum multiplicity 1 | `restrict` (type still referenced) or `cascade` (secondary parts such as address roles) |
| Relationship table | `cascade` from the incidental side; `restrict` where deletion would lose important data |

If policy forbids cascades, code must propagate supertype deletes to subtypes.

## Constraints

- Prefer declarative constraints over code: `not null` (all PK, candidate key and mandatory columns), unique, FK, `check`.
- `check` constraints cover:
  - discriminator values;
  - enumerations (status, priority, grade...);
  - domains (formats, check digits, `endTime > startTime`).
- **Triggers**:
  - never for referential integrity (orders of magnitude slower and opaque) or general constraints, because cascading triggers become inscrutable;
  - acceptable for propagating data (sync, feeding warehouses) and for keeping derived data consistent.

## Indexes

- PKs and unique keys are indexed by their declarations.
- **Index every FK** not already covered by the leading columns of a PK or unique index, and do it in the initial design. Joins along relationships and generalization levels depend on it.
- Leave further tuning indexes and DBMS-specific features to measured needs.

## JPA mapping

- Generalization default → `@Inheritance(strategy = JOINED)` + `@DiscriminatorColumn`; `SINGLE_TABLE` only for "pull subtype attributes up".
- Existence-based IDs → `@GeneratedValue(strategy = SEQUENCE)` (or `IDENTITY` when the DBMS lacks sequences); candidate keys → `@Table(uniqueConstraints = ...)` or `@NaturalId`.
- Many-to-many with attributes → an explicit association entity, not `@ManyToMany`.
- Index every FK with `@Index` (JPA does not create them), mark `@ManyToOne(fetch = LAZY)`, and use `cascade = REMOVE` only where the delete-action table says cascade.
- Enumerations → `@Enumerated(STRING)` plus a DB `check`; derived data → `@Formula` or a view, not a stored column.

## DDL generation checklist

- Domains with datatype and constraints.
- Nullability: when unsure, allow null.
- Defaults.
- `check` and key constraints inside `create table`.
- FKs with delete actions added via `alter table`, to avoid circular creation order.
- FK indexes.
- Storage settings where relevant.
- No `on update` clauses when IDs are immutable.

## Summary of mapping rules

| Model construct | Relational construct |
| ----- | ----- |
| Entity type | Table |
| Many-to-many, relationship with attributes, qualified many-to-optional | Distinct table |
| One-to-many, one-to-one, other qualified relationships | Buried FK (+ qualifier) |
| Aggregation, composition, ordered | As underlying relationship (+ sequence) |
| Generalization | Supertype and subtype tables sharing the PK |
