# Identity

Identity distinguishes an entity from all others. It shapes structure (identifying fields), constraints (uniqueness) and access (starting points for navigation). Keep two concerns apart:

- **Intrinsic identity**: how users find data from outside, with meaningful fields.
- **Design identity**: how the database references data inside, with primary keys.

## Intrinsic identity

- **Candidate key**: minimal, non-null combination of fields that is unique. Declare every real one: the DBMS then guarantees data quality, and a search by it returns at most one entity. Notation: UML `{unique}`, IDEF1X `AKn.m`.
- **Qualifier**: an attribute that turns a "many" end into "one" (`Airline` + `accountNumber` → one `FrequentFlyerAccount`). Maps to a composite unique key including the parent's FK.
- **Logical horizon**: the entity types reachable from a starting type through paths whose cumulative multiplicity is one; it is what can be inferred from one entity. Use it to check navigation paths and join needs.

### Names

| Scenario | Model |
| ----- | ----- |
| Globally unique (country, airline code) | Unique key on the name |
| Unique within a context (province in country, account number in airline) | Qualifier / composite unique key with the parent FK |
| Not unique (person names) | No key; add other identifying data |
| Several unique names (aliases: "propylene", "C3H6") | Promote the name to its own entity type with a unique key |

### Other identification mechanisms

- **Surrogate identity**: identify an entity through a closely related one (a person via passport, driver's license, ID card).
- **Structured fields**: codes with a grammar whose parts mean something (UPC 12 digits, EAN 13, GTIN 14: system, vendor, item, check digit). Validate the grammar and check digit with a domain or check constraint; do not use the parts as separate business attributes unless needed.
- **Master application**: one system owns creation, change and deletion of a crucial concept (customer, part, location, security, contract) and enforces its identity across the organization. Keep only a handful.

### Merging duplicates

Duplicates come from flawed processes or from database mergers. The hard part is deciding sameness (matching real-world data, an algorithm, or human review).

| Approach | Definition | Pros | Cons |
| ----- | ----- | ----- | ----- |
| Combine entities | Copy data into the survivor, delete the other | Fully consolidated | Many FKs to remap; a missed FK leaves stale references |
| Favor an entity | Mark one deprecated, migrate gradually | Lower stale-reference risk | Interim clutter and indirection |
| Logical merge | Binding/equivalence table with a preferred entity | Reversible; no stale references | Indirection in queries; fragmented schema |

## Design identity (primary keys)

| Approach | Definition | Verdict |
| ----- | ----- | ----- |
| **Existence-based** | Artificial ID (sequence, identity, UUID) as PK of every entity table | **Recommended**: single column, small, uniform, works for entities without natural identifiers. Only cost: IDs must be dereferenced when debugging |
| **Existence-based + lookups** | Mnemonic code as PK for small, rarely updated lookup tables (`AccountType`); IDs elsewhere | **Recommended**: simpler debugging |
| Value-based | Business attributes as PK (`bankName` + `accountNum`) | Seldom a good idea: PK changes cascade to every FK; some entities lack natural identifiers; PKs grow through FK chains; multiple paths duplicate FK columns and force dropping referential integrity |
| Hybrid | Mix of existence- and value-based | Poor: irregular |
| Propagated | PK taken from a related entity (`Answer` uses `Exercise` PK) | Poor: leaks dependency between entities |

Rules:

- One primary key per table at most; every entity table has one.
- Keep business identifiers as **unique (candidate) keys** alongside the artificial PK; existence-based identity does not replace intrinsic identity.
- With existence-based identity there are no PK updates, so referential integrity actions are needed only for deletes.
- In a generalization, the subtype rows share the supertype's PK value; name the key after each entity type (`assetID`, `ownedAssetID`) for readable FKs.
