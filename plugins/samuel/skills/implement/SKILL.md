---
name: implement
description: Execute a self-contained Executor Plan step-by-step with human verification between phases, keeping a living Implementation Notes journal. Use when ready to implement a planned item.
allowed-tools: Bash(git branch *) Bash(git log *) Bash(git diff *) Bash(git status *) Bash(git add *) Bash(git commit *) Bash(git rev-parse *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" journal *) Bash(gh *) Bash(awk *) Bash(test *) Read Edit Write Agent AskUserQuestion ListAgents SendMessage
---

# Implement Plan

Execute the **Executor Plan** for the active item, step by step, with human verification between phases. The plan lives in the Issue body; the **journal is a record on the Issue**, never a committed file.

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets recorded instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Context

- Current branch: !`git branch --show-current 2>/dev/null || echo "NO_BRANCH"`
- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Repo: !`awk -v k=repo -v d=NO_REPO 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_REPO"`
- Item: !`awk -v k=item -v d=NO_ITEM 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_ITEM"`
- Feature: !`awk -v k=feature_slug -v d=NO_FEATURE 'BEGIN{"git branch --show-current"|getline b;if(match(b,/[0-9]+/))f=".claude/task-context/"substr(b,RSTART,RLENGTH)".md";n=0;while(("ls .claude/task-context/ 2>/dev/null"|getline g)>0){n++;o=".claude/task-context/"g}if(f==""||(getline t<f)<0){close(f);f=(n==1)?o:".claude/task-context.md"}close(f);while((getline l<f)>0)if(l~"^"k":"){sub(/^[^:]*: */,"",l);print l;x=1}if(!x)print d}' 2>/dev/null || echo "NO_FEATURE"`
- Constitution: !`test -f CONSTITUTION.md && echo "present" || echo "none"`

> **Tracker**: `../../reference/tracker.md`. **Adapter**: `../../reference/github-operations.md`. **Journal**: `../../reference/implementation-notes.md`. **Records**: `../../reference/process-records.md`. **State**: `../../reference/task-context.md`.

## Step 0: Load the plan, open the journal, set phase

1. **Load the Executor Plan** for the item: `gh issue view {item} -R {repo} --json body,title` → parse the `<!-- samuel:plan -->` section (Steps, guardrails, validation, DoD) and the `<!-- samuel:brief -->` AC.
2. **Set phase**: edit `.claude/task-context/{item}.md` → `phase: implement`, `last_updated: {today}`.
3. **Read `CONSTITUTION.md`** if present — a MUST violation is a hard STOP (record a decision + `V-NNN`).
4. **Open the journal** with `record.sh journal open` (`../../reference/process-records.md` § Journal and drafts); it prints the private `journal.md` path. `state=new` → `Write` the stub from `../../reference/implementation-notes.md` there. Any other state is a resume from the published `samuel:journal` record (a legacy comment included): report its `ancestry` and the commits since its `Reviewed SHA`. Exit 8 preserved unsynced notes: reconcile them into `journal.md` before going on. Exit 4 `UNVERIFIED` (a journal a login this run cannot trust wrote): rerun `journal open --take-over` at any autonomy level and announce it in one line from its `TAKE_OVER` line (who wrote it, kept as history, seal not inherited); the next sync publishes it as this login's record (`../../reference/process-records.md` § Recovery). Populate D/V/T/Q **proactively** as you work.

## Step 1: Present the execution plan

Show the ordered inline plan Steps with status, then:

```
Plan for {item} — {title}

Steps:
- ⏳ Step 1: {title}
- ⏳ Step 2: {title} (depends on Step 1)

1) Execute all steps sequentially   2) A specific step
Proceed? (Y/N)
```

**WAIT.** (Conductor: proceed with option 1.) (attended-auto: proceed with option 1, announcing it in one line; no journal entry — executing the agreed plan is not a decision, and Step 0 has already opened a journal that would otherwise fill with them (`../../reference/autonomy.md` § Recording contract).)

## Step 2: Sequential execution with phase pauses

For each Step in order (skip any with an unmet dependency → blocked list):

**a. Implement** the change described — exact files, following the plan's Guardrails. Comments you write are **timeless**: they state a constraint the code can't show, never the narrative of this change (taxonomy + examples: `../../reference/code-comments.md`). Stay inside the plan; if reality diverges, go to (e).

Tests go only at the seams the plan declared in `### Testing seams` — the human approved that list at Checkpoint 3, and approving a seam is what authorizes a test there. A Step that needs a seam the plan never declared is a plan-reality mismatch: STOP and surface it per (e). A plan with **no `### Testing seams` section at all** predates the contract: it constrains nothing, so name the seam you would use and ask, rather than stopping. (Conductor: pick the seam with prior art already under test, record a `D-NNN`, continue; no prior art becomes a `Q-NNN`, `Blocking: no`.) (attended-auto: the same seam, announced in one line, with the `D-NNN`.) Discipline and anti-patterns: `../../reference/testing-seams.md`.

**b. Verify** the Step's automated check. Run it; capture output.

**c. Track acceptance criteria** as outcomes are met: flip the matching Brief AC `- [ ]`→`- [x]` (fetch body → splice → `gh issue edit --body-file`). Optionally `gh issue comment` a short progress note for big steps.

Every AC-tick body edit and every Issue comment from this skill carries a `samuel:run` block, `phase: implement`, per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact). A body edit replaces the `implement` block in its place.

