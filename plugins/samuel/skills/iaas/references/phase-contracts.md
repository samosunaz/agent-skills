# IAAS phase contracts and the launch recipe

> Spoke of `../SKILL.md`. The hub decides which phase runs next and when the loop stops; this file
> carries what each phase is told, how the processes are chained, and the model routing.

## Why the contract is a file, not an argument

Each phase is a separate process with **no memory of the previous one**. Everything it needs travels
in two places: this contract on **stdin**, and the state already on GitHub (the Issue body, the PR
diff, the previous pass's marker comment). A multi-paragraph contract passed as a command-line
argument hits the shell's quoting rules and length limits, so write it to a file and pipe it in.

Write the contracts under a run-scoped directory (`/tmp/iaas-{item}/`) so a second item running in
parallel cannot overwrite them.

For the Implement phase, the launcher verifies `record.sh context` in the target checkout before dispatch. The branch must be `{type}/{N}-{slug}` with the requested item and a known phase. Resolve it before starting any restricted worker.

## Standing rules — every phase gets this block appended

Every phase also gets one **Run metadata** line, filled with the values this launch actually used
(never invented) — `{job_id}` is this iaas run's id when one is tracked, omitted otherwise:

```
Run metadata: agent={agent} model={model} effort={effort} run={job_id}
```

Fill `{agent}` from the actual phase engine. For named profiles the coordinator retains publication and records delegated work in `worker:` lines. Replace worker instructions to push, post or change PR state with a request for the pending artifact.

Whatever the phase posts to GitHub (PR body, review, resolution comment, simplify-pass comment)
carries a `samuel:run` block built from that line, per `../../../reference/github-operations.md` §
Run metadata — `phase` is the one field the launcher does not inject, because it is the phase's own
identity (`implement` / `audit` / `address` / `simplify`) and the skill it runs already knows it.

```markdown
## Standing rules (all phases)

- Work ONLY inside this worktree. Never touch the main checkout or another worktree.
- Never run `git merge`, `git rebase`, `git gc`, or `git stash -u`. Never switch branches.
  Repairing a branch after a mid-run change to the base is the coordinator's job, not yours.
- Read the repo `CLAUDE.md` (auto-loaded) plus any nested `CLAUDE.md` covering the files you touch,
  BEFORE editing them.
- Gate discipline: run the repo gate redirected to a file and read the exit code — never pipe it.
  A red gate blocks the phase: fix and rerun, do not proceed.
- Signing: after every push of new commits run the repo's signoff command when `.claude/samuel.md`
  declares one. Never sign a SHA the gate did not run against.
- PR bodies and comments: English, impersonal, no AI attribution, no names. Reference the item with
  "Part of #<item>" — never "Closes #<item>", which would close it on merge before review.
- Premises marked [verify] are the coordinator's, not ground truth. If the code contradicts one, do
  NOT force the plan: adapt when the fix is obvious, otherwise stop and explain the contradiction.
- Reserve budget to finish. Committing, pushing, and the phase's required GitHub action must all
  happen before the turn limit.
- A message with no tool call ends this phase: `claude -p` exits 0 and the chain moves on. Do not end
  the turn with a summary that announces the next step, an offer to continue, or a list of choices
  that block nothing; put status notes in the same message as your next tool call.
- An error, a timeout, a locked file, an empty result or a failing tool is an ordinary obstacle, not
  a reason to stop: diagnose it, then work through it with the access you have (wait and retry, fix
  the request, use another tool). A blocker someone put there on purpose (a denied permission, a
  path the contract excludes, a red gate) is left alone and reported.
- Your final message is read by a machine: what you did, the PR URL, gate status, deviations, open
  concerns. No padding.
```

## Phase 1 — IMPLEMENT

Runs `/samuel:implement`, then `/samuel:done --draft`.

```markdown
# Phase 1 — IMPLEMENT item #{N}

You are in worktree {path} on branch {branch}, based on origin/{default}.

Run metadata: agent={agent} model={model} effort={effort} run={job_id}

Task: implement item #{N} end to end. Start by reading the Issue — its body is the spec, and its
Executor Plan is self-contained.

Design latitude: {what the executor may choose, and the constraint that bounds it}.
[verify] {premises the coordinator believes but has not confirmed}.

Definition of done:
- Every Acceptance Criterion in the Brief met.
- Least code: the smallest change that meets every criterion (no helper with one caller, no option
  nobody passes, no copy of something the repo already has, no vendored item nobody imports).
- Tests only at the seams the plan declared in `### Testing seams` (see `/samuel:tdd`); a Step that
  needs an undeclared seam is a plan-reality mismatch — stop and say so.
- The repo gate green.
- Commit, push the branch, sign the gate, then open a DRAFT PR titled "{type}: {summary}" with a
  concise body carrying "Part of #{N}" and a `samuel:run` block stamped `phase: implement` from the
  Run metadata line above (`/samuel:done`'s § Run metadata rule).
```

## Phase 2 — AUDIT (round P)

Runs `/samuel:pr-self-audit`. **This phase changes no code.**

```markdown
# Phase 2 — AUDIT item #{N}, round {P}

You are in the worktree for branch {branch}. A draft PR exists for it.

Run metadata: agent={agent} model={model} effort={effort} run={job_id}

Task: adversarial review of the PR against item #{N}. Read the Issue, the full diff, and the code in
the tree. Verify by EXECUTING, from round 1: run the item's focused tests, then write and run at
least one adversarial case of your own for every acceptance criterion that names an order, a
de-duplication, a boundary or an "in every branch" shape, and remove it again before you finish. A
verdict earned by reading alone must say so in its first line. Hunt for:
Acceptance Criteria not actually met, bugs the diff introduces, contract violations (CLAUDE.md,
REVIEW.md, CONSTITUTION.md), vacuous tests, silent behavior changes outside scope, and solution fit
(a reinvented wheel, a needless dependency, speculative generality, a broken public contract).

Severity, categories, the 80% confidence bar and what is NOT worth flagging: the review rubric.
Judge honestly — a clean implementation deserves a short clean verdict, and "no findings" is a
complete result. Never pad with nits to look thorough.

{if P > 1:} Round {P} is a DELTA. Review what changed since round {P-1}'s reviewed SHA, and
re-verify that round's findings ({IDs}) against the code at the current head. The author's
resolution comment says where to look; it is never the evidence. The rest is not re-litigated.

Deliverable: exactly ONE PR review whose body opens with the pass marker, carries the scope line
when this is a delta, and states **Verdict: APPROVE | APPROVE WITH COMMENTS | REQUEST CHANGES**,
then each finding with its ID (B{n}/I{n}/N{n}), severity, category, file:line, impact naming the
inputs that trigger it, and a concrete fix. Append a `samuel:run` block (`phase: audit`,
`round: {P}`) built from the Run metadata line above, as its own block after the pass marker.

You change NO code in this phase.
```

## Phase 2b — SECOND AUDIT (round 1)

For a named profile use its triggers, engine and stop rules below. Only the default chain uses the M/L size rule and may skip an unavailable second auditor.

Launch a fresh **read-only** auditor beside Phase 2 on the same frozen SHA. The default chain uses a different model family through its own runtime (`../../../reference/model-routing.md` § Pipeline roles). The auditor returns findings to the coordinator without posting.

```markdown
# Phase 2b — SECOND AUDIT item #{N}

READ-ONLY review of commit {sha} on branch {branch} against item #{N}: its acceptance criteria and
its plan. You execute nothing and change no file. Apply the review rubric as written (Blocker /
Important / Nit, confidence bar, what not to flag). Trace the library source under the dependency
directory when a claim depends on how a library orders, parses or visits something. Validate every
Blocker or Important by citing the lines that prove it and the concrete input that breaks it.

Report: `VERDICT:` line, `COUNTS: B= I= N=` line, then each finding as
`ID · path:line · what breaks · the lines that prove it`. Under 3000 characters. End with `Run: {agent} {exact runtime model ID} {effort}`
```

The coordinator **executes every Blocker and Important it returns** before anyone acts on it (a
read-only claim is a hypothesis). It posts the confirmed ones as one PR comment headed
`## Second audit — confirmed findings`, whose `samuel:run` block carries `worker: audit {agent} {model} {effort}`.
Name that comment in the round's ADDRESS contract. Resolve each worker field from the second auditor's launch receipt,
then its reported `Run:` line, then its exact launch values.
Convergence needs both lists empty of Blockers and Importants. If a required auditor cannot start or verify its route, halt the named run. On the default chain only, record `second audit: skipped ({reason})` for launch or quota failure. Never substitute a cheaper primary-family model.

## Phase 3 — ADDRESS (round P)

Runs `/samuel:address-pr-comments`.

```markdown
# Phase 3 — ADDRESS item #{N}, round {P}

You are in the worktree for branch {branch}, with an open draft PR carrying round {P}'s audit.

Run metadata: agent={agent} model={model} effort={effort} run={job_id}

Task: resolve every finding of that round{if 2b confirmed any:}, plus the confirmed second-audit
findings in {comment url}{end}. For each: fix it, or decline with a one-line technical
reason when the finding is factually wrong — **verify against the code, not against authority; the
auditor can be wrong.** Blockers and Importants get fixed, not declined, unless provably incorrect.

Do not act outside the round's scope. Anything new you notice goes to a follow-up item, not to this
branch — a phase that widens its own scope makes the next audit review something nobody asked for.

If the verdict was APPROVE with no findings: spot-check that this is plausible against the Issue,
change nothing, and post one line saying the audit stands.

Definition of done when changes were made: gate green, commit, push, sign, then ONE
`## Resolution — pass {P}` comment with the disposition table (finding → fixed with its permalink,
or declined with the reason), the processed review IDs, and a `samuel:run` block (`phase: address`,
`round: {P}`) built from the Run metadata line above, appended after the `samuel:address-pass` marker.
```

## Phase 4 — SIMPLIFY

Three passes in a fixed order, each on the branch diff only, each allowed to change nothing: `/samuel:interrogate` (should this exist? — delete what serves no sentence of the purpose), then Claude Code's native `/simplify` (reuse, simplification, efficiency and altitude cleanups of what stays), then `/samuel:remove-slop` (what a senior developer would not have written: narration comments, defensive noise, type hacks, reinvented wheels). The order matters: cleaning or optimising a piece that the next pass would delete is wasted work, and slop removal is cosmetic and goes last.

```markdown
# Phase 4 — SIMPLIFY item #{N}

You are in the worktree for branch {branch}, with an open draft PR whose audit rounds are resolved.

Run metadata: agent={agent} model={model} effort={effort} run={job_id}

Task, over the BRANCH DIFF ONLY, in this order:
1. /samuel:interrogate — restate the item's purpose from the Issue TL;DR, then delete every piece that
   serves no sentence of it or rests on an unevidenced assumption; simplify what the deletions leave.
2. /simplify — reuse, simplification, efficiency and altitude cleanups of the code that stays.
3. /samuel:remove-slop — comments that narrate the change or restate the obvious, defensive code for
   impossible states, duplicated logic, unnecessary indirection, naming that drifted from the
   surrounding code; check dependency manifests for a reinvented wheel or a hallucinated import.

Do NOT add features, do NOT restructure beyond the diff's own footprint, do NOT touch a file this
branch never modified. If the diff is already clean, say so and change nothing — an empty simplify
pass is a valid outcome, and inventing work here undoes an audit that already passed.

Definition of done: if anything changed — gate green, one commit per pass that changed something,
push, sign. In all cases post ONE `**Simplify pass:**` comment with one line per pass
(`interrogate: …` · `simplify: …` · `remove-slop: …`), "no changes needed" where a pass changed
nothing, and a `samuel:run` block (`phase: simplify`) built from the Run metadata line above —
this comment is a GitHub post like any other phase's, so it carries the block too.
{if --ready:} Then mark the PR ready for review.
```

## Codex-only phases

Resolve the named profile at every phase boundary using `../../../reference/model-routing.md` § Codex-only Cascade profile. Apply `../../cascade/references/tier-briefs.md` § Verified Codex-only launch before delivering each contract. Fill run metadata from the effective receipt, including `agent=codex`. Use the Codex dispatch result for completion and usage. Record unavailable usage fields explicitly.

Require the repo's committed ship barrier before CONFIRM. For a Codex handoff the coordinator owns all GitHub writes. Before release, verify the transport enforces read-only access for the second auditor and worktree-scoped writes for phases that execute tests or edit files. Check the worker's effective sandbox policy in its runtime metadata (the matched worker rollout's `turn_context.payload.sandbox_policy` and `turn_context.payload.approval_policy` from the verified launch). Require disabled network access, `approval_policy: never`, no write-capable external tools, and the applicable repo restrictions. An unrestricted worker, missing evidence or a restriction the transport cannot enforce stops the phase. The owner may approve a pending action for the coordinator at its normal gate.

For local stdio, apply `../../cascade/references/tier-briefs.md` § Local stdio transport. Use `--write` for the executing auditor in an isolated worktree at the frozen SHA. Verify the SHA and tracked diff are unchanged after testing. Run the second auditor without `--write`. A failed check or unavailable sandbox stops the round. Keep the committed barrier and CONFIRM.

Build briefs with the owner's approval scope: replace template instructions to push, publish reviews or comments, change PR state, or post the run report with a pending artifact for the coordinator. The coordinator checks the grant at each outward boundary and pauses for any missing grant. Preserve the pass markers and round stop rules.

Freeze the review SHA before launching auditors. The primary auditor starts fresh and runs the focused check in its own sandbox before judging the diff. If it cannot execute the check or its adversarial cases, halt the round and report the command and failure. A read-only verdict cannot satisfy the executing audit. In round one, any write path, cache, async ordering or persisted shape requires a separate fresh, read-only second auditor on the same SHA with its own cases. Layout-only and copy-only diffs skip the second audit. Use this diff rule at every size. Report the reviewers' shared provider. If the required auditor cannot launch or verify its route, halt the round. The coordinator executes its material findings before they enter Address. Resolve Address and Simplify independently. For Codex, render the middle Simplify pass as a direct instruction to reuse existing code and simplify control flow and unnecessary work within the branch diff. Keep the Interrogate and Remove Slop passes on either side. Return the reviewed SHA to Cascade for its coordinator's final read.

## Antigravity-only phases

Resolve `--profile antigravity-only` at every boundary per `../../../reference/antigravity-workers.md` and the role table in `../../../reference/model-routing.md`. Use `agent: antigravity` and verified runtime values. Skip the Claude launch chain.

- **Before CONFIRM and each dispatch**, verify native sandbox enforcement, the intended worktree and that workers cannot publish. Stop on missing evidence, unsupported isolation, quota failure or route drift. The coordinator checks authorization for each outward action, including the run report.
- **Implement / Address / Simplify** in the isolated worktree with the resolved model and effort. Never add the main checkout. Keep Interrogate and Remove Slop around a direct pass for reuse, control flow and dead code within the branch diff.
- **Primary audit** on a frozen SHA in a fresh isolated checkout. Require actual execution of the focused check and adversarial cases. Halt if blocked, if checks fail or if the SHA or tracked diff changes.
- **Second audit** in round one for write paths, caches, async ordering or persisted shapes at any size. Require a separate fresh read-only auditor on the same SHA with independent cases. Report the shared Gemini family. Reproduce material findings before Address.

Keep pass markers, round limits and the human merge decision. Return the reviewed SHA to Cascade for its final read.

## The chain

One process per Claude phase, launched by the coordinator as **one Bash call with `run_in_background: true`**. A `claude -p` process exits when its turn ends, so no session survives the phase, and the harness's notice that the background task ended is the phase's end:

```bash
cd {worktree} && claude -p --model {model} --effort {effort} \
  --permission-mode bypassPermissions --settings .claude/autonomous-ship.json \
  --output-format stream-json --verbose \
  < /tmp/iaas-{N}/{phase}.md >> ~/iaas-{N}-{phase}.jsonl 2>> ~/iaas-{N}.log
```

This is the only launch for a Claude phase. The Codex rows (Implement S/M, Phase 2b) run through the Codex runtime per § Model routing — never as `claude -p` and never interactively. An interactive `claude --name iaas-*` session never exits, and a `for` loop over the phases cannot work either: the hub decides after each audit whether another round runs.

The contracts are `1-implement 2-audit 3-address 4-simplify`, one launch each. With a ceiling above 1 the middle of that list repeats — `2-audit-1 3-address-1 2-audit-2 …` — and
the hub decides after each audit whether the next pair is written at all (`../SKILL.md` § When the
loop stops). **Do not pre-generate rounds that convergence may cancel**; each audit contract is
written after the previous round closed, because a delta round needs the previous pass's IDs.

The headless run needs the permission barrier every unattended run needs: bypass mode plus the
committed deny list, never a bare allowlist. Phases push and open a draft PR, so they load the ship-mode file, `.claude/autonomous-ship.json`. Recipe and the reason:
`../../conductor/references/autonomous-run.md` § 2.

**On the exit notice**, read the phase's outcome once from its own log:

```bash
jq -c 'select(.type=="result")' ~/iaas-{N}-{phase}.jsonl | tail -n 1 | jq -r '"\(.subtype) · $\(.total_cost_usd) · \(.num_turns) turns · \(.usage.input_tokens)/\(.usage.output_tokens) tokens"'
```

After Address, also re-read the PR state: `gh pr view {branch} --json state --jq .state`. Anything but `OPEN` stops the chain even on a `success` line, because the PR merged or closed during the pass and Address pushed nothing. The report names the stranded branch and commit SHAs from Address's final output.

Launch the next phase only on exit 0 **and** a `success` line. No `result` line means the phase aborted: `--settings` pointing at a missing file exits 1 before writing one (measured). Anything else stops the chain and is reported as that phase's failure: a phase that runs on top of a failed predecessor audits a tree nobody built.

## Model routing

For the default chain only, model, effort and fallback per phase, the rules for falling back, and the evidence behind the rows: `../../../reference/model-routing.md` § Pipeline roles (the Implement, Audit, Second audit, Address and Simplify rows).
