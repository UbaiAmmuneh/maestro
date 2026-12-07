# 🎼 Maestro

**Tiered multi-agent orchestration for Claude Code.** The expensive model does the thinking, cheaper models do the work.

```
                 ┌────────── advisor ──────────┐
                 ▼                             │
   Session (Opus) ──── consults ────► Fable ───┘   plan · judge · verify · integrate
     │
     ├─ maestro:scout       Haiku   locate files/symbols → path:line
     ├─ maestro:runner      Haiku   batch commands, test suites, logs → digest
     ├─ maestro:researcher  Sonnet  facts from docs/URLs, with citations
     ├─ maestro:builder     Sonnet  implement a clear spec (→ Opus for hard/risky work)
     ├─ maestro:refuter     Opus    risk-triggered review: ACCEPT / REWORK
     ├─ maestro:debugger    Opus    root cause with reproduction evidence
     └─ maestro:verifier    Opus    differential repro: defect at base, gone at head
```

## Install

```
/plugin marketplace add UbaiAmmuneh/maestro
/plugin install maestro@maestro
/maestro:setup
```

`/maestro:setup` merges the recommended model settings into `~/.claude/settings.json`. It asks before writing. Plugins can't set models themselves.

```json
{
  "model": "opus",
  "advisorModel": "fable",
  "env": { "CLAUDE_CODE_SUBAGENT_MODEL": "sonnet" }
}
```

Restart Claude Code. Check that the advisor notice appears and that `/agents` lists the seven `maestro:*` agents.

## What you get

| Component | What it does |
|---|---|
| **7 agents** | Pinned models, strict output caps, and a shared `BLOCKED:` escalation protocol. |
| **Always-on rules** | A `SessionStart` hook injects [`rules/orchestration.md`](rules/orchestration.md) into every session. That file covers when to delegate, the builder tier, concurrency, verification, advisor timing, and the brief template. There's no manual copy into CLAUDE.md. |
| **Guard hook** | Enforces the lean-conductor role **only when the session model is Fable**. In the default Opus session it does nothing. |
| **Shared agent rules** | [`rules/agent-rules.md`](rules/agent-rules.md): the hard rules every brief carries as `RULES:` (git safety, test integrity, merge gate, review queue for shared records, secrets, machine load). Sub-agents never see session-start text, so the rules travel in the brief. |
| **Gated commit** | [`scripts/safe-commit.sh`](scripts/safe-commit.sh): refuses `--no-verify`/`HUSKY=0` and commits only when free memory and load pass the thresholds (`MAESTRO_MIN_FREE_MEM`, `MAESTRO_MAX_LOAD`). Fails closed if it can't measure them. |
| **`maestro:merge-gate`** | Merge only when every run on the head SHA completed successfully (cancelled never counts; re-run it), pinned with `--match-head-commit`; plus the CI watch loop. |
| **`maestro:long-run`** | For unattended runs: an hourly status table (Item, Status, Progress %, Blocked?) to the owner's chat, and a listener that treats the owner's own messages as instructions, tracks a last-seen timestamp and confirms in the thread. Configured per project in `.claude/maestro/config.json` (git-ignored). |
| **`maestro:evolve`** | Turns every owner correction into a persistent memory or rule that future briefs carry. |
| **`/maestro:handoff`** | Writes or reads `.claude/HANDOFF.md`, so a fresh session resumes from a file instead of rebuilding context. |
| **`/maestro:setup`** | One-time settings merge, plus a scan for conflicting local agents and rules. |

Always-on cost is about 1.5k tokens for the agent and skill descriptions plus about 1.8k for the injected rules. Run `claude plugin details maestro` to check.

## How it works

**Two modes, picked automatically from the session model:**

- **Opus or Sonnet session (default): hands-on lead.** It plans, does small things inline, delegates anything that would take many calls, and consults the Fable advisor about twice per task: after orientation, and before declaring done.
- **Fable session: lean conductor.** It writes specs, dispatches agents, and verifies. Every deliverable goes through the builder. The guard hook denies large Writes and Edits, Bash commands that write project files, and the built-in `Explore`/`Plan`/`general-purpose` agents. Switch with `/model fable`, or set `"model": "fable"` and drop `advisorModel`.

**Workers don't think, they escalate.** A sub-agent that hits a design decision ends with `BLOCKED: <question> + options`. The orchestrator decides, consulting the advisor if the decision is non-trivial, and resumes the same agent with `SendMessage`, so the agent keeps its context.

**Delegation that saves money rather than burning it.** Every sub-agent cold-starts with its own system prompt and tool schemas, typically tens of thousands of tokens. Single commands, greps, and reads stay inline. Haiku `runner` is for batches of commands with large output, not one `git status`.

**Builder tier.** Sonnet is the default. The orchestrator passes `model: "opus"` for new logic, architecture, security- or data-sensitive work, fuzzy specs, or after a `REWORK`.

**Safe concurrency.** Read-only agents run in parallel. Builders run in parallel only on disjoint files or with `isolation: "worktree"`. For long programmes, up to 5–7 agents run in parallel, each in its own worktree, while the orchestrator owns sequencing and merges.

**Human in the loop only where it matters.** The owner is asked only for product or UX trade-offs, approval of release or CI-script changes, and review. Shared-record writes (such as ticket-tracker updates) are queued in a review file for the owner instead of written directly.

**Verify, don't trust.** After each builder step the session runs the verify command itself. The Opus refuter runs only on risk triggers: security, auth, payments, user data, migrations, deletions, changes across more than ~5 files, or on request.

## Sub-agents can't spawn sub-agents

Claude Code only lets the main session spawn agents. That's why Maestro is flat, with every tier dispatched by the conductor, rather than a Sonnet → Haiku chain.

## Uninstall or conflicts

If you previously had your own `worker`/`runner` agents in `~/.claude/agents/`, or an orchestration section in `~/.claude/CLAUDE.md`, remove them. Otherwise they duplicate or contradict Maestro's rules. `/maestro:setup` checks for this.

## Development

```
sh tests/run.sh                  # hook JSON output, guard decisions, commit gate
claude plugin validate .
claude --plugin-dir . ...        # try it without installing
```

The hooks need `node` (the guard) and `node` or `python3` (rules injection). If neither is available they exit quietly without doing anything.

## Credits

Some agent definitions, the guard hook, and the handoff skill are adapted from MIT-licensed work by pithpusher. See [LICENSE](LICENSE).

What Maestro adds: Sonnet-default builder with Opus escalation; a new Haiku `runner`; the `BLOCKED:` + `SendMessage` resume protocol in every agent; rules shipped through a `SessionStart` hook instead of a manual copy; a `/maestro:setup` skill; parallel builders on disjoint files or worktrees; model aliases instead of pinned versions; fixes to the hook matcher (`MultiEdit`, `NotebookEdit`) and to dangling rule-file references; a node-missing fallback; and a test suite.