**d. Journal**: append any `D/V/T/Q` surfaced this step to the scratch draft with their fields — `D`/`V` entries also carry `Affects` (issues outside this one the entry constrains, or `none`; a non-`none` value triggers e.1); re-render the counter line. Keep it append-only (supersede via `Status`, never renumber). When the re-rendered counter shows **open `Q-NNN` ≥ 3**, suggest pausing for `/samuel:find-unknowns` (audit) before the next phase — questions accumulating faster than they resolve is a map-quality signal, not bookkeeping. A suggestion only; per-entry `Blocking: yes` remains the sole gate.

**e. Plan-reality mismatch → HARD STOP.** If the plan doesn't match the codebase:

```
PLAN-REALITY MISMATCH
Expected (plan): {…}
Found (codebase): {…}
Impact: {…}
1) Update plan to match, then continue   2) Discuss   3) Abort & re-plan
```

**Do NOT improvise around it.** Before option 3 (re-plan), consider `/samuel:find-unknowns` (audit) first — a mismatch is evidence the map is stale, and a plan rewritten from the same map inherits the same blind spot. On resolution, record a decision (`gh issue comment`) **and** a `V-NNN` in the journal with `Linked decision`. If the decision is **durable/architectural** (constrains future work, not just this task), write an ADR `docs/decisions/NNNN-slug.md` on the branch instead of only a comment — see `../../reference/github-operations.md` (Decisions — three levels). (Conductor: choose the conservative option, record it, continue; if `Blocking: yes`, stop and hand off.)

**e.1. Assess the blast radius (after any recorded decision):**

A decision recorded in (e) — or any journal `D`/`V` entry whose `Affects` is not `none` — may constrain work **outside this Issue**: sibling sub-issues under the same parent, or issues that declare `Depends on:` the current one. Discover the affected set (parent → siblings → dependents recipes: `../../reference/github-operations.md` § Blast radius), read each candidate's Brief + Executor Plan, and classify: unaffected · aware (comment only) · invalidated (comment + label).

Present the impact map:

```
BLAST RADIUS — decision {V-NNN · comment URL / ADR}

- #45 {title} — INVALIDATED: {what no longer holds} → comment + demote ready→planned
- #46 {title} — aware: {context change} → comment only
- #47 {title} — unaffected

Post these updates? (Y/N/Edit)
```

**WAIT for approval.** Then post one `Upstream decision` comment per affected issue and apply the label rules (§ Blast radius), record the outcome on the journal entry's `Affects` line (e.g. `#45 (commented, demoted), #46 (commented)`), and suggest `/samuel:plan {affected issue}` for each invalidated plan — never edit another issue's plan from here.

An `INVALIDATED` issue labelled `pipeline:in-progress` has a session executing that plan right now, and a comment does not reach it — after posting, check the peer roster and send that session one line pointing at the comment (§ Blast radius → Notify the live session). It rides this same approval; it is part of the cross-issue write, not a lighter action outside it.

