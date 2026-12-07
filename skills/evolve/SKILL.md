---
name: evolve
description: Use whenever the owner corrects you or an agent, states a preference ("always", "never", "from now on"), or makes a product decision that future work must respect. Turns it into a persistent memory or rule so every future session and sub-agent brief starts out already knowing it.
---

# Evolve: corrections become rules

Do this right away, before continuing the task that the correction was about.

## 1. Pick where it lives

- **Applies to every sub-agent** (git, tests, merging, secrets, scope, a settled product decision) → add a line to the project rules file passed as `RULES:` in briefs. Copy `rules/agent-rules.md` into the project first if it doesn't have one yet, and keep the plugin's rules in it.
- **A procedure in one area** → update the matching project skill or doc.
- **Anything else** (preferences, workflow, context) → a memory file in the session's memory directory (the auto-memory dir, or `.claude/memory/` if there is none).

## 2. Write it

A memory file is one fact per file, named `<type>_<slug>.md`, where the type is `feedback`, `project` or `reference`:

```
---
name: <slug>
description: "<one line: date — the rule>"
metadata:
  type: feedback
---
<the rule, stated as an instruction>

**Why:** <the owner's reason, quoted if possible>
**How to apply:** <when it triggers; which briefs must carry it>
```

Then add one line to the memory index (`MEMORY.md`): `- [Title](file.md) — one-line hook`. If the correction replaces an older rule, edit or delete that rule. Don't leave two that contradict each other.

## 3. Propagate

- Carry it into every brief you send from now on in this session (`KNOWN FACTS:` or the `RULES:` file).
- If agents are running that it affects, `SendMessage` it to them now.
- Confirm to the owner in one line what was recorded and where.
