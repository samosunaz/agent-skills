---
name: iaas
description: "Implement a single item, run repeated audit and correction rounds in fresh contexts, then simplify. “Audit loop”."
allowed-tools: Bash(bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context) Bash(git branch *) Bash(git rev-parse *) Bash(git status *) Bash(git log *) Bash(git diff *) Bash(gh *) Bash(awk *) Bash(test *) Bash(date *) Bash(tail *) Bash(jq *) Bash(cd *) Bash(claude -p *) Bash(pgrep *) Read Write Edit Skill AskUserQuestion
---

# IAAS — Implement · Audit · Address · Simplify

Drive **one work item** through an implementation and a convergent review loop, as separate headless phases. The adversarial value comes from the separation: the auditor runs in a **fresh process** that never saw the implementer's reasoning, so it judges the diff rather than the story behind it.

> **Phase contracts + the launch recipe**: `references/phase-contracts.md`.
> **Checkpoints:** ask with `AskUserQuestion` when the runtime exposes it; otherwise use the numbered-text fallback — `../../reference/interaction-tools.md`.
> **Autonomy:** which gates below auto-advance, and what gets recorded instead of asked — `../../reference/autonomy.md`. An **unattended** run — headless `claude -p`, CI, or `/samuel:conductor` — is `autonomous` and ignores the `Autonomy:` value in Context.

## Context

- Autonomy: !`awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)exit 1}' .claude/samuel.md 2>/dev/null || awk '/^autonomy:[ \t]*attended-auto[ \t]*(#.*)?$/{print"attended-auto";f=1;exit} /^autonomy:/{print"interactive";f=1;exit} END{if(!f)print"interactive"}' ~/.claude/samuel.md 2>/dev/null || echo "interactive"`

## Mode

```
/samuel:iaas 42               — derive the round ceiling from the item's size chip
/samuel:iaas 42 --rounds 3    — ceiling of 3 [Audit → Address] rounds
/samuel:iaas 42 --rounds 0    — Implement + Simplify, no audit loop
/samuel:iaas 42 --from audit  — the branch and draft PR already exist; start at the loop
/samuel:iaas 42 --from audit --profile codex-only  — resume Cascade with its named routing profile
/samuel:iaas 42 --from audit --profile antigravity-only
/samuel:iaas 42 --ready       — let Simplify mark the PR ready for review (off by default)
```

On entry and resume, reconcile `--profile` with the saved run policy. Stop on an unknown or conflicting selection. Persist the selected profile and pass it to every phase. In `references/phase-contracts.md` use **Codex-only phases** for `codex-only` and **Antigravity-only phases** for `antigravity-only`. These sections override the default launch chain, review triggers and publication instructions. Unprofiled runs keep the defaults.

## This skill never reimplements a phase

Each phase is an existing skill, launched as its own process. IAAS reads state, decides the next phase, launches it, and reads the result off GitHub — the same shape as `/samuel:conductor`.

| Phase | Skill it runs | Leaves behind |
|---|---|---|
| **I**mplement | `/samuel:implement` then `/samuel:done --draft` | commits, a **draft PR** (body carries a `samuel:run` block, `phase: implement`) |
| **A**udit | `/samuel:pr-self-audit`, executing · a read-only second audit in round 1 when the selected profile requires it (default M/L, another model family) | ONE PR review carrying a `<!-- samuel:review-pass P={P} … -->` marker + a `samuel:run` block · the second audit's confirmed findings as one PR comment |
| **A**ddress | `/samuel:address-pr-comments` | fixes + ONE `## Resolution — pass {P}` comment + a `samuel:run` block |
| **S**implify | `/samuel:interrogate` → native `/simplify` → `/samuel:remove-slop` | delete what should not exist, tidy what stays, then remove the slop — commits over the branch diff, or nothing; the `**Simplify pass:**` comment carries a `samuel:run` block (`phase: simplify`) when something changed |

**GitHub is the channel between phases, not the session.** A fresh `claude -p` has no memory of the previous one, so the pass markers on the PR are the only thing that makes round 2 a delta instead of a repeat. That machinery already exists on both sides (`pr-self-audit` § Passes · `address-pr-comments` § Pass boundary) — IAAS depends on it and adds none of its own.

## The round ceiling

`--rounds N` wins when given. Otherwise derive it from the item's **size chip** in the Brief TL;DR (`../../reference/plan-templates.md` § Sizing) — a value the human already approved at plan time, which is why it is the heuristic here instead of the agent's read of "how complex this feels":

| Size chip | Ceiling |
|---|---|
| **S** — 1-2 files, local, no design decision | 1 |
| **M** — 3-4 files or one design decision | 2 |
| **L** — past that | 3 |
| **S** · `direct` — no behaviour change, judged from a capture | 0 — the loop never launches |

No chip on the item → treat as **M** and say so in the CONFIRM block. A `direct` chip is a ceiling of **0**: say so at CONFIRM and hand the item back to the open session (`../../reference/plan-templates.md` § Sizing, Direct lane) — an audit round on a stylesheet audits nothing the human's eyes did not already settle. A ceiling is a maximum, never a target: rounds stop the moment the loop converges, because every extra audit is a full model run against real money.

