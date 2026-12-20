# Antipatterns

An antipattern is a recurring flaw with a known correction. Use this file as the audit checklist and as the self-check before delivering a design. Report each hit with evidence and the resolution; only the listed exceptions justify keeping it.

## Universal antipatterns (avoid in every application)

| Antipattern | How to detect | Exceptions | Resolution | Default severity |
| ----- | ----- | ----- | ----- | ----- |
| Symmetric relationship | Self relationship with the same multiplicity and role names on both ends (`relatedTo`, `friendOf`, `synonymOf`) | None | Promote the relationship to an entity type (`ContractRelationship`, `SynonymSet`) | Medium |
| Dead elements | Tables or columns no code reads, tables with zero rows, `_old`/`_bak` names | A few percent, e.g. tables deprecated pending removal | Delete, or isolate in a clearly deprecated area | Low |
| Disguised fields | Names that do not say what is stored | A few user-defined extension fields or comment fields | Declarative, meaningful names; split the field | Medium |
| Artificial hardcoded levels | Several entity types per hierarchy level with nearly the same columns | Prototypes, throwaway scripts, one-off conversions | Consolidate the levels into a tree template; the level becomes an attribute or type | Medium |
| Excessive generalization | Database taxonomy deeper than 4 levels | Formal standards (biology) | Flatten to ≤ 4 levels; consider softcoded values if attributes keep growing | Low |
| Disconnected entity types | Entity types with no relationships, more than ~10% of the model | Up to ~10% (lookup or staging tables) | Find and add the missing relationships (the model is incomplete) | Medium |
| Modeling errors | Conceptual flaw: implementation constructs in a conceptual model (linked lists), wrong direction, wrong multiplicity | None | Understand how it arose and fix the model | High |
| Multiple inheritance | A subtype with two supertypes | Fine in OOP code, not in data models | Move one axis to an attribute, a relationship or a role | Medium |
| Paradigm degradation | Relational DB bent into another paradigm: hidden parent pointers mimicking hierarchical DBs, a spreadsheet stored as one wide table, documents as blobs queried by code | Highly questionable | Rework model and architecture to use relational design | High |

Forms of **disguised fields**:

- user-defined fields (`user1`, `custom3`);
- mislabeled fields, repurposed without renaming (actively misleading, rate High);
- binary or bit-packed fields whose meaning lives in code;
- anonymous repeated fields (`addr1`, `addr2`, `addr3`) forcing parsing and multi-column search;
- overloaded fields holding different kinds of values selected by a switch or format.

**Artificial hardcoded levels vs. hardcoded tree**: a hardcoded tree is legitimate when level types differ meaningfully and the hierarchy is stable (`Book`/`Chapter`). It is an antipattern when levels are near-identical (`IndividualContributor`/`Supervisor`/`Manager`), which causes duplicate data and breaks on promotion or restructuring. Fix: one `Employee` with a self reference and an `employeeType`.

## Non-data-warehouse antipatterns

They simplify reading at the cost of enforced data quality. **Acceptable in data warehouses** (loading programs ensure quality); avoid in operational databases.

| Antipattern | How to detect | Exceptions | Resolution | Default severity |
| ----- | ----- | ----- | ----- | ----- |
| Derived data | Stored values computable from others (`age`, `total`, `count`, cached status) | Critical elements, proven bottlenecks, warehouses | Remove; otherwise document, test for inconsistency, or compute in a view. Store `birthDate`, not `age` | Medium |
| Parallel attributes | Groups of similar columns (`phone1..3`, `q1Sales..q4Sales`, `price_eur`/`price_usd`) | Warehouses (denormalized dimensions) | Factor the group out into its own entity type | Medium |
| Parallel relationships | Three or more similar relationships between the same two entity types (`director`, `producer`, `writer` FKs) | Warehouses | One relationship plus a role/type (e.g., `MovieRole` with a role type) | Medium |
| Combined entity types | One entity type mixing disparate concepts, typically violating 3NF (account with embedded contacts) | I/O staging tables; collapsed snowflake dimensions | Split each concept into its own entity type | Medium |

## Audit procedure

1. Determine the context: operational vs. warehouse, which decides whether the non-data-warehouse list applies.
2. Walk entity types: names, column groups, depth of generalizations, isolated tables, row counts.
3. Walk relationships: self relationships, repeated relationships between the same pair, direction and multiplicity.
4. For each hit record: antipattern, evidence (table/column/file:line), impact, resolution, and whether a listed exception applies.
5. Escalate severity when the flaw already caused inconsistent data or blocks a requested change.
