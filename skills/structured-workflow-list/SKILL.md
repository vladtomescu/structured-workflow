---
name: structured-workflow-list
description: "List all structured workflows in .plans/ with their progress. A read-only report."
---

List all structured workflows in `.plans/` with their progress.

This is a read-only report. It does not load any workflow files into context or enter the structured workflow lock-in — use `/structured-workflow-continue [name]` for that.

## Procedure

1. Enumerate directories under `.plans/` (relative to the directory the agent was started in).

2. For each directory, classify it:
   - **Active:** contains all four files — `prd.md`, `plan.md`, `todo.md`, `findings.md`.
   - **Pre-execution:** contains `prd.md` but not all four (interrupted before execution began).
   - Skip anything else (loose files, directories without `prd.md`).

3. For each workflow, gather:
   - **Name:** the directory name.
   - **Progress:** read `todo.md` and count completed vs. total todos. Match `- [x]` for done and `- [ ]` for pending (checkbox-style todos — the canonical format used by `/structured-workflow-start`). For pre-execution workflows, show `pre-execution` instead of a count.
   - **Description:** read `prd.md` and extract a short description. Use the first non-empty line after the top heading, or the top heading itself if it's descriptive. Keep it to one line, truncate to ~80 chars.

4. Print a markdown table with columns: **Workflow** | **Progress** | **Description**.

5. If `.plans/findings-archive.md` exists as a file (not a directory), mention it separately at the bottom: "Archived findings: `.plans/findings-archive.md`". Do not include it in the table.

6. If no active workflows are found, report: "No active workflows in `.plans/`. Run `/structured-workflow-start [name]` to create one."

## Tone

Terse. This is a status readout, not a conversation. Do not ask the user what they want to do next — they invoked this skill to see the list, nothing more.
