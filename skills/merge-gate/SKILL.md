---
name: merge-gate
description: Use before merging any pull request, and when watching CI on one or more PRs until they can merge ("watch CI", "merge when green", "babysit the PRs"). Defines the only acceptable green, re-runs cancelled runs, and merges pinned to the head SHA.
---

# Merge gate and CI watch

The orchestrator owns merges. A sub-agent merges only if its brief hands it this skill explicitly.

## The gate (all must hold, for the CURRENT head SHA)

1. Read the head SHA: `gh pr view N --json headRefOid,mergeStateStatus,reviewDecision`.
2. List EVERY check run and commit status on that SHA, not only the required ones: `gh api repos/{owner}/{repo}/commits/<sha>/check-runs --paginate` and `.../commits/<sha>/status`.
3. Every one is `completed` with conclusion `success`. Rules:
   - `cancelled`, `timed_out`, `action_required`, `stale`, `startup_failure` or still running → **not green**. Re-run it (`gh run rerun <id>`, or `--failed`) and wait.
   - `failure` → not green. Diagnose it; fix the cause in the branch. Never weaken, skip or delete a test to get past it.
   - `skipped` / `neutral` count only if the workflow skips that job by design on this kind of change. If you aren't sure, treat it as not green and ask.
   - Zero checks on the SHA is not green.
4. Required reviews and branch protection are satisfied. Never bypass them unless the owner has said so for this specific class of PR (record that decision with `maestro:evolve`).
5. Merge pinned to that SHA, so a push after your check can't slip in:
   `gh pr merge N --match-head-commit <sha> <--squash|--merge|--rebase per repo convention>`

If the head SHA changed while you were checking, start again from step 1.

## Watch loop

For each PR, every few minutes through the session's scheduling facility (or a background poll): run the gate. Re-run cancelled runs, and report failures with the failing job and its log excerpt. Merge when it passes. Write the state of each PR to the long-run tracker if one exists. Stop the loop when every PR is merged or blocked on a person.

## Never

Force-push to make CI pass, use the host's "update branch" button (merge the base locally with the hooks on instead), merge on "mostly green", or count a re-run as green before it finishes.
