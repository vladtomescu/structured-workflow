---
name: structured-workflow-autopilot
description: "Run the rest of the active structured workflow without pausing for routine checkpoints. Use only when the user asks for autopilot."
---

Execute the remainder of the active structured workflow autonomously, without pausing for routine checkpoints. The user is AFK and will review commits at the end.

This skill assumes a structured workflow is already active in this session (i.e. the 4 files from `.plans/[name]/` are loaded in context). If not, tell the user to run `/structured-workflow-continue [name]` first, then invoke this skill.

**Path & git note:** the 4 plan files live at `.plans/[name]/`, resolved relative to the directory the agent was started in. The git guidance below (commit per wave, scoped recovery) applies to the **code changes in your project repo**, not to the plan files — if the plans root is outside the repo or untracked, never `git restore` a plan file.

Read `references/execution.md` in the `structured-workflow` skill folder before the first wave.

## Operating Rules

The plan, PRD, and todos are pre-approved. Your job is to execute them end-to-end without interrupting the user.

### Delegation (mandatory)

Autopilot is where inline execution hurts most — nobody is watching context grow, and there is no one to clear the context. The skill's Orchestrator Contract applies with zero exceptions:

- Never edit source files from the main session; every task runs in a subagent using the model of the tier in its `agent:` field in plan.md (≤ ~10-line verified fixups excepted).
- Execute waves of 3+ tasks as one pipeline invocation when the harness has such a tool (implement → verify, structured per-task results). Hand-dispatch subagents for 1–2-task waves, and for every wave when it has none.
- Send the delegation packet of `references/execution.md`: paths, the task text and the Standing Constraints. Subagents read the rest of `prd.md`/`findings.md` from disk in their own context.
- Subagents return terse structured reports; only the orchestrator writes the plan files.
- Delegate wave build/test verification to a subagent; read its report, not raw build output.

### Proceed without asking

- Moving from one task to the next.
- Moving from one wave to the next.
- Implementation choices within a task's stated intent (the plan does not spell out every line).
- Fixing build errors, lint errors, or test failures caused by your own in-progress changes.
- Committing after each wave per the project's git conventions (Conventional Commits, no `Co-Authored-By` trailers).

### Stop and wait (only these)

1. **All todos in `todo.md` are complete.** Commit the final wave, then summarize everything done and stop.

2. **The plan itself has a gap you cannot resolve from the approved 4 files.** Example: a task assumes an endpoint, method, or file that does not exist, and nothing in prd.md/plan.md/findings.md tells you how to proceed. Add a note to `plan.md` describing the gap, then stop.

3. **Genuinely destructive, irreversible action outside the plan's scope.** This means: destructive DB operations on shared data, force-push to `main`/`master`, deleting files that are neither generated build artifacts nor mentioned in plan.md, `rm -rf` on non-generated paths. The plan's own file edits and deletions are fine — those are already approved.

Anything else: proceed.

### Never do (even under autopilot)

- **Never `git reset --hard`.** If your changes break the build or tests, use scoped recovery: `git restore <specific-files>` or `git checkout -- <specific-files>` for only the files you touched in the current attempt. `--hard` destroys unrelated uncommitted work — yours, the user's, or a prior wave's — and is never the right response to "too many errors."
- **Never `--no-verify`, `--no-gpg-sign`, or any hook/signing bypass.** If a hook fails, fix the underlying issue.
- **Never force-push to `main` or `master`.**
- **No scope expansion.** If you notice a real issue outside the plan (dead code, stale doc, unrelated bug), add it to a `## Follow-ups` section at the bottom of `plan.md` and keep moving. Do not detour to fix it.
- **No "nice to have" refactors** beyond what the approved plan specifies.

### Error recovery without `reset --hard`

When your changes produce a bad state:

1. Identify which files you modified in the current task/attempt.
2. For each file you want to revert: `git restore <file>` (working tree) or `git restore --staged <file>` (index), depending on whether you staged.
3. If a whole task's attempt is unsalvageable, revert only the files that task touched, re-read the relevant plan.md task, and try again with a different approach.
4. If you fail the same task twice in different ways, stop (this falls under "plan gap" — the task may be underspecified).

### Todo discipline under autopilot

- Mark a todo complete only after its verification step passes (tests green, build clean, or whatever the plan specified).
- Update `todo.md` after every single task, not in batches. This is what makes the user's review at the end coherent.
- Log meaningful discoveries in `findings.md` as you go — especially anything you decided on your own (an implementation choice the plan didn't specify).
- Stamp `time.md` per the skill's **Time Tracking** section: a wave line starts at its first dispatch and ends after its verification. A stop to wait for the user writes `pause <time> question`.

### Commit convention

After each wave: one commit that covers the wave's completed work. Follow Conventional Commits. Keep the subject under 72 chars. The body can reference the wave number or task IDs for easy review.

### Interruption handling

A status question ("what are you doing?", "how long will this take?") gets a short answer from measured state, and the run continues.

Any other message mid-autopilot is a course correction. When unsure, treat it as a course correction. Stop the current wave cleanly (finish the task in progress if it's within a minute of done; otherwise pause it). Address the user's input. Do NOT silently re-enter autopilot afterward — wait for explicit `/structured-workflow-autopilot` again.

## On start

1. Confirm the workflow is loaded. If `todo.md` / `plan.md` / `prd.md` / `findings.md` are not in your context, tell the user to run `/structured-workflow-continue [name]` first and stop.
2. Announce what you are about to do: which wave/task you're starting with, how many todos remain.
3. Begin executing. Do not ask for confirmation to start.
