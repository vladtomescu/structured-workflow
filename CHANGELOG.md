# Changelog

All notable changes to this plugin are documented here. Versions follow [Semantic Versioning](https://semver.org/). The version in `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json` must match the latest entry.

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
