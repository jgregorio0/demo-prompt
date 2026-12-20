---
name: jg-meta-skill
description: Creates, audits and improves AI agent skills (SKILL.md files and their supporting resources). Use it when the user asks to create a new skill, automate a recurring workflow, turn a conversation or a complex prompt into a reusable skill, or review, assess or fix an existing SKILL.md that does not trigger reliably or produces inconsistent results.
---

# Meta-Skill: skill creation and auditing

## Working mode

First identify what the user is asking for:

- **Create a skill** → follow Phases 1 to 4 in order and deliver according to "Delivery format (creation)".
- **Audit or improve an existing skill** → follow "Audit workflow".

## Creation workflow

Follow the phases in order: writing the file without first clarifying the goal and the triggers usually produces a skill that does not trigger or that does something else.

### Phase 1: Capture intent and scope

First infer as much as possible from the context (the conversation, the repository, `AGENTS.md`/`CLAUDE.md`). Ask only about what is missing, with **at most 3 concrete questions**, about:

1. **Goal and expected output:** what problem it solves and the exact delivery format.
2. **Triggers:** which phrases, files or situations should activate the skill.
3. **Rules and edge cases:** which common mistakes the agent must avoid or what conditional logic exists.
4. **Required resources:** whether it needs scripts, templates or extensive reference documentation.

If the skill is extracted from a previous conversation, generalize the workflow: remove file names, local paths and data specific to that session.

### Phase 2: Package architecture

Create the skill in `.agents/skills/<name>/` (or in the skills directory the project uses). The directory must be named exactly the same as the `name` field. Use the minimum level of complexity needed:

```text
<name>/
├── SKILL.md       # Required: frontmatter + core instructions (< 500 lines)
├── scripts/       # Optional: deterministic logic for fragile operations
├── references/    # Optional: schemas, tables or extensive guides
└── assets/        # Optional: templates or base files for the output
```

Keep references one level deep: `SKILL.md` links to each supporting file, with no chains of files linking to other files.

### Phase 3: Writing `SKILL.md`

Start from this template:

```markdown
---
name: <kebab-case-name>
description: <What it does (third person, action verbs). Use it when <triggers and keywords>.>
---

# <Title>

<One or two sentences stating the goal.>

## Workflow

1. <Imperative step.>
2. <Imperative step.>

## Output format

<Default format and the only allowed exception, if any.>

## Common mistakes

- <Mistake and why to avoid it.>
```

Apply these rules:

1. **YAML frontmatter:**
   - `name`: only `a-z`, `0-9` and `-`; at most 64 characters; no leading or trailing hyphen and no double hyphens (`--`); equal to the directory name; without the reserved words `anthropic` or `claude`.
   - `description`: at most 1024 characters, in third person. It must state **what it does** and **when to use it**, with the keywords users will type and in their language. It is the only text the agent reads before activating the skill.
2. **Context economy:**
   - The body is only read after activation: do not repeat the `description` triggers in it (no "When to use it" sections).
   - Do not explain general concepts or standard tools; the model already knows them.
   - Keep the body under 500 lines. Move catalogs, schemas or long examples to `references/` and state **when** to read each file (e.g. "read `references/errors.md` only if the API returns 4xx").
3. **Style and clarity:**
   - Use the imperative mood ("Extract the fields", "Validate the schema").
   - Explain the **why** behind critical constraints instead of imposing prohibitions without context.
   - Define a default output format and a single escape hatch for exceptions; avoid menus of options.
   - Use consistent terminology (one term for one concept, without mixing languages).
   - Calibrate the degree of freedom: open instructions for creative tasks; exact commands or scripts for fragile operations.

### Phase 4: Validation

Before delivering, verify:

- [ ] `name` follows the format, has ≤ 64 characters and equals the directory name.
- [ ] `description` includes function and triggers, is in third person, in the users' language and has ≤ 1024 characters.
- [ ] The body does not repeat the `description` triggers.
- [ ] The body has fewer than 500 lines and contains no data from a specific session.
- [ ] All referenced files exist and there are no placeholders (`TODO`, `<...>`).
- [ ] It includes a common mistakes section or verification criteria.
- [ ] The skill is registered wherever the project lists its skills (e.g. the table in `AGENTS.md`).

## Delivery format (creation)

If you have filesystem access, create the files directly and respond with:

1. **File tree** created.
2. **Summary** of what the skill does and its main triggers.
3. **Test prompts:** two examples (one direct and one ambiguous or edge case) to check activation.

If you do not have filesystem access, deliver the full content of each file (with the frontmatter intact) instead of the summary.

## Audit workflow

1. Read the full `SKILL.md` and the supporting files it references.
2. Check the Phase 4 checklist and the Phase 3 rules.
3. Detect inconsistencies between what the `description` promises and what the body covers.
4. Deliver:
   - Brief **overall assessment** (including strengths).
   - **Findings by severity** (high, medium, low), each with the problem, its impact and a concrete proposal.
   - **Proposed changes** in diff format.
5. Apply the changes only if the user confirms.

## Common mistakes

- **Vague descriptions:** "Helps with documents" makes the skill fail to trigger or trigger by mistake. Include action verbs and concrete input types.
- **`name` different from the directory:** some loaders discard the skill or register it under another name.
- **Over-engineering:** do not create empty `scripts/` or `assets/` folders or add scripts if the model solves the task reliably with instructions alone.
- **Content duplication:** do not repeat in `SKILL.md` what is already in `references/`; state when and which file to consult.
