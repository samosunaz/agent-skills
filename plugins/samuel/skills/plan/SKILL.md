---
name: plan
description: "Write a GitHub issue brief and Executor Plan with human checkpoints before implementing a feature or refactor."
allowed-tools: Bash(awk *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(gh *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" read *) Bash(which *) Bash(printf *) Bash(test *) Read Write Edit Agent ExitPlanMode AskUserQuestion Skill
---

# Create Plan

Five phases with checkpoints resolved by the active mode. The output is a **self-contained artifact** — a human **Brief** + an **Executor Plan** written for a context-less agent — persisted to the Issue body. Format: `../../reference/plan-templates.md`.

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it, and gate plan approval with `ExitPlanMode`; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets recorded instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Critical Rules

1. **No Open Questions**: unresolved questions at end of Phase 2 → STOP and loop back. A plan with ambiguity cannot be picked up unattended.
2. **Checkpoints** follow the resolved mode. Honor explicit requests to pause. Never infer implementation or GitHub write access from planning alone. Keep the plan and decision record local until the corresponding writes are authorized. The conductor retains its own recording contract.
3. **Self-contained bar**: the Executor Plan must pass the quality bar in `plan-templates.md` — a fresh agent finishes it with no chat history.

## Context

- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Pipeline: !`bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context 2>/dev/null || echo "NO_ITEM"`
- Constitution: !`test -f CONSTITUTION.md && echo "present" || echo "none"`

> **Tracker**: `../../reference/tracker.md`. Adapter: `../../reference/github-operations.md`. **Plan format**: `../../reference/plan-templates.md`. **Pipeline state**: `../../reference/pipeline-context.md`. If the Issue has a `samuel:spec` record (`../../reference/process-records.md`), read the latest one first — its FR/SC gate this plan.

Use the explicit Issue number when provided, otherwise Pipeline’s `item`. With `NO_ITEM`, resolve `repo` from `.claude/samuel.md` per `tracker.md`. Only create an Issue if none was identified.

## Phase 1: UNDERSTAND

**Goal**: complete context, no assumptions.

1. Read all referenced files/items in main context. If the item already has a **Brief** (created at triage), read it. If the Issue has a `samuel:spec` record, read it FIRST (`record.sh read --kind spec`, `../../reference/process-records.md` § Commands). If `Constitution: present`, read `CONSTITUTION.md` and add a Constitution Check to Phase 2. Read the body, **comments** and parent together (`gh issue view {item} -R {repo} --json body,comments,parent`). `**Decision` records and `**Upstream decision` impact notices are standing constraints on the design — fold them in before choosing an approach. If `parent` is present, follow `parent.url` and skim any ADR it references (adapter § Blast radius).
2. Spawn the sub-agents the item needs, in a **single message**:

   | `subagent_type` | Purpose |
   |---|---|
   | `component-locator` | WHERE relevant files/components live |
   | `implementation-analyzer` | HOW current code works |
   | `pattern-scanner` | existing patterns to follow |

   Skip an agent whose question step 1 already answered: a Brief that names its files needs no locator, and a lookup that takes a handful of tool calls stays in the main context.

3. Wait for ALL. Synthesize.

**Checkpoint 1**: present understanding + findings + questions. **WAIT.** (attended-auto: summarize the resolved scope and continue when no blocking question remains.)

## Phase 2: DESIGN

Before choosing a design, apply the **Approach** test in `../../reference/plan-templates.md`. Resolve routine details from evidence. Group independent decisions still needed from the user at the applicable checkpoint, each with a recommendation and its trade-off.

Compare viable approaches that materially differ in cost, risk or behavior. If only one meets the constraints, explain why with `file:line` evidence.

**Checkpoint 2**: recommend a design with its trade-offs and effort. **WAIT for choice.** (attended-auto: choose a reversible design supported by the repo within the agreed constraints. Ask if the choice changes product behavior, cost or a public contract.)

Record the decision locally. When authorized to post the decision, use `gh issue comment {item} -R {repo} --body "**Decision:** {chosen approach} — {why}. (phase: plan)"`

Every issue body this skill writes, on create or rewrite, and every Issue comment it posts carries a `samuel:run` block, `phase: plan`, per [Run metadata](../../reference/github-operations.md#run-metadata--who-produced-this-artifact). A rewrite replaces the `plan` block in its place and re-emits the others byte-identical.

**No Open Questions Gate**: verify all ambiguities resolved. If ANY remain → ask now. (An undecided plan is not pickup-ready.)

## Phase 3: STRUCTURE

**Goal**: agree on the skeleton before writing detail.

1. Group work into ordered **Steps** with files, changes and verification. Keep cohesive changes together. Consider separate items for independent dependencies, verification or rollback (`../../reference/plan-templates.md`). Creating issues requires explicit authorization.
2. Identify dependencies between Steps — **and between this item and sibling issues** (an epic split, an upstream decision, another open item whose merged code this plan assumes). Step order lives in the plan; inter-issue order is a native `blockedBy` edge, declared in Phase 4.
3. Define **success criteria** per the plan template. Separate the gate command, agent-run checks and steps requiring a human. If the target repo has an e2e app, decide the journey's **e2e tier** now (green/yellow/manual-only, per the repo's e2e standard doc) and record it in the plan's Validation section.

4. Derive the **testing seams** — where the tests for this change observe behavior — when the repo has a test runner (a `test` script, a `phpunit.xml`/`pytest.ini`, a test target in the gate command). Prefer seams already under test and cite the prior art `file:line`. No runner → the section is `none — repo has no test suite`. Rules: `../../reference/testing-seams.md`.

**Checkpoint 3**: present Steps, criteria, the testing seams, out-of-scope. **WAIT for approval.** (attended-auto: for a local draft only, present proposed seams and finish without committing to them. Otherwise reuse an explicit approval of unchanged steps, criteria and testing seams. New or missing seams require a decision before adoption.) Seams are agreed here, before the plan is written — approving one authorizes tests to be written there and nowhere else.

## Phase 4: WRITE

Without authorization to update GitHub, deliver the complete draft locally and stop before persistence. Do not change labels, dependencies or task state, or claim that the plan was published.

**Goal**: persist the Brief + Executor Plan to the Issue body. Build both sections per `plan-templates.md` (decisive, self-contained, evidence-backed, guardrails embedded, exact gate command).

**Write the TL;DR last** (four lines, top of the brief section — spec: adapter § TL;DR). It's a compression of the finished plan, so it can only be written once the plan exists. Its `Caveat:` line is where the plan's one real hazard surfaces — the breaking change, the still-open dependency, the decision that constrains siblings. If nothing qualifies, say `None`; inventing a hazard trains the reader to skip the line.

1. If an item was identified: fetch the current body, refresh the `<!-- samuel:brief -->` section, preserving `spec_required` and record index lines, fill the `<!-- samuel:plan -->` section. Write the composed body to a temp file (`Write`), then:
   ```bash
   gh issue edit {item} -R {repo} --body-file /tmp/issue-{item}.md
   gh issue edit {item} -R {repo} --add-label pipeline:planned --remove-label pipeline:triage
   ```
2. If no item was identified: create one —
   ```bash
   gh issue create -R {repo} --title "{type}: {summary}" --label "type:{t},priority:{p},pipeline:planned" --body-file /tmp/issue-new.md
   ```
   Use the returned Issue number for the rest of this invocation.
3. **Declare inter-issue edges**: for each sibling dependency identified in Phase 3, declare the native `blockedBy` edge — read-then-add, never blind-add (adapter § Issue dependencies). `/samuel:waves` computes execution order from this graph; a dependency that lives only in the plan's prose is invisible to it.

> `--body` / `--body-file` replaces the WHOLE body — always include both marker sections.
> Code cited anywhere in the body → **SHA permalink**, never plain `path:line` (adapter § Linking) — the Issue outlives file moves. Exception: the plan's `### Relevant code` stays plain relative paths (the drift check machine-reads them).

**Checkpoint 4**: report the Issue URL and the label flip in one line and continue. The ROUTE question in Phase 5 is this phase's prompt: the write is verifiable from the URL and reversible with one more `gh issue edit`.

## Phase 5: PRESENT

1. **Self-contained check**: re-read the Executor Plan against the `plan-templates.md` litmus test ("a fresh agent finishes it with no chat"). If it would stall, fix it before presenting.
2. Present: title, summary, the Steps table, key decisions. Show the Issue URL and note it's `pipeline:planned` (mark `pipeline:ready` once dependencies are clear, so autopilot can pick it up).
   - **The unknowns seam** (canonical heuristics: `../../reference/pipeline.md` § The unknowns seam): if a heuristic fired while planning (AC empty/unmeasurable, `TBD` markers, `pattern-scanner` found nothing for code the plan assumes exists), suggest `/samuel:find-unknowns {item}` (preflight) before promoting — an offer, never a launch.
   - **Autonomous** (under `/samuel:conductor`): eligibility is necessary, not sufficient — promotion to `pipeline:ready` REQUIRES a preflight verdict `READY`. `HOLD` → stay `pipeline:planned`, post the unknowns comment.
3. **ROUTE — now or defer.** (attended-auto: follow a stated route without asking again. Start implementation only when requested, the plan is approved and dependencies are clear. A plan-only request ends with the plan. Never infer ready promotion.)

   If a route decision is still needed, ask with `AskUserQuestion` (**implement now** / **defer it**); runtimes without it present the same two options as text and **WAIT**. Lead with a recommendation and cite its evidence — whether any decision is still open (unresolved trade-off, an unmet dependency, or an AC that couldn't be written as a measurable outcome) and whether an unknowns heuristic fired above:

   | State | Recommendation |
   |---|---|
   | No open decision, no heuristic fired | **Now**. The plan is freshest right now and you already hold the context it assumes. |
   | A heuristic fired | **Preflight first** — `/samuel:find-unknowns {item}`, then decide. Don't promote to `pipeline:ready` on a `HOLD`. |
   | An open decision remains | **Defer** and close the decision first; a plan with ambiguity can't be picked up unattended (Critical Rule 1). |

   Then route:
   - **Now** → if the branch does not resolve to this item, pick it up via `/samuel:start-task {item}` first. Then dispatch `/samuel:implement` in this same turn via the Skill tool (or `/samuel:analyze` first for multi-story / constitution-sensitive work). Don't restate the plan; implement's own phase gate is the next checkpoint.
   - **Defer** → the Executor Plan becomes the only carrier. Re-read it the way a cold agent would (the `plan-templates.md` litmus test) and patch whatever still lives only in this chat, then set `pipeline:ready` if it's unblocked — unblocked means a complete `blockedBy` list with no OPEN blocker (adapter § Issue dependencies), not an impression from the body — so autopilot can pick it up.

## Gotchas

- The Executor Plan must be **decisive** — no "figure out X" / "the existing helper". Replace every dangling reference with a concrete `file:line`, or it can't run unattended.
- Editing the body replaces it — re-emit the Brief section verbatim when you fill the plan section. That includes the TL;DR block: it sits inside the brief markers and has none of its own, and the record index lines (`> **{Kind} record:** …`) at its end (`../../reference/process-records.md` § Index and source). A dropped line stops every read with `index missing` and the exact line to restore (§ Recovery).
- A TL;DR written from the chat instead of from the finished plan drifts from it silently — write it last, reading the plan, not your memory of the conversation.
- Re-planning an existing item **refreshes** the TL;DR; a stale `Caveat:` describing a hazard that got designed away is worse than no line at all.
- `pipeline:planned` ≠ pickable. Only `pipeline:ready` (planned + unblocked) is the autopilot inbox.
- Inter-issue dependencies go in the native `blockedBy` graph, never only in prose — `/samuel:waves` dispatches from the graph, so an edge described in the body but not declared puts two dependent items in the same wave. Re-adding an existing edge fails loudly: read-then-add (adapter § Issue dependencies).
- When Issue updates are authorized, record the Phase 2 decision on the Issue so validation and closure can find it.
- Autonomous promotion needs a preflight `READY` (`/samuel:find-unknowns {item}`), not just eligibility — `HOLD` stays `planned`. Interactive runs only *suggest* the preflight, when a heuristic fired.
- The e2e tier is a plan-time decision — a plan without it is not pickup-ready in repos with an e2e app.
- Comments ride the fetch — an `Upstream decision` notice ignored at planning resurfaces as decision drift at pickup. Address it in the plan (or rebut it in a comment), don't skip it.
- Ask for the route only when the request leaves a real choice. A stated route still requires its prerequisites.
- Answering "now" means **dispatching** `/samuel:implement` in the same turn, not telling the user to type it. Implement's own phase gate is the next checkpoint, so chaining skips no approval.
- The ROUTE recommendation must **cite** its inputs (open decision? heuristic fired?). An uncited "I'd leave it for later" is a guess the user cannot check.

## Sub-Agent Rules

- Spawn the agents the item needs in a **single message**. Focused prompts. Researchers, not decision-makers. Wait for ALL before synthesizing.

## Rules

- **Parallel first**, **evidence-based** (`file:line`), **incremental approval** (validate structure before writing 500 lines), **idempotent phases** before Phase 4.
