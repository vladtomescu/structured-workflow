---
description: Resume an existing structured workflow in .plans/[name]/ and re-hydrate context from its four files.
argument-hint: "[plan-name]"
disable-model-invocation: true
---

Resume an existing structured workflow in `.plans/[name]/` and re-hydrate context from its 4 files.

The user may provide an optional plan name as argument: /workflow:continue [name]

The argument is always a plan name (the directory name under `.plans/`), never a task description.

Examples:
- `/workflow:continue` — no name, enumerate and pick
- `/workflow:continue refactor-services` — resume this specific workflow

## Resolve Workflow Name

First load the structured workflow skill so you know the rules: if the project has an override at `.claude/skills/structured-workflow/SKILL.md` (relative to the working directory), Read that file; otherwise Read the plugin's copy at `${CLAUDE_PLUGIN_ROOT}/skills/structured-workflow/SKILL.md`. The project override wins.

If a name was provided as argument, use it and skip to **Validate**.

If no name was provided, enumerate the `.plans/` directory (relative to the directory Claude was launched in):
- A directory is a workflow if it contains at least `prd.md`. It is **fully active** when all four files exist (`prd.md`, `plan.md`, `todo.md`, `findings.md`); otherwise it is **pre-execution** (interrupted before all files were created) and resumable at an earlier phase — see Validate.
- Ignore loose files at `.plans/` root (e.g., `findings-archive.md`) and directories without `prd.md`.

Based on the count:
- **0 workflows** — Report: "No active workflows found in `.plans/`. Run `/workflow:start [name]` to create one." Stop.
- **1 workflow** — Use it. Tell the user: "Only one workflow found: `[name]`. Continuing it." Proceed to Validate.
- **2+ workflows** — Ask the user to pick one (use `AskUserQuestion` if available), with one option per workflow name. For each option, include a short hint (progress from todo.md, e.g. "5/12 done", or "pre-execution" for partial workflows).

## Validate

Confirm `.plans/[name]/` exists. If it does not, list available plans and stop.

Check which of the four files exist and resume at the matching phase:
- **All four present** (`prd.md`, `plan.md`, `todo.md`, `findings.md`) — normal resumption. Proceed to Load in Canonical Order.
- **`prd.md` only** — interrupted between PRD and planning. Read `prd.md`; if its `Status:` is still `Draft`, present it for approval first. Then resume the skill at the planning phase: write `plan.md`, create `todo.md` and the `findings.md` stub, and run the Pre-Execution Checkpoint.
- **`prd.md` + `plan.md` only** — interrupted before execution. Read both, create `todo.md` (populated from the plan's tasks) and a `findings.md` stub, then resume at the Pre-Execution Checkpoint.
- **Anything else** (e.g. `plan.md` without `prd.md`, or an empty directory) — broken state. Report exactly which files exist and stop — let the user decide.

For partial resumptions, skip Load in Canonical Order and Report State below (they assume all four files exist); after creating the missing files, continue per the skill.

## Load in Canonical Order (Selective Hydration)

The full files stay on disk for subagents — the main session loads only the orchestration slice. Read in this order:

1. `.plans/[name]/todo.md` — fully.
2. `.plans/[name]/prd.md` — only these sections: Overview, Goals, Non-Goals (Out of Scope), Standing Constraints & Dead Concepts, Success Criteria. Skip User Stories and detailed Requirements — subagents read the full PRD from disk.
3. `.plans/[name]/plan.md` — only: Architectural Decisions, plus the current wave and the next wave (identified from todo.md's Current State). Skip completed and later waves.
4. `.plans/[name]/findings.md` — fully.

Use targeted reads for the partial files (Grep the section headers, then Read with offset/limit) instead of reading them whole.

**Time recovery:** read `.plans/[name]/time.md` (create it when an older plan has none, with no past lines). When its last phase line ends on `start` or `resume`, the previous session stopped without a stamp, for example at a usage limit or a crash. Append `pause <time> stopped` with the newest change time among the plan directory's files, as UTC. The line then waits for its `resume` like any other pause: append `resume <now>` when work on that phase continues.

**Crash recovery:** if `.plans/[name]/done/` holds task markers, a wave run as one Workflow invocation was interrupted. Tick those tasks in `todo.md` first, delete `done/`, then re-run only the wave's unticked tasks.

**Stabilization shortcut:** if `.plans/[name]/handoff.md` exists, implementation is complete — suggest `/workflow:fix [name] <bug>` for bug work, or hydrate only `handoff.md`, `findings.md`, and todo.md (Current State + Stabilization) instead of the slices above.

Selective hydration does not weaken subagent context: the delegation packet passes file paths and each subagent reads the full `prd.md`/`findings.md` in its own context.

## Report State

Give the user a concise state summary:
- **Workflow name:** `[name]`
- **Progress:** X of Y todos done
- **Last completed:** the most recent checked-off task (or "none yet")
- **Next up:** the first unchecked task (or "all done — run `/workflow:finish`")
- **Recent findings:** the last 1–2 entries in `findings.md` (or "none")

## Reinforce Lock-In

Remind the user and yourself that the structured workflow is now active (per the skill's **Lock-In** section):
- All work flows through the 4 files.
- Bug reports, corrections, and new requirements during execution get added to `plan.md`, not handled ad-hoc.
- `todo.md` is updated after every single completed task, not in batches.
- Do not silently exit the workflow — if you think it's done, say so and let the user decide.

## Ask How to Proceed

Offer the user clear next steps:
- Execute the next unchecked task
- Review plan/findings before executing
- Add new work to `plan.md` (e.g., bug report, new requirement)
- Finish the workflow (`/workflow:finish`)

Wait for the user's direction before taking any action.
