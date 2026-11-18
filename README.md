# claude-structured-workflow

A Claude Code plugin that runs long, multi-session work through four plan files on disk instead of through the conversation.

## The problem

Agent work that spans many hours or several sessions loses state. Context compaction drops details, `/clear` drops everything, and a new session starts from nothing. The usual symptoms: the agent re-discovers facts it already learned, repeats an approach that already failed, forgets which tasks are done, quietly expands scope, or marks work complete because it compiled.

This plugin moves that state into files under `.plans/<name>/`. The PRD is the contract, the plan is the task list, `todo.md` is the live progress record, and `findings.md` holds what was learned. After a compaction or a `/clear`, `/workflow:continue <name>` reloads only the slices the orchestrator needs and carries on from the recorded state.

Execution is delegated. The main session acts as an orchestrator: it dispatches each task to a subagent, verifies the report, and updates the files. Source edits happen in subagents, so the main context stays small enough to last a whole plan.

## Phases

1. **Discovery.** Read the prompt, grep the findings archive, explore the code, sketch the modules. Ask one batched round of questions, each with a recommended answer. Summarize assumptions and wait for confirmation.
2. **PRD.** Write `prd.md` (goals, non-goals, standing constraints, user stories, requirements, success criteria). Unresolved points are marked `[NEEDS CLARIFICATION: …]`. Wait for approval.
3. **Plan.** Write `plan.md`: small tasks grouped into waves of vertical slices. Tasks in one wave touch disjoint files and can run in parallel. Each task names its files, its model tier and the PRD requirement it satisfies. Create `todo.md` and a `findings.md` stub.
4. **Pre-execution checkpoint.** Check that all four files exist and that coverage holds in both directions (every task maps to a requirement, every requirement to a task). Recommend `/clear`, then `/workflow:continue`.
5. **Execution, wave by wave.** Implement and verify agents per task (optionally as one Workflow-tool pipeline per wave), then a runtime smoke check, then a read-only review of the wave diff. Update `todo.md` and `findings.md`, commit, record the commit hash.
6. **Handoff and stabilization.** After the last wave, write a one-page `handoff.md`. Later bugs become micro-tasks under `## Stabilization` in `todo.md` and are fixed with `/workflow:fix`, which never reloads the PRD or plan.
7. **Release (only for versioned packages or builds).** A fixed six-step order: bump, test consumers against local source, user publishes, switch consumers back to the published package and re-test, then merge.
8. **Finish.** Optionally archive findings to `.plans/findings-archive.md`, then delete or archive the plan directory.

## Commands

| Command | What it does |
|---|---|
| `/workflow:start [name]` | Create `.plans/<name>/` and begin discovery. If the plan exists, resume it instead. |
| `/workflow:continue [name]` | Resume a plan: validate its files, load the orchestration slice (full `todo.md` and `findings.md`, selected PRD sections, current and next wave), report state, wait for direction. |
| `/workflow:autopilot` | Run the remaining waves without routine check-ins. Stops only when done, on a plan gap, or before a destructive action outside the plan. Requires a plan loaded with `/workflow:continue`. |
| `/workflow:fix [name] <bug>` | Stabilization-phase fix: log the bug in `todo.md`, dispatch one fix agent, verify, record findings. Loads only `todo.md`'s state, `findings.md` and `handoff.md`. |
| `/workflow:status` | Read-only: current wave, progress and last update for each plan. |
| `/workflow:list` | Read-only: table of plans with progress and a one-line description. |
| `/workflow:finish [name]` | Verify completion, optionally archive findings, then delete or archive the plan directory after explicit confirmation. |
| `/workflow:compact-archive [--dry-run]` | Distill `.plans/findings-archive.md` into gotchas, patterns, warnings and facts; backs up first. |

The method itself is the skill `/workflow:structured-workflow`. The commands load it; you rarely need to call it directly. Its `SKILL.md` holds the rules that apply in every phase. Four files under `references/` hold the rules for one phase each, and the orchestrator reads a reference file only when that phase starts.

## Files under `.plans/<name>/`

```
.plans/
├── findings-archive.md        # cross-plan archive, appended by /workflow:finish (optional)
└── add-auth-endpoints/
    ├── prd.md                 # the contract: what and why
    ├── plan.md                # the task breakdown, grouped into waves
    ├── todo.md                # live execution state
    ├── findings.md            # durable knowledge learned during the work
    ├── time.md                # estimates and time stamps per phase
    └── handoff.md             # written after the last wave; orientation for fixes
```

