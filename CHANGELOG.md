# Changelog

All notable changes to these skills are documented here. Versions follow [Semantic Versioning](https://semver.org/).

## [2.0.1] - 2026-11-27

### Added
- The `codex` section of `config.json`: `gpt-6-luna`, `gpt-6.2-sol` and `gpt-6.2-astra` for the three tiers, with the OpenAI list prices.

## [2.0.0] - 2026-11-27

### Changed (breaking)
- The repository is now `structured-workflow`. It was `claude-structured-workflow`.
- The Claude Code plugin packaging is gone. Install the skills by copying the folders under `skills/` into the skills folder of your harness. A copy installed with `/plugin install` gets no more updates.
- Every command has a new name: `/workflow:start` is now `/structured-workflow-start`, and the others follow the same pattern.
- A plan names a tier in `agent:`: `fast`, `standard` or `strong`. `config.json` maps each tier to a model per harness. A plan that names a model still works.
- The skill text names no Claude Code path, tool or command as the only way. A pipeline tool and a question tool are used when the harness has them.

### Added
- `config.json` in the `structured-workflow` skill: the tiers and the list prices, with one section per harness. `.plans/config.json` replaces it for one project.
- `/structured-workflow-configure` fills one harness section: the model of each tier and the prices from the provider's price page.
- Cost tracking: `scripts/workflow-cost.ps1` reports the list-price cost per phase and per model from the session files of Claude Code and Codex. `/structured-workflow-finish` appends the totals to `.plans/cost-log.jsonl`.
- Task order: a task names the tasks it waits for in `after:`, with the reason. A task without `after:` starts when the wave starts.
- Follow-ups: review findings that block nothing go to `## Follow-ups` in `plan.md`. `/structured-workflow-finish` asks which ones to keep in `.plans/follow-ups.md`.
- Checkable findings: the wave reviewer marks a finding that a tool could catch next time and names the mechanism.

### Changed
- The wave verify agent runs the full test suite once per wave. Implement agents and task verify agents do not run it.

## [1.1.0] - 2026-11-18

### Added
- Time tracking: `time.md` in each plan directory holds the PRD estimate, the plan estimate, one estimate per wave and one line of time stamps per phase. `scripts/workflow-time.ps1` reports the active hours next to the estimates, and `/workflow:finish` appends the totals to `.plans/time-log.jsonl`.
- Crash markers: in a wave that runs as one Workflow invocation, each verify agent writes `.plans/<name>/done/task-<N>.md` when its task passes. `/workflow:continue` ticks those tasks after a crash and re-runs only the rest.
- `/workflow:continue` closes a phase line in `time.md` that a stopped session left open.
- A `done: [runtime check]` field on every task line of the plan template.
- Test-run rule: the full suite runs once per verify or fix round, and three times when a wave changes concurrent or timing-dependent code.

### Changed
- The `structured-workflow` skill is split. `SKILL.md` holds the rules for every phase; `references/discovery.md`, `references/plan-files.md`, `references/execution.md` and `references/handoff-and-release.md` hold one phase each and are read when that phase starts.
- Wave review gate: fix agents run only for blocking findings. Every other finding goes to `## Follow-ups` in `plan.md`.
- `/workflow:autopilot` answers a status question and keeps running. Any other message still stops the run.
- A project override is now the whole `skills/structured-workflow/` folder, not only `SKILL.md`.

### Removed
- The RAIL loop bullet and the "consider multiple perspectives" bullet.

## [1.0.0] - 2026-09-24

### Added
- `structured-workflow` skill: discovery phase, PRD, wave plan, `todo.md` and `findings.md` under `.plans/<name>/`, orchestrator contract with subagent delegation, verify and review gates, handoff and stabilization, release sequence for versioned projects, concurrent plans, lock-in rules.
- Commands `/workflow:start`, `/workflow:continue`, `/workflow:fix`, `/workflow:autopilot`, `/workflow:status`, `/workflow:list`, `/workflow:finish` and `/workflow:compact-archive`.
- Marketplace manifest so the repository can be added with `/plugin marketplace add vladtomescu/claude-structured-workflow`.
