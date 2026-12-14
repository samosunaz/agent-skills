# 0002. Single tracker — GitHub only; backlog demoted to local disector

- **Status**: accepted — amended 2026-08-06 (see [Amendment](#amendment-2026-08-06)), 2026-12-13 (see [Amendment](#amendment-2026-12-13)) and 2026-12-14 (see [Amendment](#amendment-2026-12-14))
- **Date**: 2026-07-12

## Context

samuel v2 made GitHub the default source of truth but kept Backlog.md as a second, interchangeable backend (`tracker: backlog`) — an "offline/solo fallback SoT". The upstream registry this pipeline is derived from retired its own dual-tracker in jul 2026 and explicitly carved out this personal blueprint as the place where the dual-tracker "remains valid". Revisiting that carve-out with real usage:

1. **The offline fallback buys nothing.** Both consumer repos (a web app + its mobile client) close every item through GitHub — the PR, the CI gate, the conductor heartbeat, the `Closes #N`. A tracker that cannot close an item is a detour that must be re-transcribed into GitHub anyway.
2. **The dual-tracker was never exercised.** No `backlog/` directory exists in any active consumer repo; the abstraction (selector, adapter contract, per-skill storage forks) has been pure carrying cost.
3. **Mirror friction.** Every port from upstream (which is single-tracker) had to be re-translated into dual-tracker language — the abstraction taxed exactly the workflow (mirroring upstream improvements) this repo exists for.
4. **Tracker ≠ disector.** The genuinely useful thing Backlog.md does for an agent — decomposing an Executor Plan into checkable local subtasks with dependency ordering — never needed it to be a *tracker*.

## Decision

**GitHub Issues + PRs are the only source of truth for the samuel pipeline.** The `tracker:` selector as an SoT switch is retired; the backlog storage forks are deleted (amputated, not relocated) from the pipeline skills.

- **Backlog.md is recast as the optional local disector**: the agent's private, implement-time scratchpad to decompose an Issue's Executor Plan into checkable subtasks. Created at will, thrown away at close, **read back by nobody** — not validate, not done, not a resuming session. Litmus test: derivable and disposable. Recipes: `plugins/samuel/reference/backlog-operations.md`.
- **`tracker:` survives only as a legacy detection key** in `.claude/samuel.md` / `.claude/task-context.md`: `github` (or a fresh file) means migrated; anything else marks a pre-migration context — skills stop and point at the migration path (`reference/tracker.md` § Legacy contexts). There is no legacy pipeline plugin here; the path is always "re-capture open work as Issues".
- **The universal layer is untouched** — the Brief + Executor Plan format, the committed journal (`implementation-notes.md`), committed `validation.md`, and ADRs. That layer, not a second backend, is the real portability insurance.

## Consequences

**Enables:**
- Pipeline hubs shrink; new pipeline features are specified once.
- Ports from upstream become near copy-paste (namespace rename), since both sides now share the single-tracker shape.
- The disector becomes honest: optional, local, in agent language, with zero durability expectations.

**Costs / accepted trade-offs:**
- No offline tracker mode. Offline work continues on the branch; item state syncs when back online.
- `tracker: backlog` contexts created before this ADR stop being executable — the legacy pointer is the migration path.

## Amendment (2026-08-06)

The disector carve-out is retired too. In the month since this ADR, no run ever decomposed an Executor Plan into Backlog.md subtasks — the plan's own phase checkboxes plus the journal covered it, and a second local task surface only invited the "is this state durable?" question this ADR exists to answer with *no*.

- Backlog.md is out of the pipeline entirely. `plugins/samuel/reference/backlog-operations.md` is deleted; the two pointers to it above are historical.
- `implement` no longer declares `Bash(backlog *)` or the `mcp__backlog__*` tools.
- The Decision section stands unchanged otherwise — GitHub remains the only source of truth, and the committed layer (Brief + Executor Plan, journal, `validation.md`) is still where durability lives.

## Amendment (2026-12-13)

Process records leave the tree. The spec, journal, validation report and handoff are marked comments on the item's Issue (`plugins/samuel/reference/process-records.md`), and no skill commits them. The "universal layer" bullet above and the 2026-08-06 amendment's last bullet are historical for those records: the committed layer is now ADRs, dossiers and the substrate files, and the Brief + Executor Plan stay in the Issue body.

- `feature_dir` is gone from the task-context contract. Records committed under `docs/features/` before this amendment are read from Git history, never reposted.
- `/samuel:done` accepts a validation record only for the item and the `HEAD` it is about, so a stale or missing verdict stops the close instead of warning.

## Amendment (2026-12-14)

Each process record is one issue artifact per kind, named by an index line in the Brief, with a marked comment as the fallback where artifacts are unavailable (`plugins/samuel/reference/process-records.md`). A republish is a new version of the artifact instead of a new comment, so "latest wins" across a timeline gives way to one indexed source per kind.

- `plugins/samuel/scripts/record.sh` is the only reader and writer. Marked comments from the 2026-12-13 amendment stay readable; the first authorized write of a kind moves it to an artifact without rewriting them.
- An unattended close (`/samuel:done` autonomous, `/samuel:conductor --ship`) proceeds only on `record.sh gate`: a verified, exactly `PASS` validation of the item at `HEAD` and the current merge-base, on a clean checkout. A legacy comment never satisfies it.
- Drafts move from `.claude/scratch/` in the checkout to a private directory outside Git, so `git status` stays the tree a validation describes.

## References

- Upstream precedent: the source registry's own single-tracker ADR (jul 2026), which this decision mirrors and whose personal-blueprint carve-out it closes.
- Hub + storage map: `plugins/samuel/reference/tracker.md`.
