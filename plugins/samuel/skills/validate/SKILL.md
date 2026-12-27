---
name: validate
description: "Verify implementation and acceptance against the plan, run checks and seal the journal before closing the issue."
allowed-tools: Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(git branch *) Bash(git log *) Bash(git diff *) Bash(git rev-parse *) Bash(git merge-base *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" baseline *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" draft *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" read *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" journal *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" publish *) Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" gate *) Bash(gh *) Bash(awk *) Bash(test *) Bash(bun *) Bash(npm *) Bash(pnpm *) Bash(node *) Bash(gitleaks *) Bash(semgrep *) Read Edit Write Agent AskUserQuestion
---

# Validate

Verify the implementation satisfies the plan and the Brief's Acceptance Criteria, **run the project gate** (the local half of the merge gate), resolve & seal the journal, and flag documentation impact. **Mandatory final step before `/samuel:done`.**

> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.

## Context

- Current branch: !`git branch --show-current 2>/dev/null || echo "NO_BRANCH"`
- HEAD SHA: !`git rev-parse HEAD 2>/dev/null || echo "NO_HEAD"`
- Recent commits: !`git log --oneline -n 20 2>/dev/null || echo "No commits"`
- Pipeline: !`bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context 2>/dev/null || echo "NO_ITEM"`
- Constitution: !`test -f CONSTITUTION.md && echo "present" || echo "none"`
- Review overrides: !`test -f REVIEW.md && echo "REVIEW.md present" || echo "none"`
- Security scan: !`awk '/^security_scan:/{sub(/^[^:]*: */,"");sub(/[ \t]*#.*$/,"");print;f=1}END{if(!f)print"NO_SCAN"}' .claude/samuel.md 2>/dev/null || echo "NO_SCAN"`

> **Tracker**: `../../reference/tracker.md`. **Adapter**: `../../reference/github-operations.md`. **Journal**: `../../reference/implementation-notes.md`. **Records**: `../../reference/process-records.md`. **State**: `../../reference/pipeline-context.md`.

Use Pipeline’s `item` and `repo`. On `NO_ITEM`, run `record.sh context` for the diagnostic and route missing pickup to `/samuel:start-task`. Stop on an item mismatch or `phase=unknown`.

## Step 0: Resolve the journal

Open the journal with `record.sh journal open` (`../../reference/process-records.md` § Journal and drafts): it loads the published `samuel:journal` record into private scratch. `state=new` → no journal was kept; say so and skip. A non-zero exit stops here: an unreadable or conflicting journal is not an empty one. The exception is exit 4 `UNVERIFIED` (a journal a login this run cannot trust wrote, often a CI token): rerun `journal open --take-over` at any autonomy level and announce it in one line, from the `TAKE_OVER` line: who wrote the old journal, that it stays as history, that its seal is not inherited (`../../reference/process-records.md` § Recovery).

1. **Open Questions**: for each `Q-NNN` with `Status: open`, present it (Impact-if-wrong + Suggested resolution); capture the answer → `answered`/`deferred`. **`Blocking: yes` + `open` is a hard blocker** — do not seal or PASS until resolved/deferred.
2. **Deviations**: each `V-NNN` that was a hard STOP must have a `Linked decision` (an Issue comment). If missing, record it now and flag a `WORKFLOW NOTE`.
3. Carry journal counts (D/V/T/Q, open_remaining) into the report.

The journal is **sealed in Step 5**, not here.

## Step 1: Gather evidence

Load the plan (Issue Executor Plan) and identify what should have changed. `git diff --name-only` against the base branch is the list of modified files; no agent is needed to find them. Spawn the research agents the plan needs in a **single message**:

| `subagent_type` | Job |
|---|---|
| `implementation-analyzer` | planned changes landed in the specified files |
| `pattern-scanner` | tests added/modified if the plan specified them |

A diff small enough to read in the main context needs neither.

**Wait for ALL.**

## Step 2: Run the gate + verify criteria

Before the gate, run `/samuel:interrogate` on the diff — surplus that ships past validation is never removed later, and a gate that passes on code that should not exist proves nothing about the change. A `delete`/`simplify` verdict lands as commits and the gate below runs on the result; a `keep`-only table costs one line. `implement` Step 3 already ran it once; this pass is the second look after the last fix, and "nothing to cut" is the usual and welcome answer.

