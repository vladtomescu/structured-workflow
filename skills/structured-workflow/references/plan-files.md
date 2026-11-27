## prd: The Product Requirements Document

After the discovery phase, write `prd.md` inside the plan directory. This is the single document that any agent (or the user) can read to fully understand what we're doing and why. It must be self-contained.

```
# PRD — [Feature/Task Name]
Plan: [plan-name]
Created: [timestamp]
Status: Draft | Approved | In Progress | Complete

## Overview
[2-3 sentence summary of what we're doing and why]

## Goals
- [Concrete, verifiable goal]
- [Concrete, verifiable goal]

## Non-Goals (Out of Scope)
- [What we are explicitly NOT doing]
- [What should NOT be touched]

## Standing Constraints & Dead Concepts
- [Conventions that override agent defaults — e.g. "one baseline FM migration, edited in place; never add incremental migrations pre-launch"]
- [Dead vocabulary: old term → current term (e.g. "lists → datasets"). Never reintroduce a dead concept in code, comments, names, or validation messages]
- [Never-do list for this plan — e.g. no TODO comments, no wave/plan references in code, no timeouts in DataService X]

## User Stories
1. As a [actor], I want [feature], so that [benefit]
2. ...

(Extensive numbered list covering all aspects of the feature. Each story should be specific and verifiable.)

## Requirements

### Functional Requirements
- [What the system must do when this work is complete]
- [Specific behaviors, endpoints, interfaces, outputs]

### Technical Requirements
- [Architectural constraints, patterns to follow, conventions]
- [Dependencies, compatibility requirements]

## Testing Decisions
- [Which modules will be tested and what kind of tests (unit, integration, E2E)]
- [Prior art — similar tests in the codebase to use as reference]
- [What makes a good test here — test external behavior, not implementation details]

## Design Decisions
- [Key decisions made during discovery and why]
- [Alternatives considered and why they were rejected]

## Risks & Open Questions
- [Known risks and mitigation strategies]
- [Anything still uncertain that may affect implementation]

## Success Criteria
- [How we verify this is done — specific, testable conditions]
```

**Rules:**
- Write the PRD after discovery, present it to the user, and wait for explicit approval before creating the plan.
- The PRD is the contract. If something isn't in the PRD, it's not in scope.
- If scope needs to change during execution, update the PRD first and get user approval — do not silently expand scope.
- Every subagent should be able to read the PRD and understand the full context of what we're building without any conversation history.
- While writing the PRD, mark unresolved assumptions inline as `[NEEDS CLARIFICATION: …]` — never assume silently. Markers become the batched questions at PRD approval and must all be resolved before the PRD is Approved.
- The User Stories and detailed Requirements sections are contract material for disk, not for context: after PRD approval the main session does not re-load them (`/structured-workflow-continue` hydrates only Overview, Goals, Non-Goals, Standing Constraints & Dead Concepts, and Success Criteria). A subagent gets the Standing Constraints section inside its prompt, and reads from disk the Overview, Goals, Non-Goals and the requirements its task names in `satisfies:`.

## plan: Task Breakdown

After the PRD is approved, write `plan.md` inside the plan directory. Break the work into small, atomic tasks. Each task should:

- Touch as few files as possible (ideally 1-3)
- Be completable in under 10 minutes of agent work
- Be testable/verifiable in isolation
- Have a clear "done" condition
- Reference which PRD requirements it satisfies

