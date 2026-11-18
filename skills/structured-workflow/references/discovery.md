## Pre-Planning: Discovery Phase

Before proposing a plan, understand the task well enough to write the PRD.

### How to discover — do your homework first
1. **Read the user's prompt carefully.** Extract everything they already told you — goal, scope, constraints, context.
2. **Read the project's knowledge base if one exists.** If the project's CLAUDE.md names architecture docs, ADRs, or a notes vault, read the relevant entries first — orientation, then the entries for the components being touched; use any dependency information they record to trace impact before planning changes to shared code.
3. **Grep the findings archive, never load it.** If `.plans/findings-archive.md` exists, search it with the Grep tool for the identifiers the task touches — module and library names, component, class and table names, hosts, package names — as one case-insensitive alternation (e.g. `OrderService|payments|stripe|orders_table`). Each bullet in that file is a single self-contained fact, so read only the matching lines. Lift the hits that constrain the work into the PRD: Gotchas and Non-Obvious Technical Facts become constraints, Active Warnings become known risks or pre-existing issues. Carry them into findings.md at plan approval. If a search returns more than ~40 lines, narrow the terms; do not read the whole file.
4. **Explore the codebase yourself.** Use the search tools you have (Grep, Glob, any code-index MCP server) to investigate the areas involved. Look at existing patterns, find related code, understand the current state.
5. **Fill in what you can.** Many questions about scope, conventions, architecture, and existing patterns are answerable from the code. Answer them yourself rather than asking the user.

### Identify modules
During exploration, sketch the major modules you will need to build or modify. For each module, note:
- What it does and its boundaries
- Whether it's new or a modification of existing code
- Whether it's a **deep module** (rich functionality behind a simple, testable interface) or shallow

Actively look for opportunities to extract deep modules that can be tested in isolation. These become natural task boundaries in the plan.

### Then ask only what you genuinely can't determine
- Do NOT display a checklist of generic questions.
- Do NOT ask about things you can look up in the code — if a question can be answered by exploring the codebase, explore the codebase instead.
- Ask focused, specific questions that arise from your investigation — things only the user knows (intent, priorities, business context, tradeoffs). For each, provide your recommended answer.
- Batch your questions into a single message. One round of questions, not a drip feed.
- If the plan will touch a project that carries a version number and ships as a package or deployable build, the new version number for each such project is one of the batched questions — a bump is owed whenever such a project ships a change, and the number is the user's call (see Release Sequence).
- If the user's prompt is detailed enough and your codebase investigation fills the gaps, you may have zero questions — go straight to the summary.

### Optional: deep design grill (only when the user asks for it)
For a high-stakes or wide-open design, the user may explicitly ask to be grilled (or invoke a grilling skill, if they have one installed). Only then, switch to a relentless one-question-at-a-time interview: walk down each branch of the design tree, resolving dependencies between decisions one by one, recommending an answer for each. This mode is opt-in — do NOT default to it. Without an explicit request, follow the batched single-message rule above.

### Before moving to the PRD
Summarize what you understood (from the prompt + your investigation) back to the user. Include:
- Your assumptions
- The module sketch — which modules will be built/modified and how they interact
Wait for confirmation before writing the PRD.
