## Execution: Orchestrator Contract

During execution the main session is an **orchestrator**: it reads and writes the plan files, dispatches subagents, verifies their reports, and talks to the user. It does not implement.

- **Never edit source files from the main session.** Every task in `plan.md` is executed by a subagent. The only inline exception: fixups of ≤ ~10 lines discovered while verifying a wave. If you are about to call Edit/Write on a source file for anything larger, stop — that is a subagent's task.
- **Use the tier assigned at planning time** (the task's `agent:` field), with the model that `config.json` gives it. Do not silently run a task on the main model because dispatch feels like overhead — that is exactly how context bloats.
- **Delegate verification too.** Build/test verification for a wave runs in a subagent; the orchestrator reads its report, not raw build output.

### Delegation packet — paths, not pasted content

A subagent's prompt contains:

1. The plan directory path, with the reading rules below
2. Its task text copied from `plan.md`
3. The PRD's "Standing Constraints & Dead Concepts" section, copied whole. A binding rule must reach the agent by itself; an instruction to read it is not enough.
4. The `files:` lists of the wave's other tasks, so the agent knows which files are not its own
5. The report contract below
6. The deviation rules and the shell rules below (implement agents)

Reading rules for the subagent, in its own context:

- From `prd.md`: Overview, Goals, Non-Goals, and the requirements its task names in `satisfies:`.
- From `findings.md`: search for the task's file, class and area names, and read the matching sections. Read a file under 200 lines whole.

Paste nothing else from `prd.md` or `findings.md` into a subagent prompt — the subagent reads the rest itself, and the main context never re-transmits it.

### Deviation rules — implement agents

- **Fix freely:** anything inside the task's own files needed to meet the done-condition.
- **Fix + report as deviation:** fixups of ≤ ~10 lines outside the task's files that the task cannot work without. Never in a file that another task of the wave owns.
- **Another task's build error is not yours:** when a build fails in a file of another task, that task is still at work. Build again, and report the error if it stays. Never edit that file.
- **Tests:** build the task's own projects and run only the tests of the classes the task changed. Never run the full suite; the wave verify agent runs it once.
- **STOP — return `blocked`:** architectural change, new dependency/package, public-contract change (API/DTO/schema/migration) not named in the task, or scope growth beyond the task text. Describe what is needed; do not improvise.
- **Never:** git push, plan-file edits, or edits beyond the two fix rules above.

### Shell commands — all agents

- Chain a build and its tests in one shell call.
- Run a command that may pass 5 minutes in the background, and wait for its completion notice. A foreground run that hits the time limit is lost, so never start a full suite in the foreground.
- When no notice arrives, wait with one bounded call. Never poll in a sleep loop.

### Report contract

Subagents return a terse structured report: `status` — `done | done-with-concerns | needs-context | blocked` — plus files touched, the task's done-condition and how it was verified, new findings (if any), and deviations from the task as written. No full diffs, no file dumps. Any status other than `done` requires orchestrator attention before the wave closes.

**Only the orchestrator writes the plan files.** Subagents never edit `todo.md`/`findings.md` — the orchestrator ticks todos and applies reported findings. This prevents write races between parallel agents.

### Verify agent contract

The verify agent judges; it never fixes. It is read-only on source — if it can edit what it judges, "passed" is meaningless.

Two verify agents exist, and only one of them runs the full suite:

- **Task verify agent** (one per task): build the task's projects and run only the tests of the classes the task changed. Never run the full suite. It applies the checks below to its task.
- **Wave verify agent** (one per wave): run the full build and the full test suite once, alone, after every task chain of the wave has ended and no task is `not-started`. It reports each failing test with the task that owns the failing class.

Checks of the task verify agent:

- Check each done-condition against the **actual diff** — a symbol existing is not proof it is wired (check registration/DI, call sites, routes).
- Stubs, TODOs, or NotImplemented in delivered paths are failures.
- Goal-backward: the task must deliver its stated purpose, not just its artifacts.
- Verdict: `passed | gaps_found | needs-human`, plus a terse gap list (what is missing, where). On `gaps_found` the orchestrator dispatches fix agents — a wave never closes on open gaps.
- Default tier `standard` — these checks are mechanical; judgment lives in the wave review gate.

### Executing a wave as one pipeline (preferred for 3+ tasks)

Some harnesses have a tool that runs a scripted multi-agent pipeline (in Claude Code: the Workflow tool). When yours has one, execute a wave of 3 or more tasks as a single pipeline invocation instead of hand-dispatching agents. Invocation via this skill counts as the user's opt-in to multi-agent orchestration. When it has none, dispatch the subagents by hand for every wave, with the same packet, the same `after:` order and the same report contract.

- Script shape: one chain per task. A task first waits for the tasks in its `after:`, so a task with no `after:` starts at once. A task whose dependency did not pass does not start, and the script returns it as `not-started`. Once fix agents have closed the gap and the failed task passes its task verify, the orchestrator runs the `not-started` tasks in their `after:` order. In its chain each task runs an implement agent (the model of the tier in the task's `agent:` field) then a task verify agent; return schema-validated per-task results matching the report contract. The implement agent carries the deviation rules; the task verify agent follows the verify agent contract. The wave verify agent runs once after the pipeline returns. The wave review gate runs once after the pipeline returns, before the wave closes.
- Agents receive the delegation packet above and follow its reading rules.
- Tasks that run at the same time touch disjoint files, because a shared file needs an `after:` — no worktree isolation needed.
- **Crash markers:** a pipeline's journal resumes only within the same session, so a crash or restart loses it. When a task's verify agent passes, it writes `.plans/[name]/done/task-<N>.md` holding one line: the task's result. These are plan files, so the verify agent stays read-only on source.
- When the pipeline returns, the orchestrator updates `todo.md` (per-task granularity) and `findings.md` from the structured results, deletes `done/`, then verifies the wave.
- Pipeline agents cannot ask the user questions mid-run. That is fine — waves are pre-approved by design. Anything needing a user decision stays in the main session, between waves.
- For 1–2-task waves, plain subagent dispatch (same packet, same `after:` order and same report contract) is fine — a pipeline script is overhead there.

### Wave discipline

- **After each wave completes**, verify results before starting the next wave — do not blindly chain waves
- **Runtime smoke-gate:** a wave is complete only when its vertical slice has been exercised at runtime (endpoint called, page loaded, migrator run against a scratch DB) — run or dispatch this check after the build gate; "builds 0/0" alone never closes a wave. If the environment makes runtime verification impossible, report the wave as "runtime-unverified: <reason>" — never silently close it as done
- **Test runs:** the wave verify agent runs the full suite once per wave verify or fix round. No implement agent and no task verify agent runs it. Repeat it only to chase a failure that actually occurred. Exception: when a wave changes concurrent or timing-dependent code, run the suite three times before the wave closes.
- **Wave review gate:** after the build and smoke gates pass, dispatch ONE read-only reviewer (fresh context, tier `strong`) with the wave diff, the wave's task list, and a pointer to the PRD's Standing Constraints. Two blocking verdicts: (a) **spec compliance** — the wave delivers what its tasks say and nothing beyond; (b) **code quality** — conventions, Standing Constraints & dead concepts, obvious defects. It returns severity-ranked findings, no diffs. The orchestrator dispatches fix agents only for blocking findings, and surfaces judgment calls to the user — the user reads findings, not raw diffs. A finding is blocking when it breaks a done condition or a Standing Constraint, or risks data loss, secrets, a push, a merge or a deletion. Every other finding goes to `## Follow-ups` in `plan.md`, with no fix agent. The reviewer also marks a finding `checkable` when a tool could catch it next time, and names the mechanism: a lint or analyzer rule, a test or a hook. The orchestrator writes each checkable finding to `## Follow-ups` as `check: [rule] — [mechanism]`. No agent adds the check.
- **After each wave**, update `todo.md` and `findings.md` with results and discoveries — including the wave's commit hash in `todo.md` — before dispatching the next wave
