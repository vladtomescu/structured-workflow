---
description: Start a new structured workflow in .plans/[name]/ (discovery, PRD, plan), or resume it if that plan already exists.
argument-hint: "[plan-name]"
disable-model-invocation: true
---

Load the structured workflow skill, then follow it. If the project has an override at `.claude/skills/structured-workflow/SKILL.md` (relative to the working directory), Read that file; otherwise Read the plugin's copy at `${CLAUDE_PLUGIN_ROOT}/skills/structured-workflow/SKILL.md`. The project override wins.

**Plans root:** `.plans/` is resolved relative to the directory Claude was launched in (the current working directory). Create and look for plan directories there.

The user may provide an optional plan name as argument: /workflow:start [name]

The argument is always a plan name (a short hyphenated slug like `refactor-services` or `fix-auth-bug`). It is never a task description.

Examples:
- `/workflow:start` — no name provided
- `/workflow:start refactor-services` — name provided

## Determine Plan Name

If a name was provided, use it.

If no name was provided, ask the user what they want to work on. Once they describe the task, generate a short descriptive slug from it. Use the format `[verb]-[subject]` with 2-4 words, lowercase, hyphen-separated. Examples: `refactor-services`, `add-auth-endpoints`, `fix-payment-bug`, `migrate-database`.

The plan directory will be: `.plans/[name]/`

## Check for Existing Plan

Check if `.plans/[name]/` already exists with workflow files (prd.md, plan.md, todo.md, findings.md).

**If the directory already exists:** This is a resumption. Read `${CLAUDE_PLUGIN_ROOT}/skills/continue/SKILL.md` and follow its procedure for this name from its **Validate** step onward — it handles both complete and partially-created plans. Do not duplicate its logic here.

**If the directory does not exist:** This is a new plan. Create the `.plans/[name]/` directory and its `time.md` (format in the skill's **Time Tracking** section), and wait for the user to describe the task (if they haven't already in a prior message). Then begin the discovery phase as defined in the skill, and add its `- Discovery: start <time>` line first.

## List Active Plans

Before starting, briefly check if other plans exist in `.plans/` and mention them so the user is aware of concurrent work.
