---
name: structured-workflow
description: "Four-file development workflow (prd, plan, todo, findings) with a mandatory discovery phase, wave-based parallel execution by subagents, and persistent state tracking. Plans live in .plans/[name]/ directories so several can coexist. Started with /workflow:start and resumed with /workflow:continue."
---

# Structured Development Workflow

## Overview

This skill implements a four-file development workflow for any non-trivial task. It ensures thorough planning, clean task decomposition, persistent state tracking, and durable knowledge capture across sessions. Each plan lives in its own directory under `.plans/` so multiple plans can coexist.

**Plans root:** `.plans/` is resolved relative to the directory Claude was launched in (the current working directory). All commands create and look for plan directories at this same `.plans/`, so a plan is visible across the session regardless of which subfolder you happen to be working in. If that root is not under version control, treat the plan files on disk as the only copy.

**Claude Code features used:**
- **Subagents (Agent tool)** — required. Every plan task is executed by a subagent; the main session orchestrates.
- **Dynamic workflows (Workflow tool)** — optional. Preferred for waves of 3+ tasks when available; plain parallel subagent dispatch is the fallback.
- **AskUserQuestion** — optional. Used to pick between several plans; a plain question works too.
- **Plan mode** — optional. Discovery and PRD drafting are read-only work and fit plan mode well.

---

## Lock-In

The workflow is ACTIVE only when the user has explicitly started or resumed one — via `/workflow:start`, `/workflow:continue`, `/workflow:fix`, or an equivalent statement such as "we're continuing `<name>`". Do not activate it because `.plans/` contains folders; leftover directories are not a signal.

While active:

- **All work flows through the plan files.** No falling back to ad-hoc fixes or to default plan mode.
- **Bug reports, compilation errors, and user corrections during wave execution** are plan changes — add them to `plan.md`, fix them, update `todo.md` after each fix, log discoveries in `findings.md`. **After the last planned wave (stabilization phase)**, bugs are micro-tasks in `todo.md`'s `## Stabilization` section instead, handled via `/workflow:fix` — `prd.md`/`plan.md` are not re-hydrated for them.
- **`todo.md` is updated after every single completed task** — not in batches. Exception: when a wave executes as a single Workflow-tool invocation, the orchestrator updates `todo.md` once per wave from the returned per-task results (the workflow journal covers crash-safety inside the wave).
- **After context compaction**, re-read the plan files (todo.md → prd.md → plan.md → findings.md, per the selective hydration in `/workflow:continue`) before resuming execution.
- **Never silently exit the workflow.** If you think the plan is complete, say so and let the user decide.

---

## Pre-Planning: Discovery Phase

Before proposing ANY plan, you MUST understand the task deeply enough to write the PRD. Do not skip ahead to planning.

### How to discover — do your homework first
1. **Read the user's prompt carefully.** Extract everything they already told you — goal, scope, constraints, context.
2. **Read the project's knowledge base if one exists.** If the project's CLAUDE.md names architecture docs, ADRs, or a notes vault, read the relevant entries first — orientation, then the entries for the components being touched; use any dependency information they record to trace impact before planning changes to shared code.
3. **Grep the findings archive, never load it.** If `.plans/findings-archive.md` exists, search it with the Grep tool for the identifiers the task touches — module and library names, component, class and table names, hosts, package names — as one case-insensitive alternation (e.g. `OrderService|payments|stripe|orders_table`). Each bullet in that file is a single self-contained fact, so read only the matching lines. Lift the hits that constrain the work into the PRD: Gotchas and Non-Obvious Technical Facts become constraints, Active Warnings become known risks or pre-existing issues. Carry them into findings.md at plan approval. If a search returns more than ~40 lines, narrow the terms; do not read the whole file.
4. **Explore the codebase yourself.** Use the search tools you have (Grep, Glob, any code-index MCP server) to investigate the areas involved. Look at existing patterns, find related code, understand the current state.
5. **Fill in what you can.** Many questions about scope, conventions, architecture, and existing patterns are answerable from the code. Answer them yourself rather than asking the user.

### Identify modules
During exploration, sketch the major modules you will need to build or modify. For each module, note:
- What it does and its boundaries
- Whether it's new or a modification of existing code
- Whether it's a **deep module** (rich functionality behind a simple, testable interface) or shallow

Actively look for opportunities to extract deep modules that can be tested in isolation. These become natural task boundaries in the plan.

