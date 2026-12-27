---
name: spec
description: "Write a feature spec with prioritized stories, requirements and measurable success criteria on request or when spec_required."
allowed-tools: Bash(awk *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(git rev-parse *) Bash(git branch *) Bash(git merge-base *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" read *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" draft *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" publish *) Bash(date *) Bash(cat *) Bash(gh *) Read Edit Write Agent AskUserQuestion
---

# Spec

Generate the canonical Spec doc for a feature. The spec captures **WHAT** users need and **WHY** in plain language. Implementation details (HOW) belong in `/samuel:plan` later.

Run when the Issue says `spec_required: true` or the user explicitly requests a spec. Bugs and small features normally go straight to `/samuel:plan`.

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets recorded instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Pipeline Position

```
/samuel:start-task → /samuel:spec → /samuel:plan → ...
                      ↑ YOU ARE HERE (if required or requested)
```

## Critical Rules

1. **WHAT and WHY, not HOW.** No tech stack, no framework names, no API shapes, no code structure. Those belong in the plan doc.
2. **Spec gates the plan.** `/samuel:plan` reads this doc. A weak spec produces a weak plan.
3. **Clarify consequential gaps.** Document low-risk assumptions. Leave decisions that change scope or acceptance with the user.
4. **SC-### must be technology-agnostic and measurable.** "API returns under 200ms" is wrong; "Users see results within 1 second" is right.
5. **Constitution awareness.** If `CONSTITUTION.md` exists at repo root, verify the spec does not violate a MUST principle. Surface conflicts; do not silently work around them.

## Context

- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`
- Date: !`date '+%Y-%m-%d'`
- Repo root: !`git rev-parse --show-toplevel 2>/dev/null || echo "NO_REPO_ROOT"`
- Pipeline: !`bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context 2>/dev/null || echo "NO_ITEM"`

> **Tracker**: `../../reference/tracker.md`. **State**: `../../reference/pipeline-context.md`. **Records**: `../../reference/process-records.md` — the spec is a `samuel:spec` record on the Issue, never a committed file.

## Pre-checks

On `NO_ITEM`, run `record.sh context` for the diagnostic. Use `/samuel:start-task` for a missing branch. Stop on `phase=unknown`.

If `item` is set, read the `samuel:spec` record with `record.sh read --kind spec` (`../../reference/process-records.md` § Commands). If one exists (any source, including a legacy comment), resolve the active mode before presenting options.

```
A spec record already exists on #{item}: {url}.
  1. Iterate mode (read + surgical edits per the mode below). [default]
  2. Overwrite (treat current as draft scrap).
  3. Abort.
```

WAIT for choice. (attended-auto: announce Iterate and preserve unrelated content. Apply only requested, unambiguous edits. Overwrite requires explicit approval.)

## Phase 1: GATHER

1. Confirm `slug`, `item`, `spec_required` and `constitution` from Pipeline.
2. **Read the work item** — `gh issue view {item} -R {repo}` (the Brief seeds the requirements). Use its TL;DR/Scope/AC.
3. **Read `CONSTITUTION.md`** if present. Extract MUST/SHOULD principles.

If there is no item content, proceed from the user's invocation prompt.

## Phase 2: DRAFT

Generate the spec following `references/spec-template.md` — frontmatter + User Scenarios (Story by priority with Independent Verification and Given/When/Then), Edge Cases, Requirements (FR-### MUST), Key Entities, Success Criteria (SC-### measurable + technology-agnostic), Assumptions, Out of Scope, Clarifications log.

### Drafting rules
- Ground defaults in the task and project context. Record why each is safe to assume.
- Mark unresolved decisions inline with `[NEEDS CLARIFICATION: question]`.
- Every FR must be testable. "User-friendly" is not testable; "Users can complete signup in 3 clicks" is.
- Every SC must be verifiable without knowing implementation details.

## Phase 3: CLARIFY (interactive, optional)

Reuse evidence from the brief, code and prior answers. Group independent material decisions with a recommendation and trade-off for each. Wait for prerequisite answers before asking dependent questions. A partial reply settles only the decisions it clearly addresses. Accept precise answers of any length. Preserve conditions and exceptions in the matching requirement and record the Q&A in `## Clarifications > ### Session {YYYY-MM-DD}`. Ask a follow-up only if the answer leaves a material ambiguity. Save the body to the private draft that `record.sh draft --kind spec` prints, after each integration (`../../reference/process-records.md` § Journal and drafts).

Skip the interview when no critical ambiguity remains. Stop asking when the user says "done". Keep unresolved decisions visible in the draft.

## Phase 4: VALIDATE

Run the Spec Quality Checklist: no implementation details, focused on user value, readable by non-technical stakeholders, all mandatory sections present, zero `[NEEDS CLARIFICATION]` remaining, every FR testable, every SC measurable + technology-agnostic, Given/When/Then scenarios, edge cases identified, scope bounded, assumptions documented. If `CONSTITUTION.md` present, verify no MUST violation.

| Outcome | Action |
|---|---|
| All pass | Proceed to PERSIST. |
| Failures | Show what failed and refine. If still blocked after three attempts, report the remaining failures and stop before PERSIST. |
| `[NEEDS CLARIFICATION]` remain | Resume Phase 3 if the user is still answering. Otherwise report the open decisions and stop before PERSIST. |

## Phase 5: PERSIST

Publish the draft as the `samuel:spec` record: `record.sh publish --kind spec --status draft|clarified --phase spec` plus the run flags (`samuel:run`, `../../reference/github-operations.md` § Run metadata) and `--on-fail` (`../../reference/process-records.md` § Commands, § Authority to publish). The script reads it back, so plan, analyze, validate and any headless session read the same text. Iterate mode publishes a new version of the same record. Nothing is committed. Without authority to publish, keep the draft and report it as unposted with its path. Exit 8 `CONFLICT: UNVERIFIED` (an indexed spec this login cannot trust): rerun the same publish with `--take-over` and announce it in one line (old creator, kept as history, nothing inherited), § Recovery.

## Phase 6: PRESENT

```
Spec record published: {url}

Summary:
- User Stories: {N} (P1: {n}, P2: {n}, P3: {n})
- Functional Requirements: {N} FR-###
- Success Criteria: {N} SC-###
- Edge Cases: {N} · Assumptions: {N}
- Constitution check: {aligned / N violations / N/A}
{if clarifications ran:} - Clarifications resolved: {N}

Next: /samuel:plan — decomposes the spec into a technical plan with phases.
```

## Pipeline integration

- **Read by**: `/samuel:plan` (UNDERSTAND), `/samuel:analyze` (consistency), `/samuel:validate` (independent verification).
- **Modifies**: the Issue (the `samuel:spec` record and its index line).
- **Triggered by**: `/samuel:start-task` when `spec_required: true`, or manual invocation.

## Gotchas

- WHAT and WHY only. Tech stack belongs in the plan doc, NOT here.
- SC-### must be technology-agnostic. "API < 200ms" is wrong; "Users see results in < 1s" is right.
- User Stories without `Independent Verification` are a smell. Rewrite to be independent or merge into a parent story.
- The spec is an Issue record — draft it in scratch, post it, never commit it.
- Iterate mode preserves existing work. Confirm any material change to scope or acceptance first. Don't wholesale rewrite unless Overwrite was chosen.
- Without an explicit request or `spec_required=true`, route to `/samuel:plan`.
