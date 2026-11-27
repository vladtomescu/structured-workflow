# structured-workflow

A set of agent skills that run long, multi-session work through plan files on disk instead of through the conversation.

The skills use the [Agent Skills](https://agentskills.io) format, so they are not tied to one coding agent. They were developed in Claude Code. Their text names no tool that only one harness has. Where a harness offers an extra, such as a pipeline tool or a question tool, the skills use it when it is present.

## The problem

Agent work that spans many hours or several sessions loses state. Context compaction drops details, a context clear drops everything, and a new session starts from nothing. The usual symptoms: the agent re-discovers facts it already learned, repeats an approach that already failed, forgets which tasks are done, quietly expands scope, or marks work complete because it compiled.

These skills move that state into files under `.plans/<name>/`. The PRD is the contract, the plan is the task list, `todo.md` is the live progress record, and `findings.md` holds what the agent learned. After a compaction or a context clear, `/structured-workflow-continue <name>` reloads only the slices the orchestrator needs and carries on from the recorded state.

Execution is delegated. The main session acts as an orchestrator: it dispatches each task to a subagent, verifies the report, and updates the files. Source edits happen in subagents, so the main context stays small enough to last a whole plan.

## Phases

1. **Discovery.** Read the prompt, search the findings archive, explore the code, sketch the modules. Ask one batched round of questions, each with a recommended answer. Summarize assumptions and wait for confirmation.
2. **PRD.** Write `prd.md`: goals, non-goals, standing constraints, user stories, requirements, success criteria. Unresolved points are marked `[NEEDS CLARIFICATION: …]`. Wait for approval.
3. **Plan.** Write `plan.md`: small tasks grouped into waves of vertical slices. Each task names its files, its runtime done-condition, its model tier and the PRD requirement it satisfies. A task that shares a file with another task, or needs its result, names that task in `after:`. Create `todo.md` and a `findings.md` stub.
4. **Pre-execution checkpoint.** Check that all four files exist and that coverage holds in both directions: every task maps to a requirement, and every requirement to a task. Recommend a context clear, then `/structured-workflow-continue`.
5. **Execution, wave by wave.** An implement agent and a verify agent run per task. Then the wave gets one full test run, a runtime smoke check and a read-only review of its diff. The orchestrator updates `todo.md` and `findings.md`, commits, and records the commit hash.
6. **Handoff and stabilization.** After the last wave, write a one-page `handoff.md`. Later bugs become micro-tasks under `## Stabilization` in `todo.md`. `/structured-workflow-fix` fixes them and never reloads the PRD or the plan.
7. **Release (only for versioned packages or builds).** A fixed six-step order: bump, test consumers against local source, the user publishes, switch consumers back to the published package and re-test, then merge.
8. **Finish.** Archive the findings, log the time and the cost, keep the follow-ups you want, then delete or archive the plan directory.

## Skills

Each skill is one folder under `skills/`. In a harness with slash commands, the skill name is the command. In another harness, ask for the skill by name.

| Skill | What it does |
|---|---|
| `/structured-workflow-start [name]` | Create `.plans/<name>/` and begin discovery. If the plan exists, resume it instead. |
| `/structured-workflow-continue [name]` | Resume a plan: validate its files, load the orchestration slice, report the state, wait for direction. |
| `/structured-workflow-autopilot` | Run the remaining waves without routine check-ins. It stops when done, on a plan gap, or before a destructive action outside the plan. |
| `/structured-workflow-fix [name] <bug>` | Stabilization fix: log the bug in `todo.md`, dispatch one fix agent, verify, record findings. |
| `/structured-workflow-status` | Read-only: current wave, progress and last update for each plan. |
| `/structured-workflow-list` | Read-only: table of plans with progress and a one-line description. |
| `/structured-workflow-finish [name]` | Verify completion, write the logs, then delete or archive the plan directory after explicit confirmation. |
| `/structured-workflow-compact-archive [--dry-run]` | Distill `.plans/findings-archive.md` into gotchas, patterns, warnings and facts. It makes a backup first. |
| `/structured-workflow-configure [harness] [--project]` | Fill one harness section of `config.json`: the model of each tier and the list prices. |

The method itself is the skill `structured-workflow`. The other skills load it. Its `SKILL.md` holds the rules that apply in every phase. Four files under `references/` hold the rules for one phase each, and the orchestrator reads a reference file only when that phase starts.

## Models and tiers

A plan names a tier, never a model. The same plan therefore runs in any harness.

| Tier | Use |
|---|---|
| `fast` | Read-only, mechanical work that the orchestrator delegates. Never a task that changes code. |
| `standard` | Implementation with complete instructions. Every verify agent. |
| `strong` | Judgment work, the wave reviewer and an escalated task. |

`skills/structured-workflow/config.json` maps each tier to a model, with one section per harness:

```json
{
  "claude": {
    "tiers": { "fast": "haiku", "standard": "sonnet", "strong": "opus" },
    "prices": { "models": { "claude-sonnet-5-5": { "input": 2, "output": 10, "cacheRead": 0.1 } } }
  },
  "codex": {
    "tiers": { "fast": "gpt-6-luna", "standard": "gpt-6.2-sol", "strong": "gpt-6.2-astra" },
    "prices": { "models": { "gpt-6.2-sol": { "input": 2, "output": 10, "cacheRead": 0.1 } } }
  }
}
```

- The orchestrator reads the section of the harness it runs in.
- The file ships with the `claude` and `codex` sections filled. The `opencode` section is empty.
- Your plan may not include every model. Change a tier when your account lacks its model.
- `/structured-workflow-configure` fills a section. It asks for the models and reads the prices from the provider's price page.
- A tier with no model uses the harness's default model.
- `.plans/config.json` replaces the file for one project.
- Two tiers may share one model.

## Files under `.plans/`

```
.plans/
├── findings-archive.md        # findings of finished plans (optional)
├── time-log.jsonl             # one line of time totals per finished plan
├── cost-log.jsonl             # one line of cost totals per finished plan
├── follow-ups.md              # follow-ups you kept from finished plans
├── config.json                # project override of the tiers and prices (optional)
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
| `plan.md` | Architectural decisions and the wave-by-wave task list. It also holds `## Follow-ups`: review findings that block nothing. It does not track completion. | After PRD approval; refined when tasks are split. |
| `todo.md` | Current state, completed tasks with each wave's commit hash, remaining tasks, issues, and later a `## Stabilization` list. The only record of progress. | After every completed task. |
| `findings.md` | Codebase observations, technical discoveries, decisions made during execution, warnings. Subagents read it before they start, so they do not repeat failed approaches. | As soon as something is learned. |
| `handoff.md` | One page: what was built, file map, how to run and verify, known rough edges. | Once, after the last planned wave. |
| `time.md` | The PRD estimate, the plan estimate, one estimate per wave, and one line of time stamps per phase. | When a phase starts, pauses, resumes or ends. |

A plan directory can also hold supporting material of your own, such as design notes. The skills ignore anything they do not know.

Only the orchestrator writes these files. Subagents read `prd.md` and `findings.md` from disk and return a structured report: `done`, `done-with-concerns`, `needs-context` or `blocked`, plus the files touched, how the done-condition was verified, findings and deviations.

## Time tracking

`time.md` lets you compare the estimates with the time the work took. The orchestrator stamps each phase from the system clock: `start`, `pause <reason>`, `resume` and `end`. A pause for a question counts up to 30 minutes, because you think while it runs. Every other pause counts zero, and so does the wait between phases.

`workflow-time.ps1` reads the file and prints the active hours per phase next to the estimates. `/structured-workflow-finish` runs it and appends the totals to `.plans/time-log.jsonl`.

```powershell
./skills/structured-workflow/scripts/workflow-time.ps1 -PlanFolder .plans/add-rate-limiting
```

## Cost tracking

`workflow-cost.ps1` reports what a workflow cost, per phase and per model, split into subagents and the main session. It needs no bookkeeping. The harness already stores the tokens of every reply in its session files, and `time.md` gives the phases.

```powershell
./skills/structured-workflow/scripts/workflow-cost.ps1 -PlanFolder .plans/add-rate-limiting
```

- The script has one reader per harness. It reads the session files of **Claude Code** and **Codex** on this machine.
- It has no reader for OpenCode yet, so OpenCode sessions do not count.
- The figure is the API list price from the `prices` in `config.json`. It does not show subscription use.
- The script names every model that has no price. Its replies count as 0 USD until you add the price.
- `/structured-workflow-finish` runs the script and appends the totals to `.plans/cost-log.jsonl`.

## Example run

```text
> /structured-workflow-start add-rate-limiting
  (describe the task)
  The agent explores the code, asks three questions with recommended answers,
  summarizes assumptions and a module sketch.
> yes, go ahead
  The agent writes prd.md with one [NEEDS CLARIFICATION] about per-user vs per-IP limits.
> per API key
  The agent marks the PRD approved, writes plan.md (3 waves, 7 tasks), todo.md and
  findings.md, checks coverage, and recommends a context clear.
> (clear the context)
> /structured-workflow-continue add-rate-limiting
  The agent loads the orchestration slice and reports "0/7 done, next: Wave 1".
> run wave 1
  Two implement agents and two verify agents run in parallel; a smoke check hits
  the endpoint; a reviewer checks the diff. todo.md gets the ticks and the commit hash.
> /structured-workflow-autopilot
  Waves 2 and 3 run without check-ins; the agent writes handoff.md and stops.
  (next day, after testing)
> /structured-workflow-fix add-rate-limiting 429 responses are missing the Retry-After header
> /structured-workflow-finish add-rate-limiting
```

## Install

Copy the folders under `skills/` into the skills folder of your harness. Keep them next to each other: the skills find the `structured-workflow` folder beside their own.

```powershell
git clone https://github.com/vladtomescu/structured-workflow.git
Copy-Item structured-workflow/skills/* -Destination ~/.claude/skills -Recurse
```

| Harness | Skills folder |
|---|---|
| Claude Code | `~/.claude/skills`, or `.claude/skills` in one project |
| A harness that reads the shared Agent Skills folder | `~/.agents/skills`, or `.agents/skills` in one project |

Check your harness's documentation when it uses another folder. Then run `/structured-workflow-configure` once when your harness is neither Claude Code nor Codex, so that the tiers name its models.

### Customizing the method per project

The skills look for a `structured-workflow` folder in the project's skills folder first. They use the installed copy only when the project has none. Copy the whole `skills/structured-workflow/` folder there to change the method for one repository, for example to drop the release sequence.

To change only the models or the prices of one project, write `.plans/config.json`.

## Requirements

- A coding agent that loads Agent Skills and can run subagents. Every plan task runs in a subagent.
- Git, for per-wave commits and the commit hashes recorded in `todo.md`. The plan files themselves do not need to be tracked.
- Optional: a tool that runs a scripted multi-agent pipeline, such as the Workflow tool of Claude Code. With one, a wave of three or more tasks runs as one pipeline. Without one, the orchestrator dispatches the subagents itself.
- Optional: PowerShell 7 (`pwsh`) for the time report and the cost report. Without it, `time.md` is still written and `/structured-workflow-finish` skips the reports.

## Recommended rules snippet

The skill carries its own lock-in rules, but they apply only once it is loaded. Add these rules to your global or project rules file (`AGENTS.md` or `CLAUDE.md`). They keep the behaviour consistent in a session where the skill is not loaded yet, for example straight after a compaction.

```markdown
## Planning and tracking
- For non-trivial tasks (3+ steps), present a plan and wait for approval before changing code.
- Plan steps are imperative one-liners with a verification criterion: `[Step] → verify: [check]`. Turn vague tasks into verifiable goals ("fix the bug" → "write a test that reproduces it, then make it pass").
- If something goes wrong mid-execution, stop and re-plan instead of pushing through.
- Use subagents to keep the main context clean: one task per subagent.

## Session start
- Do not assume a structured workflow is active because `.plans/` contains folders. Leftover directories are not a signal.
- Load workflow files only when a workflow is explicitly started or resumed: `/structured-workflow-start`, `/structured-workflow-continue [name]`, `/structured-workflow-fix [name] <bug>` (stabilization slice only), or "we're continuing <name>". Use `/structured-workflow-list` to see what exists.

## Structured workflow lock-in (.plans/)
While a workflow is active:
- All work flows through the plan files. No fallback to the harness's own plan mode or ad-hoc fixes.
- During wave execution, bug reports, compile errors and corrections are plan changes: add them to plan.md, fix them, update todo.md after each fix, log discoveries in findings.md. After the last planned wave, bugs are micro-tasks in todo.md's `## Stabilization` section, handled with `/structured-workflow-fix`.
- Update todo.md after every completed task, not in batches. Exception: a wave run as one pipeline invocation is recorded once per wave from its per-task results.
- After context compaction, re-read todo.md → prd.md → plan.md → findings.md (selective slices, as `/structured-workflow-continue` does) before resuming.
- Never silently exit the workflow. If the plan looks complete, say so and let the user decide.

## Verification
- A clean build proves it compiles, not that it works. Exercise any runtime-observable change once (call the endpoint, load the page, run the migration) before calling it done. If that is impossible in the session, say "runtime-unverified" explicitly.
```

## Limitations

- **Token cost.** Every task runs in its own subagent with an implement and a verify pass, and every wave gets a review. This costs more tokens than doing small work inline. The method is meant for work that spans sessions, not for a one-file fix.
- **It relies on the model following instructions.** Nothing enforces the rules mechanically. The lock-in, the "orchestrator never edits source" rule and the per-task `todo.md` updates are instructions, and a model can drift from them. The rules snippet reduces this; it does not remove it.
- **Tested in Claude Code.** The skills were developed and used there. Expect rough edges in another harness, and report them.
- **The context clear is manual.** The skill recommends a clear at the pre-execution checkpoint and at wave boundaries. Only the user can clear the context and then run `/structured-workflow-continue`.
- **Pipeline waves are not interactive.** Agents in a pipeline cannot ask questions. Decisions have to be settled in the plan or between waves.
- **Runtime checks depend on your environment.** The smoke gate needs a way to run the thing: a dev server, a test database, a CLI. Where none exists, a wave is reported as "runtime-unverified".
- **Parallel safety depends on the plan.** Tasks in a wave run concurrently in one working tree without isolation. The plan must give two tasks that share a file an `after:` between them.
- **The plans root is the start directory.** `.plans/` is resolved from the directory the agent was started in. An agent started in a subfolder creates a separate `.plans/` there.
- **Finishing deletes plan files.** `/structured-workflow-finish` asks for explicit confirmation and offers archiving. If `.plans/` is not under version control, a deleted plan cannot be recovered.

## License

MIT. See [LICENSE](LICENSE).
