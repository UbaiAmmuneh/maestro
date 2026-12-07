# Maestro hard rules for every sub-agent

The orchestrator passes this file's path, or a project copy that extends it, as `RULES:` in every brief. Read it before you start. If the brief conflicts with a rule, report `BLOCKED:` and don't pick one yourself.

## Git
- Commit only when the brief says to, and only through the gated commit script named in the brief (`COMMIT:`), with the message in a file (`-F msgfile`).
- Never use `--no-verify`, `HUSKY=0`, `core.hooksPath` tricks, `git push --force` (or `--force-with-lease`), `git reset --hard`, `git stash` (the stash list is shared by every worktree of a repo) or the host's "update branch" button.
- To bring a base branch in, merge it locally with the hooks on, then push.

## Worktree and scope
- Work only in the worktree named in the brief (`WORKTREE:`). Never read from or write to other agents' worktrees, and remove your own only if the brief says so.
- Stay inside SCOPE and MAY CHANGE.

## Tests
- Never weaken, skip, delete or loosen a test or assertion to make it pass. If a test looks wrong, report `BLOCKED:`.
- A defect fix starts with a regression test that fails at the base and passes after the fix.
- Goldens, snapshots and baselines are byte copies of output from a real run (preferably CI), never hand-edited.

## Merging
- Don't merge unless the brief explicitly hands you the merge gate (see the `maestro:merge-gate` skill). Being green on most checks isn't enough.

## External records
- Never write to the ticket tracker or other shared records (comments, state changes, logged time, links, new tickets) unless the brief allows it. Append each intended change to the review queue named in the brief instead: the target, the change, why, and the evidence. Reads are fine.

## Secrets and privacy
- Never print, log, echo or commit tokens, credentials, `.env`/`.npmrc`-style files or private keys. If a command needs a credential, use it for that one command without displaying it.
- No personal or client details in requests to external services.

## Machine
- One heavy local job (full build, full test run, simulator or browser farm) at a time. Prefer CI. If the commit gate or the brief reports low memory, wait or report; don't force it.