### Then ask only what you genuinely can't determine
- Do NOT display a checklist of generic questions.
- Do NOT ask about things you can look up in the code — if a question can be answered by exploring the codebase, explore the codebase instead.
- Ask focused, specific questions that arise from your investigation — things only the user knows (intent, priorities, business context, tradeoffs). For each, provide your recommended answer.
- Batch your questions into a single message. One round of questions, not a drip feed.
- If the plan will touch a project that carries a version number and ships as a package or deployable build, the new version number for each such project is one of the batched questions — a bump is owed whenever such a project ships a change, and the number is the user's call (see Release Sequence).
- If the user's prompt is detailed enough and your codebase investigation fills the gaps, you may have zero questions — go straight to the summary.
- When analyzing requirements, consider multiple relevant perspectives (security, performance, UX, architecture, testability) and use any skill or agent at your disposal to do so.

### Optional: deep design grill (only when the user asks for it)
For a high-stakes or wide-open design, the user may explicitly ask to be grilled (or invoke a grilling skill, if they have one installed). Only then, switch to a relentless one-question-at-a-time interview: walk down each branch of the design tree, resolving dependencies between decisions one by one, recommending an answer for each. This mode is opt-in — do NOT default to it. Without an explicit request, follow the batched single-message rule above.

### Before moving to the PRD
Summarize what you understood (from the prompt + your investigation) back to the user. Include:
- Your assumptions
- The module sketch — which modules will be built/modified and how they interact
Wait for confirmation before writing the PRD.

---

## Four-File System

Every plan produces four persistent files inside `.plans/[plan-name]/`. These are the source of truth — not context memory, not conversation history.

| File | Purpose | Created | Updated |
|------|---------|---------|---------|
| `prd.md` | What we're building and why — the contract | After discovery, before any code | Only if scope changes (with user approval) |
| `plan.md` | How we're building it — the task breakdown | After PRD is approved | As tasks are refined or split during execution |
| `todo.md` | Where we are right now — live execution state | At plan approval, alongside `plan.md` | After every single completed task |
| `findings.md` | What we've learned — durable codebase knowledge | At plan approval, as a stub | Whenever something is discovered about the codebase |

A fifth file, `handoff.md`, is created once when the last planned wave completes — see **Implementation Complete: Handoff & Stabilization**.

---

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
- [Conventions that override agent defaults — e.g. "one baseline migration, edited in place; never add incremental migrations before launch"]
- [Dead vocabulary: old term → current term (e.g. "customers → accounts"). Never reintroduce a dead concept in code, comments, names, or validation messages]
- [Never-do list for this plan — e.g. no TODO comments, no wave/plan references in code, no retry wrapper around service X]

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
- The User Stories and detailed Requirements sections are contract material for disk, not for context: after PRD approval the main session does not re-load them (`/workflow:continue` hydrates only Overview, Goals, Non-Goals, Standing Constraints & Dead Concepts, and Success Criteria). Subagents read the full PRD from disk; every subagent prompt reminds them the Standing Constraints section is binding.

---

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

### Wave 1 (parallel — no shared files)
- Task 1: [description] — files: `path/to/file` — agent: [model] — satisfies: [PRD requirement]
- Task 2: [description] — files: `path/to/file` — agent: [model] — satisfies: [PRD requirement]

### Wave 2 (parallel — depends on Wave 1)
- Task 3: [description] — files: `path/to/file` — agent: [model] — satisfies: [PRD requirement]
- Task 4: [description] — files: `path/to/file` — agent: [model] — satisfies: [PRD requirement]

### Wave 3 (sequential — integration)
- Task 5: [description] — files: `path/to/file` — agent: [model] — satisfies: [PRD requirement]

### Release (sequential — only when a versioned/published project is touched)
- Task 6: Release Sequence steps 1–6 for [project] — files: version file, consumer dependency file — agent: [model] — satisfies: [PRD requirement]

