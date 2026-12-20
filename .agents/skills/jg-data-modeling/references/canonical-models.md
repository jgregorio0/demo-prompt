# Canonical models

Complete submodels that recur across applications and run as services apart from the applications using them.

## Language translation

Translate metadata (labels, picklists, report captions); data usually stays in the language of entry. Handle abbreviation together with translation.

| Approach | Use when | Main drawback |
| ----- | ----- | ----- |
| Attribute translation in place (parallel columns `hairColorEn`, `hairColorEs`) | Few fields; XML documents | Verbose, brittle schema; inconsistent translations |
| Phrase-to-phrase lookup | Existing application, limited vocabulary without ambiguous meanings | Out-of-context errors ("bank"); language bias |
| **Language-neutral** (concept IDs) | **New applications needing robust translation** | Application tables store concept IDs instead of strings |
| Automated translation | Rarely; quality too low | No abbreviation support |

Language-neutral model:

- `TranslationConcept` (the idea).
- `Phrase` (string) with a `Language` and an `AbbreviationType`, which is a maximum length: short 5, medium 10, long 20, extra long 80.
- `Language` is a `MajorLanguage` (English), a `Dialect` (British English) or `AllLanguage` (the single row for invariant strings).
- `ConceptEquivalence` logically merges redundant concepts, with a preferred one. Application tables never reference it.

Lookup fallback: exact language → the dialect's major language → `AllLanguage`.

The phrase-to-phrase model is the same without concepts, plus `PhraseEquivalence`. It is unique per language and abbreviation type.

These models cover internationalization; populating the phrases is localization. They suit short phrases, not long text.

## Softcoded values (EAV)

Metadata declares the attributes and generic tables store the values. Use it for **uncertain, volatile structure**. Expect about 20% slower performance, more complex code and the need for skilled developers.

Model (an extension of the homomorphism):

- **Metadata** (privileged users): `EntityType`, then `Attribute`, then `EnumValue`.
  - `Attribute` has `dataType`, max length, `minMultiplicity` (0 or 1) and `maxMultiplicity` (1 or *). It is unique by name within its entity type, and attributes are ordered.
  - `EnumValue` is optional and ordered. When present, values must conform to it.
- **Data**: `Entity`, then `SoftcodedValue`. Values have parallel typed columns (integer, decimal, string, dateTime), with exactly one non-null. Multivalues form an unordered set without duplicates.

Hardcode vs. softcode:

| Hardcode | Softcode |
| ----- | ----- |
| Certain attributes, system attributes (name, timestamps) | Uncertain attributes added during or after development |
| Attributes that need indexes (softcoded values cannot be indexed) | Multivalued attributes |
| | Values with value metadata (source, unit, entry time) |

Practices:

- Mix both in one entity.
- Inherit from `Entity` when many entity types are softcoded; clone the tables when only a few are.
- Draft a hardcoded model first to elicit metadata from domain experts.
- Wrap multi-value updates in one transaction, and physically cluster an entity's values.
- Keep the UI hybrid: fixed placement for known attributes plus a generic panel.

Variations:

- **Add value metadata**: promote the value to an entity.
- **Cut metadata**: tagged values. Only for small amounts of data.
- **All strings**: conversions and round-off errors.
- **Subtype by data type**: code must keep the subtypes matched.
- **All values enumerated**: clean data; new values need approval.
- **Time history**: drop min/max multiplicity, which becomes unenforceable over time, and forbid conflicting attribute changes.
- **Weakly typed entities**: an entity has several types over time; attributes become globally unique.

## Generic diagrams

Pictures backed by semantics (data flow, equipment flow, state and data structure diagrams). Four subject areas:

| Area | Constructs |
| ----- | ----- |
| Diagram | `Diagram`, `Icon` (name, scale, position), `Tab` (attach point), `Line` |
| Model | `Model`, `Entity` (`SimpleEntity` or `ExpandableEntity` → submodel), `Port`, `Connection` (input to output port), `EntityType`, `PortType`, `ExpansionMapping` (outer port ↔ inner port) |
| Binding | Each diagram construct maps to exactly one model construct; a model construct may appear in several places |
| DiagramType | `DiagramType` + `EntityType` determine the `IconType`; also `TabType` and `LineType` (notations, regional symbols) |

Notes:

- Ports and tabs are optional variants.
- Ports defined per `EntityType` via `PortType` enforce uniformity.
- The structure reuses the node-edge DG and homomorphism templates.
- Expandable entities give hierarchies of arbitrary depth and reusable submodels.

## State diagrams

Declare lifecycles in tables and interpret them with generic code instead of hand-written procedural code. This suits simple, data-constraining lifecycles.

| Metadata (per `EntityType`) | Execution data (per `Entity`) |
| ----- | ----- |
| `StateDiagram` | `Scenario` (one execution for one entity) |
| `StateType` (context for stimuli; unique within its diagram) | `State` (an interval; exactly one current state per entity) |
| `StimulusType` (unique across the application; event and/or guard) | `Stimulus` (a point in time) |
| `TransitionType` (source state type + stimulus type → target state type) | `Transition` (instantaneous) |

Rules:

- No memory: the next state depends only on the current state and the stimulus.
- Stimuli without a defined transition are ignored.
- Diagrams of different entity types interact through shared stimuli.
- One stimulus may transition many entities.
- Retention and archiving of scenario history is an architectural decision.
