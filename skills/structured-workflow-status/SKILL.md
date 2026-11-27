---
name: structured-workflow-status
description: "Show the current wave, task and progress of every active structured workflow. A read-only report."
---

Show the current execution status of all active structured workflows.

This is a read-only report. It does not load any workflow files into context or enter the structured workflow lock-in — use `/structured-workflow-continue [name]` for that. It is the detail view to `/structured-workflow-list`'s table: same set of plans, but reporting current wave/task instead of just a progress count.

## Procedure

1. Enumerate directories under `.plans/` (relative to the directory the agent was started in).

2. For each directory, classify it: **active** if it contains all four files (`prd.md`, `plan.md`, `todo.md`, `findings.md`); **pre-execution** if it contains `prd.md` but not all four. Skip anything else — loose files (e.g. `findings-archive.md`) and directories without `prd.md`.

3. For pre-execution workflows, skip `todo.md` and report them as `pre-execution (planning not finished)`. For each active workflow, read its `todo.md` to determine:
   - **Current state** — the "Working on" / "Last completed" lines from the `## Current State` section, or the first unchecked task if that section is absent.
   - **Progress** — completed vs. total todos. Match `- [x]` for done and `- [ ]` for pending.
   - **Last updated** — read the `Last updated:` field from the top of `todo.md`. If it is absent, report "unknown" — do NOT invent or guess a timestamp.

4. Present a concise summary, for example:

   **Active Plans:**
   - `refactor-services` — Wave 2 in progress, 4/8 tasks done, updated 2026-06-12 14:30
   - `fix-auth-bug` — Wave 1 in progress, 1/3 tasks done, updated unknown

   For each workflow with a `time.md`, also run `pwsh -NoProfile -File <structured-workflow skill folder>/scripts/workflow-cost.ps1 -PlanFolder .plans/[name]` and add its totals to that workflow's line: `cost $412 subagents + $108 main session (list price)`. Show the table per phase only when the user asks for it.

5. If no active workflows are found, report: "No active workflows in `.plans/`. Run `/structured-workflow-start [name]` to create one."

## Tone

Terse status readout. Do not ask the user what they want to do next — they invoked this skill to see status, nothing more.