```
# Plan — [Feature/Task Name]
Plan: [plan-name]
PRD: .plans/[plan-name]/prd.md

## Architectural Decisions
Durable decisions that apply across all waves:
- **Routes / URL patterns**: ...
- **Schema / data models**: ...
- **Key interfaces / service boundaries**: ...
- **Auth approach**: ...
(Add or remove sections as appropriate for the task.)

## Task Sequence

Waves are organized as **vertical slices** — each wave delivers a narrow but complete path through all layers (schema, API, logic, UI, tests), not a horizontal slice of one layer. A completed wave should be demoable or verifiable on its own.

### Wave 1
- Task 1: [description] — files: `path/to/file` — done: [runtime check] — agent: [standard|strong] — satisfies: [PRD requirement]
- Task 2: [description] — files: `path/to/other-file` — done: [runtime check] — agent: [standard|strong] — satisfies: [PRD requirement]
- Task 3: [description] — files: `path/to/file` — done: [runtime check] — agent: [standard|strong] — satisfies: [PRD requirement] — after: Task 1 (shared file `path/to/file`)

### Wave 2
- Task 4: [description] — files: `path/to/file` — done: [runtime check] — agent: [standard|strong] — satisfies: [PRD requirement]
- Task 5: [description] — files: `path/to/file` — done: [runtime check] — agent: [standard|strong] — satisfies: [PRD requirement] — after: Task 4 (needs the endpoint of Task 4)

### Release (only when a versioned/published project is touched)
- Task 6: Release Sequence steps 1–6 for [project] — files: version file, consumer pin file — agent: strong — satisfies: [PRD requirement]

### Blocked / Parking Lot
(tasks that revealed unexpected complexity — revisit after discussion)
```

**Rules:**
- `plan.md` defines the tasks; it does not track completion. `todo.md` is the sole source of truth for task state — never tick anything off in `plan.md`.
- Tasks are pre-grouped into waves. Waves run sequentially.
- **Order tasks, not groups.** Inside a wave, a task with no `after:` starts when the wave starts. A task with `after:` starts when the tasks it names passed their task verify.
- **Every `after:` gives its reason:** a shared file, or a result the task needs. Order nothing without such a reason, and never group tasks into sequential steps.
- Two tasks of one wave that touch the same file need an `after:` between them.
- If a task turns out bigger than expected during execution, split it before continuing — do not let tasks grow silently.
- Each task links back to a PRD requirement so nothing gets built that wasn't asked for.
- **Done-conditions must be runtime checks when the change is runtime-observable** ("endpoint returns 200 with expected shape", "page renders the new column") — never "compiles clean". Build success is compile-proof, not run-proof.
- **Assign the agent tier at planning time.** Planning is when scope is clearest — do not defer this decision to execution. Rubric:
  - `agent: standard` — default for implementation: instructions complete enough that no judgment is needed (single module, files named, an existing pattern to follow, mechanically checkable done-condition). Also all verify agents.
  - `agent: strong` — judgment work: cross-cutting/integration, open design decisions, unfamiliar subsystems, public-contract or data-integrity surface. Also the wave reviewer and fix agents for cross-cutting bugs.
  - **Escalate, don't grind:** if a `standard` task returns `blocked`/`needs-context` twice or fails its verify, re-dispatch the remainder on `strong` and log the escalation in `findings.md`.
  - Never `fast` for a task that changes code. `fast` is for read-only, mechanical work.
  - `config.json` maps each tier to a model (see Models in `SKILL.md`).

## Pre-Execution Checkpoint

After `plan.md` and `todo.md` are finalized and before starting Wave 1:

1. **Verify all four files exist on disk:** `prd.md`, `plan.md`, `todo.md` (populated from the plan), and `findings.md` (at least a stub with its section headers). After the clear, `/structured-workflow-continue` resumes from these files alone, so nothing needed for execution may exist only in conversation history.
2. **Coverage check — both directions:** every task links to a PRD requirement (plan rule), AND every PRD requirement and success criterion is covered by at least one task. An uncovered requirement means the plan is incomplete — fix the plan, or move the item to Non-Goals with user approval.
3. **Ask the user to clear context.** Say: *"Plan is ready. I recommend clearing the context before execution — the plan files have everything I need, and it'll save tokens and keep context clean. After clearing, re-invoke `/structured-workflow-continue [name]` so I reload this skill and the plan files (a clear also unloads this skill). Clear when ready."*
4. **Do not begin execution until the user responds after clearing** (or explicitly declines to clear). Note that clearing the context is a user action (`/clear` in Claude Code) — you cannot run it yourself, and after a real clear you will only resume via `/structured-workflow-continue`.

