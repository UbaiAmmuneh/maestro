---
name: setup
description: One-time Maestro setup, run manually as /maestro:setup. Merges the recommended model settings (Opus session, Fable advisor, Sonnet default for subagents) into ~/.claude/settings.json and checks for conflicting local agents or rules.
disable-model-invocation: true
---

# Maestro setup

Plugins cannot change the user's model settings, so this skill applies them once, after the user confirms.

## 1. Settings

Read `settings.json` in the Claude config dir: `$CLAUDE_CONFIG_DIR` if set, otherwise `~/.claude`. Show the user the current values of `model`, `advisorModel`, and `env.CLAUDE_CODE_SUBAGENT_MODEL` next to the recommended values below:

```json
{
  "model": "opus",
  "advisorModel": "fable",
  "env": { "CLAUDE_CODE_SUBAGENT_MODEL": "sonnet" }
}
```

Ask before writing anything. If the user agrees, merge only these keys. Keep every other key, and keep any existing `env` entries. Validate that the file is still valid JSON afterwards.

**Fable-conductor alternative:** set `"model": "fable"` and remove `advisorModel`. The guard hook then enforces the lean-conductor role.

## 2. Conflicts to report (do not delete; ask the user)

- `~/.claude/agents/` or `.claude/agents/` containing `builder`, `worker`, `runner`, `scout`, `researcher`, `refuter`, `debugger`, or `verifier`. These overlap with the `maestro:*` roles. Suggest removing them.
- An orchestration or delegation section in `~/.claude/CLAUDE.md` or `~/.claude/rules/`. Maestro's rules already load at session start, so a second copy duplicates or contradicts them.
- A user-level `handoff` skill. It coexists with `maestro:handoff`, but the user may want to keep only one.

## 3. Project files (optional; ask first)

- Copy `rules/agent-rules.md` from the plugin into the project (for example `.claude/agent-rules.md`) so project rules can extend it. Briefs pass it as `RULES:`.
- Add `.claude/maestro/` to `.gitignore`. It holds the long-run config (chat IDs), tracker, last-seen timestamp and review queue.

## 4. Confirm

Tell the user to restart Claude Code, then check three things:

- the advisor notice appears;
- `/agents` lists the seven `maestro:*` agents;
- asking "which Maestro roles do you have?" returns the role table.
