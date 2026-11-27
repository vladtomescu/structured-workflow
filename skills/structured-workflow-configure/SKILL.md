---
name: structured-workflow-configure
description: "Fill or update one harness section of the structured workflow's config.json: the model of each tier and the list prices of those models. Use when the user asks to configure the structured workflow, to change its models or to update its prices."
---

Fill one harness section of `config.json`. That file maps each tier (`fast`, `standard`, `strong`) to a model and holds the prices for the cost report. The `structured-workflow` skill explains the tiers under **Models**.

## Arguments

`[harness] [--project]`

- `harness`: the section to fill, such as `claude`, `codex` or `opencode`. Without it, use the harness you run in.
- `--project`: write `.plans/config.json` (relative to the directory the agent was started in) instead of the skill's file. That file replaces the skill's file for this project. When it does not exist, copy the skill's file first.

Without `--project`, the file is `config.json` in the `structured-workflow` skill folder, which sits next to this skill's folder.

## Steps

1. **Read the file** and show the user the current section of the harness. A harness with no section gets a new one, with a short lowercase key.
2. **Ask for the tiers** in one question: the model of `fast`, `standard` and `strong`. Offer the current values as defaults.
   - A tier's value is the model name that the harness's subagent tool takes.
   - Two tiers may share one model.
   - Never guess a model name. Check it against the harness's own model list, or ask the user.
3. **Collect the prices.** Each model that a tier names needs an entry in `prices.models`. So does each model that a cost report listed without a price.
   - The key is the model id that the harness's session files show. It can differ from the tier's value: Claude Code takes `sonnet` and records `claude-sonnet-5-5`.
   - Read each price from the provider's price page now. Never use a price from memory: it may be stale.
   - When you cannot read the page, ask the user for the prices. Leave a model out when its price stays unknown, and say so.
   - A model entry holds `input`, `output` and `cacheRead`, in USD per million tokens. Add `fastMultiplier` when the provider charges more for a fast mode.
   - The section holds `source` (the address of the price page) and `asOf` (today's date). Add `cacheWrite5mMultiplier` and `cacheWrite1hMultiplier` only when the provider charges more than the input price for a cache write.
4. **Show the new section** next to the old one and wait for the user's approval.
5. **Write the file.** Change only this section. Then read the file back and check that it parses as JSON.
6. **Report:** the model of each tier, the models with a price and the models without one.

## Limits

- The cost script reads the session files of Claude Code and Codex. The prices of another harness take effect when the script gets a reader for it.
- The tiers apply to the next task that the orchestrator dispatches. A running subagent keeps its model.