## todo: Live Execution State

Create `todo.md` inside the plan directory as soon as the plan is approved — alongside `plan.md`, before the Pre-Execution Checkpoint. Populate `## Remaining` from the plan's tasks. This file is the crash-proof memory for session state.

```
# Todo — [Feature/Task Name]
Plan: [plan-name]
Last updated: [timestamp]
PRD: .plans/[plan-name]/prd.md
Plan file: .plans/[plan-name]/plan.md
Findings: .plans/[plan-name]/findings.md

## Current State
- Working on: Wave 2, Task 3 — [description]
- Last completed: Wave 1, Task 2 — [description]
- Branch: [branch name — omit if not using a dedicated branch]

## Completed
### Wave 1 — commit: [short-hash]
- [x] Task 1: [description] — no issues
- [x] Task 2: [description] — [any notes]

## Remaining
- [ ] Task 3: [description]
- [ ] Task 4: [description]

## Issues Encountered
- [what went wrong, what was tried, how it was resolved]
```

**Rules:**
- **Update after EVERY completed task** — not at the end of a wave, after every single task. This is non-negotiable.
- **Update before any risky operation** (large file changes, dependency modifications, migrations).
- **Record each wave's commit hash** under `## Completed` when the wave is committed. Recovery after a crash or compaction verifies against `git log` + these hashes — not against completion claims.
- Keep this file focused on execution state only. Codebase discoveries go in `findings.md`, not here.
- **`## Current State` holds its three lines only.** Each update replaces them. The history of closed waves lives under `## Completed`.
- **`## Remaining` holds one line per task:** the number and a title under 100 characters. The task text lives in `plan.md`.
- **On resumption after crash, compaction, or new session**, read `todo.md` FIRST, then `prd.md`, `plan.md`, and `findings.md`, before doing anything else.
- **Never rely on context memory for progress state.** If it's not in the file, it didn't happen.

## findings: Durable Codebase Knowledge

Create `findings.md` inside the plan directory at plan approval — a stub with the section headers below, alongside `plan.md` and `todo.md`. Discovery-phase learnings worth keeping go straight in. This is where you record everything learned about the codebase during work — things that are useful beyond the current task.

```
# Findings — [Feature/Task Name]
Plan: [plan-name]
Last updated: [timestamp]

## Codebase Observations
### [module or area]
- [Implicit dependencies discovered between modules]
- [Undocumented behavior or side effects]
- [Patterns or conventions found in the existing code]

## Technical Discoveries
- [How a specific system actually works vs. how it appears to work]
- [Performance characteristics, limitations, quirks]
- [Configuration or environment details that affect behavior]

## Decisions Made During Execution
- [Decision]: [Rationale] — discovered during [Task N]
- [Decision]: [Rationale] — discovered during [Task N]

## Warnings for Future Work
- [Things that look safe to change but aren't]
- [Areas with hidden coupling or fragile behavior]
- [Failed approaches and why they didn't work]
```

**Rules:**
- **Write findings to disk immediately when discovered** — do not hold them in context memory.
- Findings are durable knowledge. They stay relevant after the current task is complete and should be useful for future work on the same codebase.
- **Order by topic, never by time.** Each fact goes under the `###` heading of its module or area, one line per fact. No heading names a wave, a task or a commit; the wave history lives in `todo.md`.
- **Search before you add.** Find the heading of the area and extend it. Update a fact that changed; add no second one.
- A subagent searches `findings.md` for its task's file, class and area names before it starts, and reads the matching sections. So it does not re-discover known issues or repeat failed approaches.
- On plan completion, the `/structured-workflow-finish` skill will offer to archive findings into a persistent `findings-archive.md` so knowledge is not lost when the plan is cleaned up.