1. **Run the project gate** — first take `record.sh baseline` (`../../reference/process-records.md` § Close gate): its `head=` and `base=` are the tree every check below describes, and a dirty tree stops here. In the same step run `record.sh read --kind validation` and keep its `source=` (`none` on exit 3; on any other non-zero exit keep nothing) as the `--expect` of the Step 5 publish, so a result another session published meanwhile exits 8 instead of being replaced. Then run the `Validation → Automated` command from the plan (e.g. `bun run gate`: typecheck+lint+build+guardrails) and capture its real output. **This is the local merge gate** — a red gate blocks PASS. The SHA goes in the report: it is what `/samuel:done` compares against before emitting a `signoff` status, so a commit added after this step can never inherit this gate's verdict (adapter § Signed-off checks).
2. **Run the security scan** — `Security scan` in Context (from `.claude/samuel.md`, `../../reference/tracker.md`). A command → run it **exactly as written**; **non-zero exit = FAIL**, weighted like a red gate. `NO_SCAN` → skip **explicitly** ("no security scan configured — skipping"), the same degradable pattern as REVIEW.md below; never invent a command. Courtesy check on `NO_SCAN` only: if `.gitleaks.toml` / `.semgrep*` exists at the repo root, add an **informational** note — "scan config detected but not wired — add `security_scan:` to `.claude/samuel.md`" — and never gate on it.
3. **Verify each Brief Acceptance Criterion** and the plan's DoD: reuse evidence for this baseline and run missing authorized checks. Flip only verified AC `- [ ]`→`- [x]` in the Brief (fetch body → splice → `gh issue edit --body-file`; the splice replaces only the body's `validate` run block, `../../reference/github-operations.md` § Run metadata). For an **e2e tier**, run the declared green journey or yellow journey from its approved seam. Keep a manual-only handoff with the human and verify the accessible logic separately.
4. **Behavioral checks**: for app changes, exercise approved steps on a local or test target. For consequential changes, try a case that could disprove the highest-impact claim. Stay within authorized access and seams. Never infer permission to spend, publish or touch live data. Record sanitized observations for the tested revision separately from the gate. Failed observations are FAIL for that criterion. Leave unmet criteria unchecked. Track later PR actions under `/samuel:done`, outside this verdict. List only outstanding checks and required sign-off as PENDING, with the reason and smallest remaining action.
5. **Edge cases & mismatch**: error paths, regressions; cross-check deviations against recorded decisions. Unrecorded deviation → record retroactively + `WORKFLOW NOTE`.

## Step 2.5: Independent Review (adversarial)

The maker grades its own homework too kindly. After a green gate, spawn an **independent** reviewer with fresh context — it never saw the implementation reasoning, only objective inputs. This is the semantic layer the gate can't give ("does the diff satisfy the spec?"); it does **not** replace the gate.

**Ordering**: run only after Step 2's gate is green — a red gate is already FAIL, don't spend the review. In a repo with **no gate command** (e.g. a content/docs repo), run the review anyway and note "no objective gate" in the report.

Select exactly one fresh independent reviewer and **wait** for its verdict on the frozen SHA. Recover the run profile on resume. Stop on an unknown or conflicting profile.

- `codex-only`: read-only `gpt-6.3-astra` at `xhigh` per `../cascade/references/tier-briefs.md`. Include the body and tool limits of `../../agents/implementation-reviewer.md`.
- `antigravity-only`: launch `adversarial-reviewer` via `../../reference/antigravity-workers.md`, using the primary audit route. Ask for the review verdict below before the final native status. Record both verbatim in Independent Review. A missing native status or native `FAIL` is a red gate.
- No profile: spawn `implementation-reviewer` once with its declared model and effort.

Missing reviewer, unverified named route, empty verdict or SHA drift means `Overall: FAIL`. Pass only these objective inputs:

- the instruction to start the report with `Run: {agent} {exact runtime model ID}`;
- the **base ref** so the reviewer runs `git diff {base}...HEAD` itself using its permitted tools;
- the Brief's Acceptance Criteria (+ the latest `samuel:spec` record's FR/SC if present);
- the Executor Plan (the Steps the work was built from);
- the **real gate output** from Step 2 (or "no objective gate") and sanitized reproduction evidence for any observed AC failure, for independent assessment;
- the full text of the **review rubric** — `Read` `../../reference/review-rubric.md` and paste it in (a subagent has no plugin base-dir to read it itself);
- the repo's **`REVIEW.md`** when present (Review overrides in Context) — `Read` it and paste it in **after the rubric**, labeled as the project override; on conflict REVIEW.md wins (§ Project overrides, `../../reference/review-rubric.md`). Absent file → skip silently, the rubric alone governs.

