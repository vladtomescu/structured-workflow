---
name: structured-workflow-finish
description: "Complete and clean up a finished structured workflow. Archives findings, then deletes the plan folder after confirmation. Use only when the user asks to finish a workflow."
argument-hint: "[name]"
---

This skill completes and cleans up a finished plan.

**Plans root:** `.plans/` is resolved relative to the directory the agent was started in. If that root is not under version control, deleting a plan directory is permanent and unrecoverable — treat the deletion step accordingly.

The user may provide a plan name as an argument: /structured-workflow-finish [name]

## If no name is provided

List all active plans in `.plans/` and ask the user which one to finish.

## If a name is provided

Check that `.plans/[name]/` exists. If not, list available plans and ask for clarification.

## Completion Process

1. Read the plan's `todo.md` and `plan.md` to verify all tasks are completed.

2. **If tasks remain incomplete**, warn the user and list the remaining tasks. Ask for confirmation before proceeding — they may want to finish the work first or intentionally abandon the plan.

3. **If all tasks are complete (or user confirms cleanup anyway):**

   a. **Brain write-back (only if a `_brain/` knowledge vault exists in the workspace).** Before archiving findings, scan `findings.md` and the completed work for **durable system facts** that belong in the brain — dependency changes, deployment/topology shifts, new gotchas, corrected misconceptions, decisions + rationale tied to a specific library/project/infra unit/spec. For each, propose the matching `_brain` note to update (edit + update the note's last-changed field + `## Changelog` line, per the vault's own conventions file), and apply on the user's approval. This is the durable-knowledge counterpart to the findings archive: the archive is a flat log; the brain is the navigable, linked source of truth the next session reads first. Skip silently if there is no `_brain/` vault.

   b. **Time log.** Run `pwsh -NoProfile -File <structured-workflow skill folder>/scripts/workflow-time.ps1 -PlanFolder .plans/[name] -LogFile .plans/time-log.jsonl`. It appends one line with the estimates and the active time, which outlives the plan directory. Show the user the totals. When it reports open or out-of-order phases, show them and ask whether to fix the stamps first. Skip this step when the plan has no `time.md`.

      **Cost log.** Then run `pwsh -NoProfile -File <structured-workflow skill folder>/scripts/workflow-cost.ps1 -PlanFolder .plans/[name] -LogFile .plans/cost-log.jsonl`. It appends one line with the list-price cost per phase and per model, split into subagents and the main session. Show the user the totals and any model without a price. The script reads the session files of Claude Code and Codex on this machine, so run it before those files are deleted.

      **Follow-ups.** Read `## Follow-ups` in `plan.md`. Skip this step when the section is empty or missing. Show the items to the user, `check:` lines first, and ask which ones to keep. Append the kept items to `.plans/follow-ups.md` under a header with the plan name and the date. Nothing else reads `plan.md` before its deletion, so an item the user does not keep is lost.

   c. Check if `findings.md` contains any entries. If it does, ask the user:
      "This plan's findings.md contains codebase knowledge that may be useful for future work. Would you like me to preserve it by appending its contents to a persistent `.plans/findings-archive.md` file before deleting the plan directory?"

   d. If the user wants to preserve findings, append the contents of `.plans/[name]/findings.md` to `.plans/findings-archive.md` with a header indicating which plan it came from and the date.

   e. **Confirm deletion explicitly before removing anything.** Deleting `.plans/[name]/` removes prd.md, plan.md, todo.md, time.md, and handoff.md (if present) — the time and cost logs (step b) keep only the totals and the findings-archive append (step d) only preserves findings.md, not the rest. If the plans root is not under version control, this is unrecoverable. State this and get an explicit "yes, delete" before proceeding. If the user wants the full plan preserved, offer to move the directory to `.plans/_archive/[name]/` instead of deleting it.

   f. Delete the `.plans/[name]/` directory (or move it to `.plans/_archive/[name]/` if the user chose that).

   g. Confirm the cleanup is done. If `.plans/` is now empty (except possibly findings-archive.md, follow-ups.md and `_archive/`), mention that all plans are complete.
