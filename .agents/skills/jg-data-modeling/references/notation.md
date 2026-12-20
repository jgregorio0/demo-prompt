# Notation

Use UML class diagrams for conceptual and logical models (abstraction), IDEF1X or a physical ER diagram for database design (tables, keys), and Mermaid `erDiagram` as the default text format in deliverables. If the project already uses a notation, keep it.

## UML class model (conceptual)

| Construct | Notation |
| ----- | ----- |
| Entity type | Box with the name in bold; attributes in the second compartment |
| Entity type icon | Name-only box referencing a type defined elsewhere |
| Attribute multiplicity | `serialNumber [0..1]` (nullable, single-valued) |
| Derived attribute | `/grossProfit` |
| Relationship | Line; each end has a name (role) and a multiplicity: `1`, `0..1`, `*`, `1..*` |
| Constraint | `{curly braces}`, e.g. `{no cycles}`, `{ordered}`, `{unique}` |
| Relationship entity type | Box attached to the line by a dotted line (has attributes) |
| Qualifier | Small box at the source end; source + qualifier → target |
| Composition | Filled diamond on the whole; parts belong to one whole and share its lifetime |
| Generalization | Hollow triangle pointing to the supertype |

## IDEF1X (database design)

| Construct | Notation |
| ----- | ----- |
| Independent entity type | Square-corner box; PK above the line, other attributes below |
| Dependent entity type | Rounded box; PK includes FKs |
| Alternate key | `AKn.m` after each attribute (key n, position m) |
| Foreign key | `(FK)` suffix |
| Identifying relationship | Solid line (FK part of the child PK) |
| Non-identifying relationship | Dashed line (FK below the line) |
| Multiplicity | Ball = many (0..*), diamond = 0..1, nothing = exactly one |
| Generalization | Circle with a double underline = exhaustive (single line = not exhaustive); discriminator next to it |

Use **multiplicity** for the constraint on a collection size and **cardinality** for the actual count; much IDEF1X literature conflates them.

## Mermaid `erDiagram` conventions

```mermaid
erDiagram
    ACCOUNT_TYPE ||..o{ ACCOUNT : classifies
    ACTOR ||..o{ ACCOUNT : owns
    ACCOUNT ||..o{ ACCOUNT_ENTRY : records
    ACCOUNT {
        bigint account_id PK
        varchar account_number UK "AK1"
        varchar account_type_code FK
        bigint owner_actor_id FK
    }
```

- Multiplicity markers: `||` exactly one, `|o` zero or one, `}|` one or more, `}o` zero or more.
- Mark keys with `PK`, `FK`, `UK`. Put the alternate key number in the comment (`"AK1"`) when there are several.
- Solid lines (`--`) for identifying relationships, dotted (`..`) for non-identifying. With existence-based IDs nearly every relationship is non-identifying; the subtype `is` link (shared PK) is the usual solid one.
- Mermaid has no generalization symbol. Model a subtype as a one-to-zero-or-one relationship from the supertype (`ASSET ||--o| OWNED_ASSET : is`), show the discriminator attribute, and label the relationship `is`.
- Prefix or group metadata entity types (e.g., a `%% metadata` comment block) so the data and metadata planes stay distinguishable.
- Split models with more than about 15 entity types into subject-area diagrams that share entity icons.
