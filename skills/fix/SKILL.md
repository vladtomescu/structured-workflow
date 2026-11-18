---
description: Fix a bug or make a small adjustment in a structured workflow whose implementation is complete, loading only the stabilization slice and delegating the fix to a subagent.
argument-hint: "[plan-name] <bug description>"
disable-model-invocation: true
---

Fix a bug or make a small adjustment in a structured workflow whose implementation is complete, WITHOUT hydrating the full four files. This is the stabilization-phase counterpart to `/workflow:continue` — it loads a minimal slice and delegates the fix to a subagent.

For the rules this command relies on (Orchestrator Contract, report contract, Handoff & Stabilization), the structured workflow skill is at `.claude/skills/structured-workflow/SKILL.md` if the project overrides it, otherwise at `${CLAUDE_PLUGIN_ROOT}/skills/structured-workflow/SKILL.md`. Its `references/execution.md` and `references/handoff-and-release.md` hold these rules. Read only the sections you need.

Usage: `/workflow:fix [name] <bug description>`

The first token is the plan name if it matches a directory under `.plans/` (resolved relative to the directory Claude was launched in); everything after it is the bug/adjustment description. If no name is given or the first token matches no plan directory, enumerate `.plans/`: one workflow → use it and treat the whole argument as the bug description; several → ask the user to pick one (use `AskUserQuestion` if available).

## Load (minimal slice — do NOT load prd.md or plan.md)

1. `.plans/[name]/todo.md` — only the `## Current State` and `## Stabilization` sections (create `## Stabilization` if absent).
2. `.plans/[name]/findings.md` — fully.
3. `.plans/[name]/handoff.md` — if it exists. If it does not exist and all planned waves are done, write it first per the skill's **Implementation Complete: Handoff & Stabilization** section (one page: what was built, file map, how to run/verify, known rough edges).

Never read `prd.md` or `plan.md` into the main session. The fix agent can read them from disk if it needs to.

If planned waves are still incomplete (unchecked non-stabilization todos), warn the user: this command is for post-implementation fixes; mid-execution bugs are plan changes and belong in `/workflow:continue`. Proceed only if they confirm.

## Procedure per bug

1. Append the bug as a micro-task to `## Stabilization` in `todo.md`, then update `Last updated:`. Add its `- Fix: [bug in a few words]: start <time>` line to `time.md`, and append `end <time>` after step 3.
2. Dispatch ONE fix agent (faster tier by default, e.g. `sonnet`; stronger tier, e.g. `opus`, for cross-cutting bugs) with:
   - The bug description
   - The plan directory path, with the instruction to read `handoff.md` and `findings.md` — and `prd.md` sections only if needed — in its own context
   - The report contract: files touched, root cause, fix, how it was verified, new findings
3. On report: verify the claim (delegate build/test verification if non-trivial), tick the todo, and write any new finding to `findings.md`.
4. Report the outcome to the user tersely.

Multiple bugs in one message: append all to `## Stabilization` first, then dispatch fix agents in parallel only when they clearly touch disjoint files; otherwise sequentially.

## Rules

- The workflow lock-in still applies: every bug is tracked in `todo.md` before it is fixed; findings from fixes are written back.
- The main session never edits source files (Orchestrator Contract) — fixups of ≤ ~10 verified lines excepted.
- Only the orchestrator writes the plan files; fix agents never edit them.
- When stabilization goes quiet, suggest `/workflow:finish [name]`.