### Blocked / Parking Lot
(tasks that revealed unexpected complexity — revisit after discussion)
```

**Rules:**
- `plan.md` defines the tasks; it does not track completion. `todo.md` is the sole source of truth for task state — never tick anything off in `plan.md`.
- Tasks are pre-grouped into waves. Tasks within a wave can run in parallel. Waves run sequentially.
- Never put tasks that touch the same files in the same wave.
- If a task turns out bigger than expected during execution, split it before continuing — do not let tasks grow silently.
- Each task links back to a PRD requirement so nothing gets built that wasn't asked for.
- **Done-conditions must be runtime checks when the change is runtime-observable** ("endpoint returns 200 with expected shape", "page renders the new column") — never "compiles clean". Build success is compile-proof, not run-proof.
- **Assign the agent model at planning time.** Planning is when scope is clearest — do not defer this decision to execution. The `agent:` value is passed as the subagent's `model` (`sonnet`, `opus`, `haiku`, or `inherit`). The rubric below is the default recommendation; a project can replace it (for example with `inherit` everywhere) as long as the choice is made here, not at dispatch time:
  - **Faster tier (default `sonnet`)** — implementation whose instructions are complete enough that no judgment is needed (single module, files named, an existing pattern to follow, mechanically checkable done-condition). Also all verify agents.
  - **Stronger tier (default `opus`)** — judgment work: cross-cutting/integration, open design decisions, unfamiliar subsystems, public-contract or data-integrity surface. Also the wave reviewer and fix agents for cross-cutting bugs.
  - **Escalate, don't grind:** if a faster-tier task returns `blocked`/`needs-context` twice or fails its verify, re-dispatch the remainder on the stronger tier and log the escalation in `findings.md`.
  - Avoid the smallest tier (`haiku`) for code-changing tasks unless it has proven itself on this codebase.

---

## Pre-Execution Checkpoint

After `plan.md` and `todo.md` are finalized and before starting Wave 1:

1. **Verify all four files exist on disk:** `prd.md`, `plan.md`, `todo.md` (populated from the plan), and `findings.md` (at least a stub with its section headers). `/workflow:continue` validates all four — a missing file blocks resumption after the clear. Nothing needed for execution should exist only in conversation history.
2. **Coverage check — both directions:** every task links to a PRD requirement (plan rule), AND every PRD requirement and success criterion is covered by at least one task. An uncovered requirement means the plan is incomplete — fix the plan, or move the item to Non-Goals with user approval.
3. **Ask the user to clear context.** Say: *"Plan is ready. I recommend clearing context with `/clear` before execution — the plan files have everything I need, and it'll save tokens and keep context clean. After clearing, re-invoke `/workflow:continue [name]` so I reload this skill and the plan files (a clear also unloads this skill). Clear when ready."*
4. **Do not begin execution until the user responds after clearing** (or explicitly declines to clear). Note that `/clear` is a user action — you cannot run it yourself, and after a real clear you will only resume via `/workflow:continue`.

---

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
- **On resumption after crash, compaction, or new session**, read `todo.md` FIRST, then `prd.md`, `plan.md`, and `findings.md`, before doing anything else.
- **Never rely on context memory for progress state.** If it's not in the file, it didn't happen.

---

## findings: Durable Codebase Knowledge

Create `findings.md` inside the plan directory at plan approval — a stub with the section headers below, alongside `plan.md` and `todo.md`. Discovery-phase learnings worth keeping go straight in. This is where you record everything learned about the codebase during work — things that are useful beyond the current task.

```
# Findings — [Feature/Task Name]
Plan: [plan-name]
Last updated: [timestamp]

## Codebase Observations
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
- Subagents should read `findings.md` before starting their tasks so they don't re-discover known issues or repeat failed approaches.
- On plan completion, the `/workflow:finish` command will offer to archive findings into a persistent `findings-archive.md` so knowledge is not lost when the plan is cleaned up.

---

## Execution: Orchestrator Contract

During execution the main session is an **orchestrator**: it reads and writes the plan files, dispatches subagents, verifies their reports, and talks to the user. It does not implement.

