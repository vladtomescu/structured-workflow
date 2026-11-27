---
name: structured-workflow-start
description: "Start a new structured workflow for a big, multi-wave feature, or resume one by name. Creates .plans/[name]/ and begins discovery. Use when the user asks to start a structured workflow."
argument-hint: "[name]"
---

Load the structured workflow skill, then follow it. Check for a project override: a `structured-workflow/SKILL.md` in the project's skills folder of your harness (for example `.claude/skills/` or `.agents/skills/`, relative to the working directory). If it does not exist, load the installed `structured-workflow` skill, which sits next to this skill's folder. The project override wins.

**Plans root:** `.plans/` is resolved relative to the directory the agent was started in (the current working directory). Create and look for plan directories there.

The user may provide an optional plan name as argument: /structured-workflow-start [name]

The argument is always a plan name (a short hyphenated slug like `refactor-services` or `fix-auth-bug`). It is never a task description.

Examples:
- `/structured-workflow-start` — no name provided
- `/structured-workflow-start refactor-services` — name provided

## Determine Plan Name

If a name was provided, use it.

If no name was provided, ask the user what they want to work on. Once they describe the task, generate a short descriptive slug from it. Use the format `[verb]-[subject]` with 2-4 words, lowercase, hyphen-separated. Examples: `refactor-services`, `add-auth-endpoints`, `fix-payment-bug`, `migrate-database`.

The plan directory will be: `.plans/[name]/`

## Check for Existing Plan

Check if `.plans/[name]/` already exists with workflow files (prd.md, plan.md, todo.md, findings.md).

**If the directory already exists:** This is a resumption. Follow the `/structured-workflow-continue` procedure for this name (defined in the `structured-workflow-continue` skill, from its **Validate** step onward) — it handles both complete and partially-created plans. Do not duplicate its logic here.

**If the directory does not exist:** This is a new plan. Create the `.plans/[name]/` directory and its `time.md` (format in the skill's **Time Tracking** section), and wait for the user to describe the task (if they haven't already in a prior message). Then begin the discovery phase as defined in the skill, and add its `- Discovery: start <time>` line first.

## List Active Plans

Before starting, briefly check if other plans exist in `.plans/` and mention them so the user is aware of concurrent work.