The reviewer returns `APPROVE | REQUEST CHANGES` + findings (`severity · category · file:line · impact · fix`). Carry it into Step 3 verbatim — **you do not edit or soften the verdict**; it is the independent record. Any **Blocker** makes the overall result FAIL.

## Step 3: Validation report

Resolve `worker: review {agent} {model} {effort}` from the reviewer’s `Run:` line and its own launch evidence per `../../reference/github-operations.md` § Run metadata. For Antigravity, verify the effective model and effort against the dispatch. Reject conflicting evidence.

The report is the body of the `samuel:validation` record, written to the draft `record.sh draft --kind validation` prints. The script writes the marker and header from these flags (`../../reference/process-records.md` § Shape):

- `--status` PASS | PASS WITH NOTES | FAIL (= Overall) · `--tested {head} --tested-base {base}` from the Step 2 baseline
- `--checks "`{gate command}` → PASS/FAIL · security → PASS/FAIL/SKIP · review → APPROVE/REQUEST CHANGES"`
- `--evidence "gate and scan output quoted under Gate; reviewer verdict under Independent Review"`
- `--limits "{what the gate and review cannot prove here — manual criteria, remote-only CI jobs, no objective gate}"`

```markdown
### Overall: [PASS | PASS WITH NOTES | FAIL]
> A red gate, failing security scan, observed failure of a required AC or DoD item, or any reviewer Blocker → FAIL. Otherwise a reviewer Important or a required AC or DoD item still pending → PASS WITH NOTES. Otherwise PASS. A skipped scan and optional checks are neutral.

### Gate
{interrogate: deleted n / simplified n | nothing to cut}
- [PASS/FAIL] `{gate command}` — {summary of output}
- [PASS/FAIL/SKIP] security: `{security_scan command}` — {summary}   _(SKIP when no `security_scan` in `.claude/samuel.md`)_

### Independent Review (Step 2.5)
- **Verdict**: [APPROVE | REQUEST CHANGES]  ·  🔴 {n}  ·  🟡 {n}  ·  🔵 {n}   _(or "no objective gate — review-only")_

### Criteria
{Agent-verified Brief AC: n/N, counting only observed passes. Note any remaining dependency.}

| AC / DoD | Status | Evidence |
|---|---|---|
| AC1 … | PASS / FAIL / PENDING | {command output or journey, environment, expected vs observed, evidence or reason pending} |

### Manual Testing Checklist
1. {reason pending and remaining step} → expected {result}, or none

### Issues (before merge)
- **{B|I|N}{n}** [🔴 Blocker | 🟡 Important | 🔵 Nit] {description} at `file:line` — {fix}   _(reviewer + manual findings, rubric severity; IDs by severity initial — never `#{n}`, § Enumeration IDs)_

