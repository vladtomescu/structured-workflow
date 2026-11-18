---
description: Complete and clean up a finished structured workflow, optionally archiving its findings to .plans/findings-archive.md.
argument-hint: "[plan-name]"
disable-model-invocation: true
---

This command completes and cleans up a finished plan.

**Plans root:** `.plans/` is resolved relative to the directory Claude was launched in. If that root is not under version control, deleting a plan directory is permanent and unrecoverable — treat the deletion step accordingly.

The user may provide a plan name as an argument: /workflow:finish [name]

## If no name is provided

List all active plans in `.plans/` and ask the user which one to finish.

## If a name is provided

Check that `.plans/[name]/` exists. If not, list available plans and ask for clarification.

## Completion Process

1. Read the plan's `todo.md` and `plan.md` to verify all tasks are completed.

2. **If tasks remain incomplete**, warn the user and list the remaining tasks. Ask for confirmation before proceeding — they may want to finish the work first or intentionally abandon the plan.

3. **If all tasks are complete (or user confirms cleanup anyway):**

   a. **Knowledge-base write-back (optional — only if the project's CLAUDE.md names a durable knowledge base, such as architecture notes, ADRs, or a notes vault).** Before archiving findings, scan `findings.md` and the completed work for **durable system facts** that belong there — dependency changes, deployment/topology shifts, new gotchas, corrected misconceptions, decisions + rationale tied to a specific component. For each, propose the matching entry to update, following that knowledge base's own conventions, and apply on the user's approval. The findings archive is a flat log; a knowledge base is the navigable source of truth the next session reads first. Skip silently if the project has none.

   b. **Time log (needs PowerShell 7).** Run `pwsh -NoProfile -File ${CLAUDE_PLUGIN_ROOT}/skills/structured-workflow/scripts/workflow-time.ps1 -PlanFolder .plans/[name] -LogFile .plans/time-log.jsonl`. It appends one line with the estimates and the active time, which outlives the plan directory. Show the user the totals. When it reports open or out-of-order phases, show them and ask whether to fix the stamps first. Skip this step when the plan has no `time.md` or `pwsh` is not installed.

   c. Check if `findings.md` contains any entries. If it does, ask the user:
      "This plan's findings.md contains codebase knowledge that may be useful for future work. Would you like me to preserve it by appending its contents to a persistent `.plans/findings-archive.md` file before deleting the plan directory?"

   d. If the user wants to preserve findings, append the contents of `.plans/[name]/findings.md` to `.plans/findings-archive.md` with a header indicating which plan it came from and the date.

   e. **Confirm deletion explicitly before removing anything.** Deleting `.plans/[name]/` removes prd.md, plan.md, todo.md, time.md, and handoff.md (if present) — the time log (step b) keeps only the totals of time.md and the findings-archive append (step d) only preserves findings.md, not the rest. If the plans root is not under version control, this is unrecoverable. State this and get an explicit "yes, delete" before proceeding. If the user wants the full plan preserved, offer to move the directory to `.plans/_archive/[name]/` instead of deleting it.

   f. Delete the `.plans/[name]/` directory (or move it to `.plans/_archive/[name]/` if the user chose that).

   g. Confirm the cleanup is done. If `.plans/` is now empty (except possibly findings-archive.md and `_archive/`), mention that all plans are complete.
