## Implementation Complete: Handoff & Stabilization

Bugs and adjustments almost always follow the last planned wave. Do not keep the full workflow hydrated for that phase, and do not jump straight to `/workflow:finish`.

When the last planned wave is verified:

1. **Write `handoff.md`** in the plan directory — one page, no more: what was built, a file map of the touched areas, how to run/verify it, known rough edges. This replaces `prd.md`/`plan.md` as the orientation doc for fixes.
2. **Enter stabilization.** From here on, bug reports and adjustments are appended as micro-tasks to a `## Stabilization` section in `todo.md` (create it on first use) — not to `plan.md`. During wave execution bugs are plan changes; after the last wave they are stabilization tasks.
3. **Fix thin.** The main session holds only todo.md's Current State + Stabilization list, plus `findings.md` and `handoff.md` — never the full four files. Each bug is dispatched to a single fix agent (faster tier by default; stronger tier for cross-cutting bugs) that receives the bug text + the plan directory path and reads `handoff.md`/`findings.md` — and PRD sections only if needed — in its own context. The orchestrator verifies the report, ticks the todo, and records new findings.
4. After a `/clear`, resume this phase with `/workflow:fix [name] <bug>` — it hydrates only the stabilization slice, never the full four files.
5. When stabilization goes quiet, run the **Release Sequence** below if the plan touches a versioned project, then `/workflow:finish` as usual. `handoff.md` is deleted with the rest of the plan directory (findings are archived per the finish flow).

## Release Sequence (versioned libraries and apps)

Applies to every plan that touches a project carrying a version number and shipped as a package or a deployable build. Run it after stabilization goes quiet and before the merge, one project at a time, bottom-up through the dependency chain (a library before its consumers). The order is fixed; nothing merges before step 6.

"Local-source link" below means the ecosystem's way of making a consumer build against a library's working tree instead of the published package — for example a workspace or path dependency, `npm link`, `pip install -e`, a Cargo `[patch]` section, or a project-reference toggle.

1. **Bump** → verify: the new version is committed on the feature branch. The number is the user's decision, collected in the discovery questions — never invented, never left as a follow-up.
2. **Switch consumers to source.** Record the consumer's current local-source-link state, then point it at the library's working tree → verify: the consumer resolves the local source, not the published package.
3. **Test on source.** Run the plan's full runtime verification through the consumer → verify: smoke gate and review gate pass. Then hand the user the exact publish command and wait for the go.
4. **User publishes.** Publishing runs only on the user's explicit go for that exact command. Precondition: the publishing project's OWN local-source links are off — packing while linked can record an unpublished working-tree version as a package dependency, which may not exist on the registry → verify: the user confirms the publish.
5. **Restore consumers to the package.** Put the consumer's local-source links back to the state recorded in step 2 (restore, do not blank), bump its pinned dependency version to the number from step 1, restore dependencies, build, and re-run the step-3 verification against the package → verify: the build resolves the published version and the same checks pass. Commit the pin bump. This is the only proof that what was published equals what was tested.
6. **Merge** into the main branch → verify: the merged library commit is the commit that was packed — no commits land on the library branch between steps 4 and 6; the consumer branch carries only the step-5 pin bump.

For a chain (core library → component library → app), finish 1–6 for the lowest library, then treat the next level up as the library.