- **Never edit source files from the main session.** Every task in `plan.md` is executed by a subagent. The only inline exception: fixups of ≤ ~10 lines discovered while verifying a wave. If you are about to call Edit/Write on a source file for anything larger, stop — that is a subagent's task.
- **Use the model assigned at planning time** (the task's `agent:` field). Do not silently run a task on the main model because dispatch feels like overhead — that is exactly how context bloats.
- **Delegate verification too.** Build/test verification for a wave runs in a subagent; the orchestrator reads its report, not raw build output.

### Delegation packet — paths, not pasted content

A subagent's prompt contains:

1. The plan directory path, with the instruction to Read `prd.md` and `findings.md` from disk in its own context
2. Its task text copied from `plan.md` (the only thing worth inlining)
3. The report contract below
4. The deviation rules below (implement agents)

Never paste `prd.md`/`findings.md` contents into a subagent prompt — the subagent reads them itself, and the main context never re-transmits them.

### Deviation rules — implement agents

- **Fix freely:** anything inside the task's own files needed to meet the done-condition.
- **Fix + report as deviation:** fixups of ≤ ~10 lines outside the task's files that the task cannot work without.
- **STOP — return `blocked`:** architectural change, new dependency/package, public-contract change (API/DTO/schema/migration) not named in the task, or scope growth beyond the task text. Describe what is needed; do not improvise.
- **Never:** git push, plan-file edits, or edits beyond the two fix rules above.

### Report contract

Subagents return a terse structured report: `status` — `done | done-with-concerns | needs-context | blocked` — plus files touched, the task's done-condition and how it was verified, new findings (if any), and deviations from the task as written. No full diffs, no file dumps. Any status other than `done` requires orchestrator attention before the wave closes.

**Only the orchestrator writes the plan files.** Subagents never edit `todo.md`/`findings.md` — the orchestrator ticks todos and applies reported findings. This prevents write races between parallel agents.

### Verify agent contract

The verify agent judges; it never fixes. It is read-only on source — if it can edit what it judges, "passed" is meaningless.

- Run the build and the full test suite for the affected projects.
- Check each done-condition against the **actual diff** — a symbol existing is not proof it is wired (check registration/dependency injection, call sites, routes).
- Stubs, TODOs, or not-implemented placeholders in delivered paths are failures.
- Goal-backward: the task must deliver its stated purpose, not just its artifacts.
- Verdict: `passed | gaps_found | needs-human`, plus a terse gap list (what is missing, where). On `gaps_found` the orchestrator dispatches fix agents — a wave never closes on open gaps.
- Default to the faster tier — these checks are mechanical; judgment lives in the wave review gate.

### Executing a wave with the Workflow tool (optional; preferred for 3+ tasks)

When Claude Code's dynamic workflows (the Workflow tool) are available in the session, execute a wave of 3 or more tasks as a single Workflow tool invocation instead of hand-dispatching agents. Starting or continuing a plan through this skill counts as the user's request for multi-agent orchestration; depending on the permission mode, Claude Code may still ask the user to approve each run. If workflows are unavailable or disabled, dispatch the wave's tasks as parallel Agent-tool subagents with the same packet and contracts.

- Script shape: `pipeline(tasks, implement, verify)` — each task runs an implement agent (`model` from the task's `agent:` field) then a verify agent; return schema-validated per-task results matching the report contract. The implement agent carries the deviation rules; the verify agent follows the verify agent contract. The wave review gate runs once after the pipeline returns, before the wave closes.
- Agents receive the plan directory path and read `prd.md`/`findings.md` themselves.
- Wave tasks touch disjoint files by design — no worktree isolation needed.
- When the workflow returns, the orchestrator updates `todo.md` (per-task granularity) and `findings.md` from the structured results, then verifies the wave. Under this mode the todo update happens per-wave rather than per-task; that is acceptable because the workflow journal covers crash-safety inside the wave.
- Workflow agents cannot ask the user questions mid-run. That is fine — waves are pre-approved by design. Anything needing a user decision stays in the main session, between waves.
- For 1–2-task waves, plain Agent-tool dispatch (same packet and report contract) is fine — a workflow script is overhead there.

### Wave discipline

- **After each wave completes**, verify results before starting the next wave — do not blindly chain waves
- **Runtime smoke-gate:** a wave is complete only when its vertical slice has been exercised at runtime (endpoint called, page loaded, migration run against a scratch database) — run or dispatch this check after the build gate; a clean build alone never closes a wave. If the environment makes runtime verification impossible, report the wave as "runtime-unverified: <reason>" — never silently close it as done
- **Wave review gate:** after the build and smoke gates pass, dispatch ONE read-only reviewer (fresh context, stronger tier) with the wave diff, the wave's task list, and a pointer to the PRD's Standing Constraints. Two blocking verdicts: (a) **spec compliance** — the wave delivers what its tasks say and nothing beyond; (b) **code quality** — conventions, Standing Constraints & dead concepts, obvious defects. It returns severity-ranked findings, no diffs. The orchestrator dispatches fix agents for defects and surfaces judgment calls to the user — the user reads findings, not raw diffs
- **Use RAIL loops** (Read → Act → Inspect → Loop) within each task: make a change, verify it works, then move on
- **After each wave**, update `todo.md` and `findings.md` with results and discoveries — including the wave's commit hash in `todo.md` — before dispatching the next wave

---

## Context Management

- **Never hold discoverable knowledge in context.** If you learn something about the codebase, it goes in `findings.md`. If you complete a task, it goes in `todo.md`. Context is for active reasoning, files are for state.
- **If context is getting heavy**, proactively warn before quality degrades. Suggest a checkpoint: summarize current state, what's left, and what needs to be communicated after compaction to resume cleanly.
- **End of a wave is a zero-loss clear point.** Once `todo.md` and `findings.md` are updated and the wave is committed, all state is on disk. If context is heavy, offer the user: `/clear` now, then `/workflow:continue [name]` to resume at the next wave.
- **On compaction or restart**, read the plan's four files in this order to re-orient: `todo.md` → `prd.md` → `plan.md` → `findings.md`. Do not ask the user to re-explain anything that's already in these files.

---

## Error Handling & Adaptation

- **If a task fails or reveals unexpected complexity**, stop. Do not power through. Log the issue in `todo.md`, record what was learned in `findings.md`, move the task to "Blocked" in `plan.md`, and inform the user.
- **If the plan needs to change mid-execution**, propose the change explicitly. Do not silently reinterpret the plan.
- **If requirements need to change**, update the PRD first with user approval, then adjust the plan.
- **Never repeat a failed approach.** Check `findings.md` before attempting any fix to see if it's already been tried.
- **If tests break from a task**, fix them as part of that task — do not defer test fixes to later.

---

## Implementation Complete: Handoff & Stabilization

Bugs and adjustments almost always follow the last planned wave. Do not keep the full workflow hydrated for that phase, and do not jump straight to `/workflow:finish`.

When the last planned wave is verified:

1. **Write `handoff.md`** in the plan directory — one page, no more: what was built, a file map of the touched areas, how to run/verify it, known rough edges. This replaces `prd.md`/`plan.md` as the orientation doc for fixes.
2. **Enter stabilization.** From here on, bug reports and adjustments are appended as micro-tasks to a `## Stabilization` section in `todo.md` (create it on first use) — not to `plan.md`. During wave execution bugs are plan changes; after the last wave they are stabilization tasks.
3. **Fix thin.** The main session holds only todo.md's Current State + Stabilization list, plus `findings.md` and `handoff.md` — never the full four files. Each bug is dispatched to a single fix agent (faster tier by default; stronger tier for cross-cutting bugs) that receives the bug text + the plan directory path and reads `handoff.md`/`findings.md` — and PRD sections only if needed — in its own context. The orchestrator verifies the report, ticks the todo, and records new findings.
4. After a `/clear`, resume this phase with `/workflow:fix [name] <bug>` — it hydrates only the stabilization slice, never the full four files.
5. When stabilization goes quiet, run the **Release Sequence** below if the plan touches a versioned project, then `/workflow:finish` as usual. `handoff.md` is deleted with the rest of the plan directory (findings are archived per the finish flow).

---

## Release Sequence (versioned libraries and apps)

Applies to every plan that touches a project carrying a version number and shipped as a package or a deployable build. Run it after stabilization goes quiet and before the merge, one project at a time, bottom-up through the dependency chain (a library before its consumers). The order is fixed; nothing merges before step 6.

"Local-source link" below means the ecosystem's way of making a consumer build against a library's working tree instead of the published package — for example a workspace or path dependency, `npm link`, `pip install -e`, a Cargo `[patch]` section, or a project-reference toggle.

1. **Bump** → verify: the new version is committed on the feature branch. The number is the user's decision, collected in the discovery questions — never invented, never left as a follow-up.
2. **Switch consumers to source.** Record the consumer's current local-source-link state, then point it at the library's working tree → verify: the consumer resolves the local source, not the published package.
3. **Test on source.** Run the plan's full runtime verification through the consumer → verify: smoke gate and review gate pass. Then hand the user the exact publish command and wait for the go.
4. **User publishes.** Publishing runs only on the user's explicit go for that exact command. Precondition: the publishing project's OWN local-source links are off — packing while linked can record an unpublished working-tree version as a package dependency, which may not exist on the registry → verify: the user confirms the publish.
5. **Restore consumers to the package.** Put the consumer's local-source links back to the state recorded in step 2 (restore, do not blank), bump its pinned dependency version to the number from step 1, restore dependencies, build, and re-run the step-3 verification against the package → verify: the build resolves the published version and the same checks pass. Commit the pin bump. This is the only proof that what was published equals what was tested.
6. **Merge** into the main branch → verify: the merged library commit is the commit that was packed — no commits land on the library branch between steps 4 and 6; the consumer branch carries only the step-5 pin bump.

For a chain (core library → component library → app), finish 1–6 for the lowest library, then treat the next level up as the library.

---

## Concurrent Plans

Multiple plans can exist simultaneously in `.plans/`. When working on a plan, be aware that other plans may be active in the same project. Rules:

- **Never modify files that are listed in another active plan's task list** without informing the user of the conflict.
- When starting a new plan, check `.plans/` for existing plans and mention them to the user.
- Each plan's files are fully self-contained within its directory — do not cross-reference files between plans.
