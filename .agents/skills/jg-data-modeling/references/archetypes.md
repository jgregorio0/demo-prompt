# Archetypes

Deep, reusable core concepts that cut across domains. Each is deliberately small and incomplete: start from it and add domain detail. Metadata entity types (types, catalog entries) stay separate from data.

| Archetype | Definition | Typical domains | Related terms |
| ----- | ----- | ----- | ----- |
| Account | A label for recording, reporting and managing a quantity of something | Accounting, banking, travel, computing | Ledger, credit card, frequent flyer, email account |
| Actor | Someone or something notable in terms of data or relationships | Everywhere | Party, person, organization, customer, vendor |
| Address | A means for communicating with an actor | Contact management, logistics | Postal, email, phone, URL |
| Asset | Something of value | Business, finance | Security, owned or rented item |
| Contract | An agreement for the supply of products | Business, finance | Purchase order, sales order, lease |
| Course | A series of lessons about a subject | Education | Catalog entry, offering, registration |
| Customer | Someone involved in buying products | CRM | Buyer, account holder |
| Document | A physical or electronic body of information | Publishing, engineering, ECM | Spec sheet, translation, rendition |
| Event | An occurrence at a point in time | Logging, workflow, monitoring | Cause, effect, cascade |
| Flight | Travel by airplane between airports | Aviation, shipping, trucking | Route, leg, tail number |
| Item | A part or a service | Commerce, manufacturing | Product, part, service |
| Location | A physical place | GIS, facilities, logistics | Site, venue, region |
| Opportunity | An inquiry that can result in business | Marketing, sales | Campaign, lead, deal |
| Part | A specific describable good | Manufacturing, engineering | Item, batch, serial number |
| Payment | Money given in return for value | Business, finance | Check, transfer |
| Position | A job held in an organization | HR | Employee, assignment |
| Product | Packaging of an item or service for a market | Banking, retail, services | Offering, plan |
| Role | A function played by someone or something | Metamodels, access control | Actor role, address role |
| Transaction | An exchange that completes entirely or not at all | Finance, computing | Commit, settlement |
| Vendor | Someone involved in selling products | Procurement, supply chain | Supplier, seller |

## Core structures

- **Account**: owned by a `TangibleActor`, typed by `AccountType`. Duplicate accounts are merged logically with an `AccountEquivalence` binding table (reversible, no data moved).
- **Actor** (party pattern): `Actor` generalizes `TangibleActor` (`Person`, `Organization`, `Application`), `ActorRole` (a tangible actor playing an `ActorRoleType`) and `ActorRoleType`. It is the hook for permissions, approvals and audit logs.
- **Address**: postal, email, phone or URL, linked to actors through `AddressRole` typed by `AddressRoleType` (billing, shipping, home, business). Avoid parallel `billingAddress`/`shippingAddress` columns.
- **Asset**: `OwnedAsset` (optionally serialized) vs. `RentedAsset` (time-bounded use: rentals, timeshares).
- **Contract**: several participating actors with roles; `ContractType` (purchase order, sales order, lease, employment).
- **Course**: two chained item descriptions: `ListedCourse` → `ScheduledCourse` → `CourseRegistration`.
- **Customer / Vendor**: reify the role of a `TangibleActor` only when role-specific data exists (credit limit, discounts, sales history; lead times, supply metrics, terms). Otherwise they are just actor roles.
- **Document**: `DocumentComposition` (DAG of reusable subdocuments, no symmetry) and `DocumentFlow`: `ConceptualDoc` → `LanguageDoc` → `SpecificDoc` → `ConvertedDoc`.
- **Event**: time-stamped, typed by `EventType` (possibly a hierarchy), with `EventCausality` linking causes and effects.
- **Flight**: planned `PublishedFlight`/`PublishedFlightLeg` vs. realized `ActualFlightLeg`, with `AircraftModel`/`Aircraft`: item description templates and a homomorphism.
- **Item**: `CatalogPart` ↔ `PhysicalPart` and `OfferedService` ↔ `RenderedService` (item description).
- **Location**: `Facility` and `Region` organized in several overlapping trees by `PartitionBasis` (political boundaries vs. time zones vs. sales territories).
- **Opportunity**: progression `RawLead` → `QualifiedLead` → `Deal` through `OpportunityProgression`.
- **Part**: reusable `CatalogPart` assemblies form a DAG with usage quantities and roles; consumed `PhysicalPart`s (serialized or batched) form trees.
- **Payment**: value-for-money exchanges (e.g., checks drawn on an `Account`), subtyped by payment method.
- **Position**: `Organization`–`Position`–`Person` over time. Matrix reporting is allowed; "at most one person per position at a time" must be enforced in code.
- **Product**: packages items or services for a market segment (a checking service sold as student, business or interest-bearing products).
- **Role**: a metamodel construct linking `Entity`/`Relationship` with `Role` and their types (`RoleType`), forming two homomorphisms.
- **Transaction**: an atomic unit made of `TransactionElement`s (asset exchanges in finance; command groups in computing).

## Usage notes

- Prefer the actor/role structure to separate `Customer`, `Employee`, `Supplier` tables that duplicate person data.
- When a concept has "planned vs. actual" or "catalog vs. physical" flavors, expect an item description template.
- When a concept carries a type list, keep the type as metadata (lookup entity), not as hardcoded subtypes, unless the subtypes differ in attributes or relationships.
