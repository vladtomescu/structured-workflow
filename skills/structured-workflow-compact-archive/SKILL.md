---
name: structured-workflow-compact-archive
description: "Compact .plans/findings-archive.md into durable, deduplicated knowledge. Use only when the user asks to compact the findings archive."
argument-hint: "[--dry-run]"
---

Compact the persistent findings archive at `.plans/findings-archive.md` down to durable, deduplicated knowledge — without losing anything that will matter for future work.

Over time, `/structured-workflow-finish` appends each completed plan's entire `findings.md` verbatim to this file. It accumulates wave-by-wave execution logs, commit SHAs, build-pass confirmations, duplicate plan dumps, and notes for waves that were planned but never executed. This skill distills all of that back down to the curated top-matter format the file is supposed to hold.

The user may pass an optional flag: `/structured-workflow-compact-archive [--dry-run]`.

## Scope Guard (read first — non-negotiable)

- Operate on **`.plans/findings-archive.md` only** (relative to the directory the agent was started in).
- **Never read, modify, move, or delete any plan directory under `.plans/`.** Those are active, in-flight workflows. Their `findings.md` files are not your concern — only the already-archived top-level file is.
- Do not touch any `MIGRATION.md` files in `.plans/`. They are referenced by the archive header but maintained separately.

## Pre-flight

1. Check that `.plans/findings-archive.md` exists. If it does not, report "No findings archive to compact." and stop.
2. Read the whole file. Record its current size: line count and KB. This is the "before" number for the final report.

## Back Up Before Writing

Before writing anything, copy the current archive to `.plans/findings-archive.backup.md`, overwriting any previous backup. This rewrite is destructive to curated knowledge — if the plans root is not under version control, the backup is the only undo path. State the backup path in the final report.

Skip this step only under `--dry-run` (which writes nothing at all).

## The Output Contract

The compacted archive keeps the canonical shape the file already uses at the top:

```
# Findings Archive

[one-line note: discoverable codebase facts are omitted — use the index tools instead;
 migration details live in dedicated MIGRATION.md files in this directory.]

---

## Gotchas
- [terse one-line footguns]

## Reusable Patterns
- [patterns / conventions that outlive any one plan; sub-grouped with ### where it helps]

## Active Warnings
- [outstanding items: unmaintained deps, known pre-existing bugs/typos, CVEs, republish-queue items not yet done]

## Non-Obvious Technical Facts
- [not-SQL-translatable methods, naming collisions, branch conventions, etc.]

---

## From <plan-name> (closed <date>)
- [only the plan-specific durable facts that didn't generalize into the sections above]
```

These four top sections are the spine of the document. Merge distilled facts **into** them — do not invent new top-level sections. Preserve the existing header note about index tools and MIGRATION.md files (reword only if needed for accuracy).

## Distillation Rules

Walk the entire archive. For every line/bullet/section, decide KEEP, DROP, or DEDUPE.

**KEEP** — promote into the matching top-matter section as a terse one-liner:
- Durable gotchas / footguns that will bite again (e.g. "`bg-purple` is not a real Bootstrap class", "a select component sets the bound list to null on clear — null-guard with `?? []`").
- Reusable patterns and conventions that outlive the plan that discovered them.
- Active warnings still outstanding: unmaintained/vulnerable dependencies, known pre-existing bugs or typos left unfixed on purpose, CVEs, packages still queued for republish.
- Non-obvious technical facts: methods that aren't SQL-translatable, type/namespace collisions, per-repo branch conventions, framework-target constraints.
- Cross-cutting architectural decisions whose **rationale still matters** — condensed to one line (e.g. "Outbox events live in Application not Domain because Domain targets netstandard2.0 and can't reference the net10 Core lib").

**DROP** — delete entirely:
- Commit SHA lists, "commits landed", branch-by-branch commit logs.
- Build-pass confirmations ("0 warnings, 0 errors", "Release build clean").
- Wave / sub-wave-numbered execution logs once their conclusion is captured. Collapse "Wave 2 decided X; Wave 3 decided Y; Wave 13B discovered Z" into the single durable fact each one settled on.
- "Skipped tasks", "deferred to operator", "not yet executed" wave sections — **unless** the note describes a still-outstanding warning, in which case lift that one line into `Active Warnings` and drop the rest.
- Exact-duplicate plan dumps (e.g. a plan that was appended twice — keep one distilled pass).
- Anything the header rule already excludes: facts that are discoverable via the `dotnet-source-index` tools (plain type/method signatures, where a class lives, etc.).

**DEDUPE** — across all plans, if the same fact appears more than once (a repeated typo in a project name, a target-framework constraint, an icon-set gap, etc.), keep a single canonical bullet in the most appropriate section.

## Per-Plan Provenance

After the four top sections, keep at most one compact block per closed plan: `## From <plan-name> (closed <date>)`, holding only the plan-specific durable facts that genuinely don't generalize upward. Normalize the legacy header variants (`## From \`plan\``, `# Plan: x (archived)`, bare `# Findings — ...`) to this single form. Pull the close date from the existing header when present.

A plan whose every durable fact merged up into the top sections gets **no** provenance block — drop it.

## Conservatism (the one rule that overrides brevity)

Distill and reorganize **existing content only**. Do not invent facts, do not "improve" or restate technical claims more strongly than the source did, and do not re-verify against the codebase — the archive text is the source of truth for this operation. When genuinely unsure whether a line is still durable, **keep it as a one-liner** rather than drop it. Losing real knowledge is the expensive failure; a slightly longer file is the cheap one.

## Write (or Preview)

- **Default (no flag):** after backing up, overwrite `.plans/findings-archive.md` with the compacted version.
- **`--dry-run`:** write nothing and create no backup. Output the proposed compacted archive (or, if very large, a structured summary of what would be kept/dropped/merged) to the chat for review, then stop.

## Report

Terse status readout, matching the tone of `/structured-workflow-list` — no conversational filler:
- Before → after: line count and KB (and the % reduction).
- Backup path (or "dry-run — nothing written").
- A short bullet list of what classes of content were dropped (e.g. commit logs, build confirmations, wave logs, 1 duplicate plan dump).
- How many plan blocks were merged into top-matter vs. kept as provenance blocks.