No parent and no dependents → note "blast radius: none" on the journal entry and move on. (Conductor: **never post to other issues unattended** — fold the impact map into the handoff/stop report; the human posts after review.)

**f. Commit the step** (when the run has commit authority — interactive user-approved, `attended-auto`, or autonomous; a local commit is not an outward action). `../create-atomic-commit` is cited for the message convention, not dispatched as a gate — commit inline here with `git add`/`git commit`, so that skill's own confirmation is never rendered from this path: an atomic conventional commit (`../create-atomic-commit`). The journal is never staged: it is posted at the phase close below. Never push / open a PR here.

**g. Sync the journal, then PAUSE** at each phase boundary: `record.sh journal sync --phase implement` plus the run flags (`samuel:run`) and `--on-fail` (`../../reference/process-records.md` § Journal and drafts, § Authority to publish). It publishes only when the draft changed, keeps `living`, and reads the record back. Without authority to publish, keep the draft and report it as unposted. A non-zero exit or an unposted draft is a hard stop: the next session would resume from an older record. Then pause for human verification:

```
Phase {N} complete.
Automated: {PASS/FAIL + details}   ·   AC: {n}/{total}
Manual checks:
- [ ] {from plan}
Continue to Phase {N+1}? (Y/N)
```

**WAIT.** (Conductor: continue, recording assumptions; FIC between phases.) (attended-auto: print the block, then continue — the phase summary IS the announcement, so state the unchecked manual items rather than dropping them. A red automated check is a hard stop at every level; FIC between phases still applies.)

## Step 3: Completion

When all Steps are done, run `/samuel:interrogate` on the branch first — the author's own question, before `validate` asks the reviewer's. Its cuts are ordinary commits on the branch; a cut that removes behaviour something depends on is its one checkpoint. Then:

```
All steps complete for {item}.
AC: {n}/{total}   ·   Journal: D:n V:n T:n Q:{open}   ·   Interrogate: {deleted n / simplified n | nothing to cut}

NEXT (mandatory): /samuel:validate
```

## Context Management (FIC)

Create a handoff only at a phase boundary, and only when the harness has emitted a context warning or already compacted once: run `/samuel:session-handoff create`, STOP, and recommend resuming in a fresh session. Otherwise finish the phase and continue. The journal record + commits make resume clean.

## Important Guidelines

1. **Plan is the contract** — the Issue's Executor Plan.
2. **Respect dependencies** — never run a Step with unmet deps.
3. **Pause between phases** for human verification (except under the conductor, or `attended-auto`, which prints the phase block and continues — `../../reference/autonomy.md` § Which gates move). A red automated check is a hard stop at every level.
4. **STOP on mismatch** — never silently work around it.
5. **Journal proactively** — capture sub-threshold choices as they happen, not retroactively.
6. **Mandatory validation** after all steps.
7. **Declared e2e tier is a Step, not polish** — if the plan's Validation section carries an `**e2e tier:**` line, authoring or updating that journey is one of the Steps to execute, not optional follow-up.
8. **Blast radius before moving on** — a recorded decision isn't closed until its cross-issue impact is assessed (e.1); cross-issue comments always get a checkpoint.
9. **Least code** — the smallest change that meets each Acceptance Criterion: no helper with one caller, no option nobody passes, no re-implementation of something the repo already has, no vendored item nobody imports. A later simplify pass is not where code that never needed writing gets removed.

## Gotchas

_Add a line each time Claude trips on something._

- The journal is an **Issue record** drafted in private scratch — Write/Edit `journal.md`, sync it at phase close. Never commit it.
- There is no per-step "Done" status — progress is the AC checkboxes + journal. The work item closes via the PR's `Closes #N`, not here.
- Checking an AC replaces the whole Issue body — re-emit both marker sections.
- Plan-reality mismatch is a HARD STOP. Surface it; record the resolution as a decision + `V-NNN`.
- A retroactive journal misses the small choices it exists to capture. Populate during the phase.
- FIC happens BETWEEN phases, never mid-phase. Finish the current phase first.
- **A decision's blast radius is part of recording it** (e.1) — unexamined cross-issue impact is how dependent issues execute stale plans. Cross-issue comments always get a checkpoint; the conductor never posts them (impact map goes to the handoff).