| File | Purpose | Written |
|---|---|---|
| `prd.md` | Overview, goals, non-goals, standing constraints and dead vocabulary, user stories, requirements, testing and design decisions, risks, success criteria. Anything not in it is out of scope. | After discovery; changed only with approval. |
| `plan.md` | Architectural decisions and the wave-by-wave task list, each task with files, model tier and the requirement it satisfies. Does not track completion. | After PRD approval; refined when tasks are split. |
| `todo.md` | Current state, completed tasks with each wave's commit hash, remaining tasks, issues, and later a `## Stabilization` list. The only record of progress. | After every completed task. |
| `findings.md` | Codebase observations, technical discoveries, decisions made during execution, warnings. Subagents read it before starting so they do not repeat failed approaches. | As soon as something is learned. |
| `handoff.md` | One page: what was built, file map, how to run and verify, known rough edges. | Once, after the last planned wave. |
| `time.md` | The PRD estimate, the plan estimate, one estimate per wave, and one line of time stamps per phase. | When a phase starts, pauses, resumes or ends. |

## Time tracking

`time.md` lets you compare the estimates with the time the work took. The orchestrator stamps each phase from the system clock: `start`, `pause <reason>`, `resume` and `end`. A pause for a question counts up to 30 minutes, because you think while it runs. Every other pause counts zero, and so does the wait between phases.

`skills/structured-workflow/scripts/workflow-time.ps1` reads the file and prints the active hours per phase next to the estimates. `/workflow:finish` runs it and appends the totals to `.plans/time-log.jsonl`, which outlives the plan directory.

```text
pwsh ./skills/structured-workflow/scripts/workflow-time.ps1 -PlanFolder .plans/add-rate-limiting
```

A plan directory can also hold supporting material of your own, such as design notes or saved workflow scripts; the commands ignore anything they do not know.

Only the orchestrator writes these files. Subagents read `prd.md` and `findings.md` from disk and return a structured report (`done`, `done-with-concerns`, `needs-context` or `blocked`, plus files touched, how the done-condition was verified, findings and deviations).

## Example run

```text
> /workflow:start add-rate-limiting
  (describe the task)
  Claude explores the code, asks three questions with recommended answers,
  summarizes assumptions and a module sketch.
> yes, go ahead
  Claude writes prd.md with one [NEEDS CLARIFICATION] about per-user vs per-IP limits.
> per API key
  Claude marks the PRD approved, writes plan.md (3 waves, 7 tasks), todo.md and
  findings.md, checks coverage, and recommends /clear.
> /clear
> /workflow:continue add-rate-limiting
  Claude loads the orchestration slice and reports "0/7 done, next: Wave 1".
> run wave 1
  Two implement agents and two verify agents run in parallel; a smoke check hits
  the endpoint; a reviewer checks the diff. todo.md gets the ticks and the commit hash.
> /workflow:autopilot
  Waves 2 and 3 run without check-ins; Claude writes handoff.md and stops.
  (next day, after testing)
> /workflow:fix add-rate-limiting 429 responses are missing the Retry-After header
> /workflow:finish add-rate-limiting
```

## Install

From the marketplace in this repository:

```text
/plugin marketplace add vladtomescu/claude-structured-workflow
/plugin install workflow@claude-structured-workflow
```

Run `/reload-plugins` if the install summary asks for it. The commands then appear as `/workflow:start`, `/workflow:continue` and so on.

To try it without installing, clone the repository and start Claude Code with the plugin directory:

```text
git clone https://github.com/vladtomescu/claude-structured-workflow.git
claude --plugin-dir ./claude-structured-workflow
```

Manual copy, without the plugin system: copy `skills/structured-workflow/` to `~/.claude/skills/structured-workflow/`, and copy each of the other `skills/<command>/SKILL.md` files to `~/.claude/commands/workflow/<command>.md`. Nested command folders are namespaced with a colon, so the commands keep the `/workflow:<command>` names. In the copied command files, replace `${CLAUDE_PLUGIN_ROOT}/skills/structured-workflow` with `~/.claude/skills/structured-workflow` and `${CLAUDE_PLUGIN_ROOT}/skills/continue/SKILL.md` with `~/.claude/commands/workflow/continue.md`, because that variable is only set for plugins.

### Customizing the method per project

The commands look for `.claude/skills/structured-workflow/SKILL.md` in the project first and use the plugin's copy only if it is missing. Copy the plugin's whole `skills/structured-workflow/` folder there (`SKILL.md`, `references/` and `scripts/`) to change the method for one repository, for example to replace the model-tier rubric or drop the release sequence.

