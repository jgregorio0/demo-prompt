# Mathematical templates

Abstract, application-independent model fragments. Substitute the placeholder names (`Node`, `Edge`, `Item`...) with domain concepts. Pick the template from its **use when** condition; the frequency hints at how suspicious an unusual choice is.

## Selection guide

1. Is there **data vs. metadata** (types, definitions, catalog entries vs. occurrences)? → Item description (and homomorphism if two such pairs are analogous).
2. Is it **read-heavy analytics** where constraints are enforced upstream? → Star schema.
3. Is there **topology**?
   - every node has at most one parent, no cycles → **tree**;
   - direction matters, multiple parents or multiple roots → **directed graph**;
   - direction does not matter → **undirected graph**.
4. Must **history** (past, present, future) be kept? → the "changing over time" variant.

## Trees

Tree: every node has exactly one parent except the root; no cycles.

| Template | Synopsis | Use when | Frequency |
| ----- | ----- | ----- | ----- |
| Hardcoded tree | One entity type per level | Levels are known, ordered, differ meaningfully and will not change | Seldom |
| Simple tree | `Node` with self-reference `parentID`; all nodes alike | Decomposition is only data structure | Common |
| Structured tree | `Node` generalized into `Branch` and `Leaf`; `parentID` references `Branch` | Branch and leaf nodes have different attributes, relationships or semantics | Common |
| Overlapping trees | Explicit `Tree` entity; a link entity (`Tree`, `childID`, `parentID`) | A node belongs to several trees | Occasional |
| Tree changing over time | `Tree`, `Node` (position, `effectiveDate`/`expirationDate`), `Entity`, `Binding` (entity ↔ node over time), `NodeLink` | History of the tree must be recorded | Occasional |
| Degenerate node and edge | A `Node` groups one parent with all its children | The parent-child grouping itself carries data | Rare |

Details:

- **Hardcoded tree**: easy to read and query, but rigid; use it to talk with stakeholders, then abstract. Example: `Book` → `Chapter` → `Section`.
- **Names**: globally unique (`AK: nodeName`) or unique within the parent (`AK: parentID + nodeName`, a UML qualifier).
- **Structured tree**: `nodeDiscriminator` (`Leaf`/`Branch`). Examples: drawing groups, file system (`DirectoryFile` vs. `DataFile`), managers vs. individual contributors.
- **Overlapping trees**: a parent can only have children in trees it belongs to. Example: engineering, manufacturing and service bills of materials sharing parts.
- **Over time**: null `effectiveDate` = indefinite past, null `expirationDate` = indefinite future. A new root means a new `Tree`. The schema does not enforce one parent at a time.
- **Degenerate**: example, a metamodel `Generalization` with `isExhaustive` and `discriminator`.
- **Not enforced by any tree template**: absence of cycles and a single root. State them as application constraints.

## Directed graphs

Multiple roots and multiple parents allowed.

| Template | Synopsis | Use when | Frequency |
| ----- | ----- | ----- | ----- |
| Simple DG | Nodes coupled parent-child; edges implicit | Edges unimportant, nodes alike, acyclic | Occasional |
| Structured DG | Branch/leaf generalization; edges implicit | Edges unimportant, branch and leaf differ, acyclic | Occasional |
| Node and edge DG | `Node` and `Edge` as peers; `Edge` has source and target | Nodes and edges both carry data; several edges between a pair | **Common (default)** |
| Connection DG | `Connection` entity (source/sink) between `Node` and `Edge` | The connection itself carries data | Occasional |
| Simple DG over time | Entity separated from node, with validity dates | History, edges unimportant, acyclic | Seldom |
| Node and edge DG over time | Validity dates on `Node` and `Edge` | History, edges important | Occasional |

Examples: matrix management (simple DG), UNIX directories with links and nested mailing lists (structured DG), airline flight legs between airports and supply chain lots (node and edge DG), plant equipment and pipes joined by nozzles (connection DG), scheduled flights and currency rates over time (node and edge over time).

Simple and structured DGs allow at most one coupling between a pair of nodes. Connection DGs exclude unconnected nodes unless a direct `DG`–`Node` relationship is added.

## Undirected graphs

No simple or structured undirected template exists: without direction, "parent" and "child" would be symmetric (see the symmetric relationship antipattern).

| Template | Synopsis | Use when | Frequency |
| ----- | ----- | ----- | ----- |
| Node and edge UDG | `Node` and `Edge` peers; each edge relates two different nodes | Default; no edge connects twice to the same node | Occasional |
| Connection UDG | `Connection` entity between node and edge | Connections carry data, or self-loops are needed | Occasional |
| UDG over time | Validity dates on `Node` and `Edge` | History; no self-loops | Seldom |

Examples: professional networks (node and edge), piping for stress analysis where flow direction is irrelevant (connection). Names may change over time with a candidate key `name + effectiveDate + expirationDate`. The schema does not ensure related nodes and edges belong to the same graph.

## Item description and homomorphism

| Template | Synopsis | Use when | Frequency |
| ----- | ----- | ----- | ----- |
| Item description | `ItemDescription` (metadata) 1 — * `Item` (data) | The model relates occurrences to their description | **Frequent** |
| Homomorphism | Two item-description pairs linked on both planes | Two item-description pairs form an analogy | Occasional |

| | `ItemDescription` (metadata) | `Item` (data) |
| ----- | ----- | ----- |
| Flexibility | General | Specific |
| Volatility | Changes slowly | Changes quickly |
| Authorization | High | Application dependent |
| Volume | Few records | Many records |

- Chains are common: `LibraryItemType` → `LibraryItem` (catalog) → `LibraryItemCopy` (physical). Others: `VehicleModel`/`Vehicle`, `ReportDefinition`/`ReportExecution`.
- Shade or group metadata separately in diagrams; mixing the planes is a frequent source of flawed models.
- **Homomorphism**: "description 1 is to item 1 as description 2 is to item 2". The relationship between items connects occurrences; the one between descriptions constrains them. Examples: `AircraftModel`–`Aircraft` with `SeatDescription`–`Seat`; `ReportDefinition`–`ReportExecution` with `Variable`–`Value`.
- The schema cannot force an item relationship to agree with its description relationship. Check with a violation query (nested `NOT EXISTS`) or, better, at data entry.

## Plain entity changing over time

| Template | Synopsis | Use when |
| ----- | ----- | ----- |
| Effective-dated child | Stable `Entity` + `EntityVersion` (`effectiveDate`, `expirationDate`, volatile attributes); unique (`entityID`, `effectiveDate`) | Business needs past or future values (prices, terms, status) |
| Audit log | Append-only `EntityChange` (who, when, old and new value) | Only traceability is needed, not "as of" queries |

The schema does not prevent overlapping intervals; enforce it in code or with an exclusion constraint where the DBMS supports one.

## Star schema

Facts (measures of business performance) bound to dimensions (bases for facts: date, product, store, customer...).

- Use when a flexible query structure is needed and constraint enforcement happens elsewhere (data warehouses; read-mostly applications).
- Typically 5–15 dimensions; few dimension rows, millions of fact rows.
- Every dimension FK in the fact table is **mandatory**; represent "unknown" with a special `NONE` dimension row instead of null.
- Fact primary key = combination of dimension IDs.
- Snowflake (normalized dimensions such as `Product` → `Category` → `Industry`) is usually collapsed (denormalized) into one dimension table.
- Many-to-many between a fact and a dimension: use a grouping dimension (e.g., `Applicants` grouping several owners of one application event).
- The star schema cannot enforce constraints; the operational systems must.