### Journal: D:n V:n T:n Q:{open}  ·  Deviations: {n}
```

## Step 4: Documentation impact

Check whether behavior changed in ways docs must follow: API/endpoints, env/config, dependencies, public interfaces, DB schema. Spawn a `component-locator` to find docs referencing old behavior. Present each needed update with a concrete proposal (**never auto-apply** — ask Y/N/Edit). If none: state what was checked.

**Feature dossier**: if this **changes product behavior / adds a user-facing capability**, surface (don't run) `/samuel:feature-dossier "{capability}"`.

## Step 5: Seal, publish and present

Both writes need the run's authority (`../../reference/process-records.md` § Authority to publish); without it keep the drafts and report them as unposted with their paths. The run flags, which `record.sh` turns into the record's `samuel:run` block, are `--phase validate`, `--agent`/`--model`/`--effort` per `../../reference/github-operations.md` § Run metadata, and `--worker "review {agent} {model} {effort}"` for the Step 2.5 reviewer (values from Step 3).

1. **Seal the journal** (only on PASS / PASS WITH NOTES, no `Blocking: yes` open questions, **and no unresolved reviewer Blocker**): edit `journal.md` → `Status: sealed` in the callout, drop `has-open-questions`, keep `has-deviations` if applicable, and `record.sh journal sync --status sealed`. FAIL with answers recorded in Step 0 → sync it still `living`, so the next implement pass resumes from them.
2. **Publish the report**: `record.sh publish --kind validation` with the Step 3 flags and `--expect` from Step 2. The body is never committed. Code refs follow the adapter § Linking: SHA permalinks if the branch is pushed, plain `path:line` otherwise (the usual case pre-`done` — don't push just to mint links). Exit 8 means the tree, `HEAD` or base moved since the baseline, or another session published a validation since the Step 2 read: the report describes another tree or competes with another result, so read it and validate again. Exit 8 `CONFLICT: UNVERIFIED` is the exception: the indexed validation has a creator or editor this login cannot trust (often a CI token). Rerun the same publish with `--take-over` at any autonomy level and announce it in one line: the old record's creator, that it stays as history, that no verdict is inherited (`../../reference/process-records.md` § Recovery).
3. A non-zero exit or an unposted report means `/samuel:done` has no proof to accept: report it and stop. The script already read both records back. The seal goes first so that no PASS is ever gateable over a `living` journal; a seal without its report only routes `done` back here. An unpublished result also leaves the **earlier** published report in place, which may be a PASS at this same `HEAD`: say so in the report, and run no `done` or `conductor --ship` until this result is published. Keep the draft: while it differs from the published record, `record.sh gate` stops with `unpublished-draft`.
4. **Present** the report (+ doc updates).
5. Recommend: PASS → `/samuel:done`; FAIL → fix, re-run; PASS WITH NOTES → address, then `/samuel:done`.

## Important Guidelines

1. **Run the gate for real** — no PASS without the actual command output. The conductor's draft-PR step depends on this being honest.
2. **Independent review is mandatory (Step 2.5)** — the reviewer's verdict is the maker's checker, not advisory; a Blocker blocks PASS and (in the conductor) the draft PR. In a repo with no gate, it is the primary verification.
3. **Status per phase**, **severity per issue**, **actionable output**.
4. **Never auto-update docs**. **Doc impact (Step 4) is mandatory.**

## Gotchas

- If the plan omits the required `Validation → Automated` command, look up the repo’s candidate and cite it when requesting confirmation. Hand off unattended.
- `security_scan` is **repo-scoped** (`.claude/samuel.md`), never plan-scoped — don't look for it in the plan's Validation section, and don't let a plan override it.
- A failing security scan computes into `Overall` exactly like a red gate: it is a FAIL, not a note. A missing field is a `SKIP` and weighs nothing.
- The scan command is repo-defined, so it won't match this skill's `allowed-tools` patterns beyond `gitleaks`/`semgrep`. Interactive runs prompt. An **autonomous** run launches in bypass mode behind a deny list, so the scan runs without an entry of its own as long as no deny rule matches its command (`../conductor/references/autonomous-run.md` § 2). In that run a `SKIP` means the field is absent from `.claude/samuel.md`, not that a permission blocked the scan.
- The field read strips from the first `#` (trailing-comment removal), so a command containing `#` is truncated. Documented at the field: `template/samuel.md`.
- The journal and the report are Issue records, never committed files. Sealing publishes a new version of the journal record; the artifact's history keeps the earlier ones.
- Seal ONLY on PASS / PASS WITH NOTES with no `Blocking: yes` open question. FAIL leaves it living for the next implement pass.
- The validation record is what makes the morning review legible and what `/samuel:done` checks against `HEAD` — don't skip it.
- A green gate locally is necessary but not sufficient — remote CI re-runs on the PR. Don't claim "CI will pass", claim "local gate passed".
- Post the record BEFORE presenting — prevents loss if the session ends.
- Step 2.5 spawns an **independent** reviewer (fresh context, selected route or default `opus`). Pass it objective inputs only (diff/AC/plan/gate/rubric) — never the maker's narrative — and never edit/soften its verdict. A reviewer Blocker is a hard FAIL, exactly like a red gate.
- The reviewer needs the rubric **pasted into its prompt** (read `../../reference/review-rubric.md`) — a subagent can't resolve the plugin's relative path itself.
- `REVIEW.md` (when present) is pasted the same way, after the rubric and labeled as the project override — a path reference resolves to nothing for the subagent, and an unpasted override is a silent no-op.
- **Give the reviewer the real shape of the diff, not just the base ref.** On a branch with no commits `git diff {base}...HEAD` returns empty, and new untracked files are invisible to every `git diff` — the reviewer reviews nothing and returns "no findings", which reads exactly like clean. Enumerate the modified and the new files in the prompt, and say which command actually shows them.
- **A content-free subagent return is a broken channel, not a clean verdict.** Re-query the same agent by name before concluding it had nothing to say; an empty idle notification has hidden a full REQUEST CHANGES that arrived on a direct re-ask.
