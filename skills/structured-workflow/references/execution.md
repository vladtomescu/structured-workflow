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
- **Crash markers:** the Workflow journal resumes only within the same session, so a crash or restart loses it. When a task's verify agent passes, it writes `.plans/[name]/done/task-<N>.md` holding one line: the task's result. These are plan files, so the verify agent stays read-only on source.
- When the workflow returns, the orchestrator updates `todo.md` (per-task granularity) and `findings.md` from the structured results, deletes `done/`, then verifies the wave. Under this mode the todo update happens per-wave rather than per-task; the crash markers cover the wave until then.
- Workflow agents cannot ask the user questions mid-run. That is fine — waves are pre-approved by design. Anything needing a user decision stays in the main session, between waves.
- For 1–2-task waves, plain Agent-tool dispatch (same packet and report contract) is fine — a workflow script is overhead there.

### Wave discipline

- **After each wave completes**, verify results before starting the next wave — do not blindly chain waves
- **Runtime smoke-gate:** a wave is complete only when its vertical slice has been exercised at runtime (endpoint called, page loaded, migration run against a scratch database) — run or dispatch this check after the build gate; a clean build alone never closes a wave. If the environment makes runtime verification impossible, report the wave as "runtime-unverified: <reason>" — never silently close it as done
- **Test runs:** run the full suite once per verify or fix round. Repeat it only to chase a failure that actually occurred. Exception: when a wave changes concurrent or timing-dependent code, run the suite three times before the wave closes.
- **Wave review gate:** after the build and smoke gates pass, dispatch ONE read-only reviewer (fresh context, stronger tier) with the wave diff, the wave's task list, and a pointer to the PRD's Standing Constraints. Two blocking verdicts: (a) **spec compliance** — the wave delivers what its tasks say and nothing beyond; (b) **code quality** — conventions, Standing Constraints & dead concepts, obvious defects. It returns severity-ranked findings, no diffs. The orchestrator dispatches fix agents only for blocking findings, and surfaces judgment calls to the user — the user reads findings, not raw diffs. A finding is blocking when it breaks a done condition or a Standing Constraint, or risks data loss, secrets, a push, a merge or a deletion. Every other finding goes to `## Follow-ups` in `plan.md`, with no fix agent.
- **After each wave**, update `todo.md` and `findings.md` with results and discoveries — including the wave's commit hash in `todo.md` — before dispatching the next wave