## Requirements

- Claude Code with plugin support and the Agent tool (subagents). Every plan task runs in a subagent.
- Git, for per-wave commits and the commit hashes recorded in `todo.md`. The plan files themselves do not need to be tracked.
- Optional: dynamic workflows (the Workflow tool). When available, waves of three or more tasks run as one pipeline; otherwise the orchestrator dispatches subagents in parallel. Workflows may need to be enabled in `/config` on some plans, and your permission mode decides whether each run asks for approval.
- Optional: plan mode for discovery and PRD drafting, and `AskUserQuestion` for choosing between plans.
- Optional: PowerShell 7 (`pwsh`) for the time report. Without it, `time.md` is still written and `/workflow:finish` skips the report.

## Recommended CLAUDE.md snippet

The skill carries its own lock-in rules, but they only apply once it is loaded. Adding these rules to `~/.claude/CLAUDE.md` or a project `CLAUDE.md` keeps the behaviour consistent in sessions where the skill has not been loaded yet, for example straight after a compaction.

```markdown
## Planning and tracking
- For non-trivial tasks (3+ steps), present a plan and wait for approval before changing code. Use plan mode when available.
- Plan steps are imperative one-liners with a verification criterion: `[Step] → verify: [check]`. Turn vague tasks into verifiable goals ("fix the bug" → "write a test that reproduces it, then make it pass").
- If something goes wrong mid-execution, stop and re-plan instead of pushing through.
- Use subagents to keep the main context clean: one task per subagent.

## Session start
- Do not assume a structured workflow is active because `.plans/` contains folders. Leftover directories are not a signal.
- Load workflow files only when a workflow is explicitly started or resumed: `/workflow:start`, `/workflow:continue [name]`, `/workflow:fix [name] <bug>` (stabilization slice only), or "we're continuing <name>". Use `/workflow:list` to see what exists.

## Structured workflow lock-in (.plans/)
While a workflow is active:
- All work flows through the plan files. No fallback to default plan mode or ad-hoc fixes.
- During wave execution, bug reports, compile errors and corrections are plan changes: add them to plan.md, fix them, update todo.md after each fix, log discoveries in findings.md. After the last planned wave, bugs are micro-tasks in todo.md's `## Stabilization` section, handled with `/workflow:fix`.
- Update todo.md after every completed task, not in batches. Exception: a wave run as one Workflow-tool invocation is recorded once per wave from its per-task results.
- After context compaction, re-read todo.md → prd.md → plan.md → findings.md (selective slices, as `/workflow:continue` does) before resuming.
- Never silently exit the workflow. If the plan looks complete, say so and let the user decide.

## Verification
- A clean build proves it compiles, not that it works. Exercise any runtime-observable change once (call the endpoint, load the page, run the migration) before calling it done. If that is impossible in the session, say "runtime-unverified" explicitly.
```

## Limitations

- **Token cost.** Every task runs in its own subagent with an implement and a verify pass, and every wave gets a review. This costs more tokens than doing small work inline. The method is meant for work that spans sessions, not for a one-file fix.
- **Relies on the model following instructions.** Nothing enforces the rules mechanically. The lock-in, the "orchestrator never edits source" rule and the per-task `todo.md` updates are instructions, and a model can drift from them, especially after a compaction that dropped the skill text. The CLAUDE.md snippet reduces this; it does not remove it.
- **`/clear` is manual.** The skill recommends clearing at the pre-execution checkpoint and at wave boundaries, but only the user can run `/clear`, and only the user can then run `/workflow:continue`.
- **Workflow-tool waves are not interactive.** Agents in a Workflow pipeline cannot ask questions. Decisions have to be settled in the plan or between waves.
- **Runtime checks depend on your environment.** The smoke gate needs a way to run the thing (a dev server, a test database, a CLI). Where none exists, waves are reported as "runtime-unverified" rather than verified.
- **Parallel safety depends on the plan.** Tasks in a wave run concurrently in one working tree without isolation; the plan must keep their files disjoint.
- **Plans root is the launch directory.** `.plans/` is resolved from the directory Claude Code was started in. Starting Claude in a subfolder creates a separate `.plans/` there.
- **Finishing deletes plan files.** `/workflow:finish` asks for explicit confirmation and offers archiving, but if `.plans/` is not under version control, a deleted plan cannot be recovered.

## License

MIT. See [LICENSE](LICENSE).