**Before CONFIRM, check the barrier:** require `{worktree}/.claude/autonomous-ship.json` for the default and Codex-only chains (`../conductor/references/autonomous-run.md` § 2). For Codex-only and Antigravity-only, verify the selected profile’s worker restrictions before releasing any phase contract. Claude settings alone cannot enforce another runtime’s permissions.

**CONFIRM the item, the ceiling and its source before launching anything.** **WAIT.** (Autonomous: proceed on the derived ceiling and record it.) (attended-auto: announce the item, ceiling and source after the barrier passes. Continue only within the approved run and budget.)

## When the loop stops

Any one of these ends it. Report which one fired — "done" and "gave up" must never look the same.

1. **Converged** — the audit verdict carries no Blocker and no Important, and whenever a second audit ran, neither does its confirmed list (`references/phase-contracts.md` § Phase 2b). Nits alone do not buy another round; the rubric already calls them informational (`../../reference/review-rubric.md` § Severity).
2. **Ceiling reached** — stop and report every finding still open. Do not quietly continue.
3. **Not converging** — round `N` raises findings at the same `file:line` the previous round claimed to have fixed. Another round costs the same money to produce the same argument, so stop and escalate with both rounds' findings side by side.
4. **Empty audit** — a phase that returns nothing is a **broken channel, not a clean verdict**. Re-launch it once; still empty → STOP and report. Never count it as converged. (`git diff {base}...HEAD` is also empty on a branch with no commits, which reads identically — check the branch has commits before believing an empty audit.)

Whichever fired, the report's last line is the output of `/samuel:land --dry-run`: the train this PR would join and what the run leaves behind to sweep. It merges and deletes nothing. A loop that ends at "converged" and stops there leaves a draft PR, a branch and a worktree for someone to rediscover — the closing line is what keeps the pipeline's exit state a list instead of a memory.

## Authority ceiling

**Draft PR is where this skill stops.** `gh pr ready` runs only under `--ready`, and **merge is never automated at any level** — `/samuel:done`'s outward-action rules, `../../reference/autonomy.md` § Hard stops and ADR 0004 bind here unchanged. Every phase that pushes runs the repo gate first, and `gate:signoff` when `.claude/samuel.md` declares `signoff`; a phase never signs a SHA its gate did not run against.

## Run accounting

Capture cost, turns and tokens from each runtime (Claude `stream-json` result). Mark unavailable fields as unknown. At the authorized gate, post ONE run report to the rolling **`conductor:log`** issue — the same timeline the conductor and waves already write to (ADR 0003, format in `../../reference/automated-trigger.md` § The run report). Add a `rounds` column: the ceiling, how many actually ran, and which stop rule fired. Cost per accepted change is the number this makes visible; a wave of this shape has run $27-53. The model/effort behind each individual phase no longer needs the run report at all — every artifact a phase posts carries its own `samuel:run` block (`../../reference/github-operations.md` § Run metadata), readable straight off the PR.

## Gotchas

- **The audit must not share context with the implementer.** Launch it as its own process, never as a continuation — an auditor that watched the code being written reviews the reasoning, not the diff. Same doctrine as `/samuel:validate` Step 2.5, at process scale instead of subagent scale.
- **An empty phase return is indistinguishable from a clean one.** Rule 4 exists because both print nothing; the branch's commit count is what separates them.
- **An auditor that only reads misses what an auditor that runs finds.** On the same frozen diff, the primary model read-only declared source order clean; the same model allowed to execute broke it with one case. Execution is part of the audit contract from round 1, not from round 2.
- **Two model families beat one model at a higher effort.** Over five frozen diffs with a ground truth confirmed by execution, the primary found 4 of 5 real defects, a read-only auditor from another family found a different 4 of 5, and only the union reached 5 — one defect, present in four of the diffs, was raised by a single audit out of twenty-one that could have seen it. A second-audit finding is a hypothesis until the coordinator has executed it.
- **A ceiling is not a target.** `--rounds 3` on a clean implementation should still stop after round 1.
- **IAAS audits behaviour.** Pixels the human judges from a capture get no audit loop and no worker phase — the reflex to wrap every item in fresh-context phases is what turns a thirty-line stylesheet change into an hour. The `direct` chip exists so that reflex has to argue with a value the human set.
- **The size chip is read, never re-judged.** If the item has no chip, say so at CONFIRM rather than inventing a complexity estimate — a heuristic built on the agent's self-assessment is decorative (`../../reference/pipeline.md` § The unknowns seam).
- Phase prompts go in via **stdin**, not as an argument — a multi-paragraph contract on the command line hits the shell's own limits and quoting rules.
- Require verified completion before starting the next phase. For Claude this requires exit 0 and a `success` result line. For named profiles check the matching runtime result and deliverable.
- **The only launch for a Claude phase is the backgrounded `claude -p` in `references/phase-contracts.md` § The chain.** An interactive `claude --name iaas-*` session never exits: six runs left 30 idle TUIs (~12 GB of memory). Diagnose leftovers with `pgrep -fl 'name iaas-'`.
