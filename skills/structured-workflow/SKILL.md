---
name: structured-workflow
description: "Four-file development workflow (prd, plan, todo, findings) for big features that need several waves and gates, with a mandatory discovery phase, wave-based parallel execution by subagents, and persistent state tracking. Plans live in .plans/[name]/ directories so several can coexist. Started with /workflow:start and resumed with /workflow:continue."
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

## Read by Phase

This file holds the rules that apply in every phase. Read the matching reference file, relative to this skill's folder, before you start a phase.

| Phase | File |
|-------|------|
| Discovery | `references/discovery.md` |
| PRD, plan, todo and findings: file formats, rules and the Pre-Execution Checkpoint | `references/plan-files.md` |
| Wave execution: Orchestrator Contract, subagent packets and contracts, wave discipline | `references/execution.md` |
| After the last wave: Handoff, Stabilization and the Release Sequence | `references/handoff-and-release.md` |

## Four-File System

Every plan produces four persistent files inside `.plans/[plan-name]/`. These are the source of truth — not context memory, not conversation history.

| File | Purpose | Created | Updated |
|------|---------|---------|---------|
| `prd.md` | What we're building and why — the contract | After discovery, before any code | Only if scope changes (with user approval) |
| `plan.md` | How we're building it — the task breakdown | After PRD is approved | As tasks are refined or split during execution |
| `todo.md` | Where we are right now — live execution state | At plan approval, alongside `plan.md` | After every single completed task |
| `findings.md` | What we've learned — durable codebase knowledge | At plan approval, as a stub | Whenever something is discovered about the codebase |

A fifth file, `handoff.md`, is created once when the last planned wave completes — see **Implementation Complete: Handoff & Stabilization**.

A sixth file, `time.md`, records the workflow's active time from the moment the plan directory exists — see **Time Tracking**.

## Time Tracking

`time.md` lets the user compare the workflow's estimates with its active time. Create it together with `.plans/[name]/`. `scripts/workflow-time.ps1` in this skill's folder reads it (it needs PowerShell 7). Only the orchestrator writes it.

```
# Time — [plan-name]
Estimate (PRD): [hours] h — [one-line basis]
Estimate (plan): [hours] h — [one-line basis]
Estimate (Wave 1): [hours] h
Estimate (Wave 2): [hours] h

- Discovery: start 2026-11-09T10:02:11Z · pause 2026-11-09T10:40:05Z question · resume 2026-11-09T10:52:30Z · end 2026-11-09T11:30:00Z
- PRD: start 2026-11-09T11:30:00Z · end 2026-11-09T12:10:00Z
- Plan: start ... · end ...
- Wave 1: start ... · pause ... usage limit · resume ... · end ...
- Fix: [bug in a few words]: start ... · end ...
```

- **One line per phase:** Discovery, PRD, Plan, each `Wave N`, and each stabilization fix as `Fix: [bug in a few words]`. Add the line when the phase starts, and append each later stamp to that same line.
- **Stamps come from the clock.** Run `date -u +%FT%TZ` (PowerShell: `[DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')`) and copy its output. Never write a time from memory.
- **Stamp words:** `start`, `pause <reason>`, `resume`, `end`, separated by ` · `. A line holds any number of pause and resume pairs.
- **Questions.** Before you end a turn to wait for the user's answer, append `pause <time> question`. When the answer arrives, append `resume <time>` before anything else. A gate approval is a question too, so a phase line ends only after its approval arrives. The script counts each question pause up to 30 minutes, because the user thinks and discusses while it runs.
- **Other pauses count zero:** `stopped` (the user stops the work or the session ends), `usage limit`, `other work`.
- **A wave is one line.** It starts when its first task is dispatched and ends when its last task is verified. Parallel tasks get no lines of their own, so the wave counts its wall time once.
- **Between phases nothing counts**, for example the wait before the user says go for the next wave.
- **Estimates.** At PRD approval, write `Estimate (PRD)` for the whole workflow. At plan approval, write `Estimate (Wave N)` for each wave, then `Estimate (plan)` for the whole workflow: the waves plus discovery, PRD, planning and stabilization. A wave added or split later gets its own estimate line when it enters `plan.md`; the earlier lines stay as they were. An estimate is the user's realistic total hours with AI help, including review, tests and replies. Use the project's estimation convention when its CLAUDE.md or knowledge base names one.

## Lock-In

The workflow is ACTIVE only when the user has explicitly started or resumed one — via `/workflow:start`, `/workflow:continue`, `/workflow:fix`, or an equivalent statement such as "we're continuing `<name>`". Do not activate it because `.plans/` contains folders; leftover directories are not a signal.

While active:

- **All work flows through the plan files.** No falling back to ad-hoc fixes or to default plan mode.
- **Bug reports, compilation errors, and user corrections during wave execution** are plan changes — add them to `plan.md`, fix them, update `todo.md` after each fix, log discoveries in `findings.md`. **After the last planned wave (stabilization phase)**, bugs are micro-tasks in `todo.md`'s `## Stabilization` section instead, handled via `/workflow:fix` — `prd.md`/`plan.md` are not re-hydrated for them.
- **`todo.md` is updated after every single completed task** — not in batches. Exception: when a wave executes as a single Workflow-tool invocation, the orchestrator updates `todo.md` once per wave from the returned per-task results; the `done/` crash markers cover the wave until then.
- **After context compaction**, re-read the plan files (todo.md → prd.md → plan.md → findings.md, per the selective hydration in `/workflow:continue`) before resuming execution.
- **Never silently exit the workflow.** If you think the plan is complete, say so and let the user decide.

## Context Management

- **Never hold discoverable knowledge in context.** If you learn something about the codebase, it goes in `findings.md`. If you complete a task, it goes in `todo.md`. Context is for active reasoning, files are for state.
- **If context is getting heavy**, proactively warn before quality degrades. Suggest a checkpoint: summarize current state, what's left, and what needs to be communicated after compaction to resume cleanly.
- **End of a wave is a zero-loss clear point.** Once `todo.md` and `findings.md` are updated and the wave is committed, all state is on disk. If context is heavy, offer the user: `/clear` now, then `/workflow:continue [name]` to resume at the next wave.
- **On compaction or restart**, read the plan's four files in this order to re-orient: `todo.md` → `prd.md` → `plan.md` → `findings.md`. Do not ask the user to re-explain anything that's already in these files.

## Error Handling & Adaptation

- **If a task fails or reveals unexpected complexity**, stop. Do not power through. Log the issue in `todo.md`, record what was learned in `findings.md`, move the task to "Blocked" in `plan.md`, and inform the user.
- **If the plan needs to change mid-execution**, propose the change explicitly. Do not silently reinterpret the plan.
- **If requirements need to change**, update the PRD first with user approval, then adjust the plan.
- **Never repeat a failed approach.** Check `findings.md` before attempting any fix to see if it's already been tried.
- **If tests break from a task**, fix them as part of that task — do not defer test fixes to later.

## Concurrent Plans

Multiple plans can exist simultaneously in `.plans/`. When working on a plan, be aware that other plans may be active in the same project. Rules:

- **Never modify files that are listed in another active plan's task list** without informing the user of the conflict.
- When starting a new plan, check `.plans/` for existing plans and mention them to the user.
- Each plan's files are fully self-contained within its directory — do not cross-reference files between plans.
