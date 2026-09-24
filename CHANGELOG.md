# Changelog

All notable changes to this plugin are documented here. Versions follow [Semantic Versioning](https://semver.org/). The version in `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json` must match the latest entry.

## [1.0.0] - 2026-09-24

### Added
- `structured-workflow` skill: discovery phase, PRD, wave plan, `todo.md` and `findings.md` under `.plans/<name>/`, orchestrator contract with subagent delegation, verify and review gates, handoff and stabilization, release sequence for versioned projects, concurrent plans, lock-in rules.
- Commands `/workflow:start`, `/workflow:continue`, `/workflow:fix`, `/workflow:autopilot`, `/workflow:status`, `/workflow:list`, `/workflow:finish` and `/workflow:compact-archive`.
- Marketplace manifest so the repository can be added with `/plugin marketplace add vladtomescu/claude-structured-workflow`.
