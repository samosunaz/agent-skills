# Wave Protocol — DAG-driven multi-issue execution over Orca

The executable recipes behind `/samuel:waves`. The coordinator is a **live attended session** in the target repo's primary checkout; workers are isolated implementers in Orca-managed worktrees. GitHub is the only durable state — the blockedBy graph, PR state, and labels survive any crash; Orca orchestration state is disposable provenance (see § State & recovery).

Boundary (anti-double-scheduler): **waves = coordinator** (which items enter which wave, and when) · **conductor = per-item engine** · **Orca automations = calendar trigger**. An automation may *invoke* waves; waves never duplicates conductor's pipeline logic and never schedules itself.

Authority ceiling: `../SKILL.md` § Authority ceiling (ADR 0004).

## P0 — Preconditions

Run all five before proposing a wave plan; a failed precondition stops the run before any dispatch.

```bash
orca status --json                       # runtimeState + graphState must be "ready"
orca orchestration run-current --json    # .result.run — null ⇒ nothing bound yet, see § Bind the Run
gh auth status                            # gh must be authenticated
orca repo list --json | jq -r '.result.repos[] | select(.path == "{ABS_REPO_PATH}") | .id'
                                          # → {ORCA_REPO_ID}. Resolve by PATH, never by name: the name:
                                          #   selector matches Orca's displayName (not the GitHub repo name),
                                          #   and one GitHub repo may back several Orca checkouts.
                                          #   Empty output ⇒ repo not registered in Orca — stop.
orca repo show --repo id:{ORCA_REPO_ID} --json
                                          # note worktreeBaseRef (set it if missing:
                                          #   orca repo set-base-ref --repo id:{ORCA_REPO_ID} --ref origin/main).
                                          # Orca errors return ok:false with EXIT CODE 0 — check .ok, not $?
gh repo set-default {OWNER}/{REPO}        # never parse the SSH-alias origin — use .claude/samuel.md `repo`
```

### Bind the Run (Orca ≥ 1.4.205)

Orchestration is namespaced by a **Run**, and every orchestration command needs one bound: `task-create` (P2), `check --wait` (P4), `reset --tasks` (P6). Unbound, each returns `ok:false` with `error.code: "run_required"` and **exit code 0**. That code means orchestration is **on and unbound** — never read it as "orchestration (Experimental) is off in Orca Settings"; only a dead runtime (P0 line 1) or a different error code says that.

```bash
orca orchestration run-list --json | jq -r '.result.runs[] | "\(.id)\t\(.objective)"' | head
orca orchestration run-use --id {RUN_ID} --json                            # an interrupted wave Run for this repo
orca orchestration run-create --objective "waves-{repo}-{date}" --json     # otherwise — `--objective` is the name; there is no --name
```

Record `result.run.id`: P2, P4 and P6 all operate inside it, and § State & recovery re-binds it with `run-use` after a crash.

**If `run-create` is denied.** Claude Code's auto-mode permission classifier denies `orca orchestration run-create` (it reads as creating an agent), so the coordinator cannot unblock the Orca path from inside the session. This is not a precondition to work around silently — carry it to the **WAVE PLAN checkpoint** as a named engine choice:

- **Orca engine** (recommended, the protocol as written) — the human runs the bind once themselves (`! orca orchestration run-create --objective "waves-{repo}-{date}" --json`, or approves it outside auto mode) and P2–P6 proceed unchanged.
- **Agent-subagent engine** — one `Agent` subagent per ready issue (opus, effort high, `isolation: worktree`), given the § Worker contract verbatim. What it loses: the P2 Orca mirror, `worker_done` and the P4 `check --wait` loop (completion becomes the subagent's own notification plus `gh pr view`), the sidebar card and its `workspace-status`, worktree re-attachment by `issue:{N}`, and `ask`/`decision_gate` — a blocked subagent reports at the end instead of asking mid-flight. GitHub stays the only durable state, so § State & recovery still holds. The concurrency cap and the authority ceiling are unchanged.

Never swap engines on your own: the losses above change what supervision the human is getting.

If prior wave state exists (after binding, `task-list` is non-empty from an interrupted run), go to § State & recovery before creating anything.

## P1 — Intake & wave computation

**Input**: an explicit issue list, a label, or a milestone. **Eligible**: `pipeline:ready` only — promotion (plan present + preflight `READY`) happened upstream; waves never plans on the fly.

1. Fetch candidates + their plans + the graph (recipes: `reference/github-operations.md` § Issue dependencies — batch by alias, one call):
   - body must contain a filled `<!-- samuel:plan -->` section (an unplanned body says `_Not planned yet_` — exclude).
   - `blockedBy.nodes` with `number` + `state`, and `blockedBy.totalCount` per issue. Park and report any issue whose node count is below `totalCount` before computing waves.
   - TL;DR must not carry the `direct` chip (§ Sizing in `reference/plan-templates.md`) — exclude as `direct lane: implement in-session`.
2. Partition into waves by **peeling**, two ordered passes: **(a) exclude** every candidate with an open (`state: OPEN`) blocker *outside* the candidate set — external dependency, park it and report it; **(b)** wave 1 = remaining candidates with **zero open blockers**. Remove them, treat them as satisfied-on-merge, peel again for wave 2, and so on. A cycle (no peelable issue while candidates remain) is a graph bug — stop and report the cycle members.
3. Report exclusions explicitly: not `pipeline:ready` · plan missing · direct lane · blocked by an issue outside the candidate set · cycle member. Silent exclusion reads as "covered" — never do it.

The wave partition + per-issue engine proposal + concurrency cap is the **WAVE PLAN checkpoint** in the hub SKILL.md. Nothing is created or dispatched before it.

## P2 — Orca mirror

Mirror the approved DAG into orchestration state for provenance and as external memory. Every command here runs inside the Run bound in P0 — a `run_required` error means the binding was lost, not that a task is missing:

```bash
orca orchestration task-create --spec "{issue-N worker contract — see P3}" --deps '["task_id_a","task_id_b"]' --json
orca orchestration task-list --ready --brief --json   # provenance / external memory — NEVER the dispatch trigger
```

Create tasks wave-by-wave or all upfront with `--deps` mirroring blockedBy (task ids, not issue numbers — keep a `#N → task_id` map in the session). Loop over the issue numbers themselves (`for n in 478 484 391`), never over C-style indices: under zsh, arrays start at 1, so `for i in 0 1 2 3 4` mints one task from empty strings and drops the last issue. Verify the created titles against the wave set before dispatching — `task-create` has no delete, and the repair is `task-update --status failed` plus a replacement task. **Orca readiness is not dispatchability**: a task completes — and its dependents turn `--ready` — when its worker sends `worker_done` at *draft-PR* time, hours before the human merge. Dispatch is decided exclusively by the GitHub graph (every blocker `CLOSED`, P5); `task-list` is the crash-recovery mirror of what was attempted, nothing more.

## P3 — Dispatch

### Baseline drift gate (before any worktree)

Plans cite `file:line`. `origin/main` moves while they sit in the backlog — and again while the WAVE PLAN checkpoint waits for the human. Diff the plan's baseline against the base ref the worktrees will branch from, then intersect with each plan's owner files:

```bash
git fetch origin
git diff --name-only {PLAN_BASELINE_SHA}..origin/main > /tmp/drift.txt
# per issue: grep its Executor Plan owner files against /tmp/drift.txt
```

A hit does not invalidate the issue — it invalidates the plan's references, and sometimes adds surface the plan never covered (a sibling PR that restructured the same file). Post the drift as a comment on the affected issues (coordinator comment authority, ADR 0004) and name it in the worker's launch prompt; the worker reads the issue, not this session. Zero hits is also a finding — say so instead of staying silent.

### Per issue

Per ready issue, up to the approved concurrency cap (default **3**; excess queues until a slot frees):

### Codex worker (default engine)

```bash
# Preferred: agent-first create — Codex lands in the first terminal, no fallback shell.
# Model/effort come from Orca Settings agentDefaultArgs.
orca worktree create --repo id:{ORCA_REPO_ID} --name issue-{N}-{slug} --issue {N} --no-parent --agent codex --json
# → copy the FULL worktree id `<repoId>::<path>` and startupTerminal.handle from the response
```

- **Two-step fallback** (agentDefaultArgs not configured — explicit model/effort argv; may leave a fallback shell, close it only after `terminal show` confirms it's an unused shell):
  ```bash
  orca worktree create --repo id:{ORCA_REPO_ID} --name issue-{N}-{slug} --issue {N} --no-parent --json
  orca terminal create --worktree id:{repoId}::{path} --title issue-{N} \
    --command 'codex --model gpt-5.5 -c model_reasoning_effort="high"' --json
  ```
- Then, for either path:
  ```bash
  orca terminal wait --terminal {handle} --for tui-idle --timeout-ms 60000 --json
  orca orchestration dispatch --task {task_id} --to {handle} --inject --json
  ```
  A wait that returns `satisfied:false` with a `blockedReason` (Orca ≥ 1.4.221) means a menu or dialog holds the TUI: read the pane before dispatching — the injected brief would land on it.

`--no-parent` + no `--base-branch` = top-level worktree from the repo's default base — every wave starts from current `origin/main` by construction. `--issue {N}` links the card; `issue:{N}` becomes a valid worktree selector for the rest of the run.

### Worker contract (the task spec `--inject` delivers)

Fill and use as the `task-create --spec` text. It must be self-contained — Codex has no samuel skills, no chat history. The `{coordinator_handle}`, `{task_id}`, `{dispatch_id}` placeholders are resolved by the lifecycle preamble `dispatch --inject` prepends — the worker reads the concrete values there; keep the placeholders in the spec so the delivery steps stay explicit even if the preamble format changes:

```text
ROLE: You implement exactly one GitHub issue in this dedicated worktree, then stop.

ISSUE: #{N} — {title} ({url})

EXECUTOR PLAN (the contract — implement ONLY this scope):
{paste the issue's <!-- samuel:plan --> section verbatim}

DELIVERY:
1. Read the plan's Relevant code files before editing anything.
2. Implement the plan's Steps in order; run each Step's Verify.
3. Run the plan's gate command (Validation § Automated); fix failures until green.
4. Commit in atomic conventional commits. No AI attribution, no Generated-with footers.
5. Push the branch. Open a DRAFT PR: `gh pr create --draft --title "{type}: {summary}" --body "..."`
   — body opens with the 4-line TL;DR, contains `Closes #{N}`, and ends with a `samuel:run` block
   (`phase: implement`, `agent: codex`, model/effort from your launch args, `sha` = the pushed
   commit) per `../../../reference/github-operations.md` § Run metadata.
6. Update the card: `orca worktree set --worktree active --workspace-status in-review --comment "PR open: {pr-url}"`.
7. Report done (single message, from this terminal):
   `orca orchestration send --to {coordinator_handle} --type worker_done --subject "issue {N} shipped" --body "{3 sentences: did / found / left}" --payload '{"taskId":"{task_id}","dispatchId":"{dispatch_id}","prUrl":"{pr-url}","filesModified":[...]}' --json`
   Then idle. Do not poll.

SKILLS: any pipeline skill you invoke MUST come from the `samuel` plugin — `$samuel:<skill>` under Codex, `/samuel:<skill>` under Claude. Never a same-named skill from another installed registry: skill names overlap across registries, and the other variant assumes conventions this repo does not follow. If a cached index offers both, take `samuel`; when in doubt invoke nothing — this contract is self-contained.

LIMITS: never merge, mark ready, or close anything · scope beyond the plan is out — note it in the PR body instead ·
blocked ⇒ `orca orchestration ask --to {coordinator_handle} --question "..."` and wait · gate must be green before the PR.
```

### Claude worker (variant — taste ≥ 7 or genuinely hard items, chosen at the WAVE PLAN checkpoint)

Runs the full samuel pipeline per item — autonomous-run.md §4a verbatim, inside the Orca worktree. No orchestration inject (headless `claude -p` has no TUI to inject into); completion = process exit. Three steps, in order:

```bash
# 1. Guard the shell BEFORE create — you pick the name, so the path is known (dotenv gotcha).
printf '%s\n' "{WORKTREE_PATH}" >> ~/.oh-my-zsh/cache/dotenv-disallowed.list
orca worktree create --repo id:{ORCA_REPO_ID} --name issue-{N}-{slug} --issue {N} --no-parent --setup run --json
```

Before launch, normalize the new branch to `{type}/{N}-{slug}` per `../../../reference/worktree-isolation.md` § 4. Run `record.sh context` in that worktree and verify it resolves item `{N}`. Keep the Orca card and session names unchanged.

**2. Permission allowlist** — autonomous-run.md §2, written to **`.claude/settings.local.json`**, never `settings.json`: the tracked file would land in the worker's diff and ship inside its PR. `settings.local.json` is gitignored in most repos — confirm it, then verify `git status --porcelain` is still empty before launching. Author it with the **Write tool**; the auto-mode classifier denies permission config written through Bash.

```bash
# 3. Launch. --model and --effort are not optional: headless inherits the user's configured default,
#    which is not necessarily the engine approved at the WAVE PLAN checkpoint.
#    --name + crossSessionInbound make the worker addressable and able to RECEIVE
#    (../../../reference/cross-session.md); without the setting a -p worker holds
#    every inbound message forever, since it cannot show the approval dialog.
orca terminal create --worktree id:{repoId}::{path} --title issue-{N}-conductor \
  --command 'export GH_CONFIG_DIR="{gh_config_dir}"; claude -p "/samuel:conductor {N} --ship
  /goal ship item {N} as a draft PR with a green gate; record assumptions; never merge/ready. Report lifecycle events to the session named {coordinator_name}. Stop after 40 turns." --model {model} --effort high --name issue-{N} --settings "{\"crossSessionInbound\":\"accept\"}" --max-budget-usd {budget} --output-format stream-json --verbose | tee ~/conductor-{N}.jsonl' --json
# Read once, on the worker's idle notice (P4) — never tail -n 1: events can follow the result line.
grep '"type":"result"' ~/conductor-{N}.jsonl | tail -n 1 | jq -r '"\(.subtype) · $\(.total_cost_usd) · \(.num_turns) turns"'   # success | error_* | no line ⇒ aborted
```

`{coordinator_name}` is this session's own peer name — set it once with `/rename waves-{repo}` before the first dispatch. A session cannot see itself in `ListAgents`; read the name back from `~/.claude/sessions/{pid}.json` (the `pid` is in `CLAUDE_CODE_MESSAGING_SOCKET`) to confirm what the workers will actually address. The worker may send to the bare name; it adds the `[ref]`, read fresh from `ListAgents`, only when two rows share the name (`../../../reference/cross-session.md` § Addressing). The JSON in `--settings` is written with **escaped double quotes**: the outer `--command '…'` is already single-quoted, so a nested `'{"…"}'` would terminate it. Both flags are inert on a Codex worker — Codex sessions never join the peer roster.

Launch the **first** worker alone and confirm it booted before releasing the rest: the log's opening `{"type":"system","subtype":"init"}` line carries `model`, `cwd`, and the loaded plugins. No init line means the terminal died at shell start — fix that once instead of five times.

Once a worker booted, confirm its `issue-{N}` row in `ListAgents` and subscribe once: `SendMessage({to: "issue-{N}", notify_when_idle: true})` with **no `message`**. Text sent to a `-p` worker opens another turn there and writes a second `result` line; the bare subscription costs it nothing. A `claude -p` worker that exits on its own sends exactly one idle notice carrying its last reply line (measured, Claude Code 2.1.288, 2026-10-03). No `issue-{N}` row, or a send that fails, means the worker already exited or has not joined yet: read the pane — exited ⇒ handle it as a notice now; still booting ⇒ retry `ListAgents` on the next tick.

`--max-budget-usd` is a hard kill, not a report; the help text's `(only works with --print)` says where the flag applies, not what it does. A cap that fires mid-item leaves a half-done branch (autonomous-run.md § Failure modes), so size it above the item's expected cost and let the turn limit bind instead.

Autonomy resolves itself (headless `claude -p` = `autonomous`, `reference/autonomy.md` step 0) — no extra wiring. Outcome taxonomy and cost extraction: autonomous-run.md §3.5.

## P4 — Supervision

One rolling loop for the whole wave. N in-flight Codex workers ⇒ up to N `check --wait` completions; claude-variant workers report through idle notices (below):

```bash
orca orchestration check --wait --types worker_done,escalation,decision_gate --timeout-ms 540000 --json
```

- **`worker_done`** → trust but verify: `gh pr view {prUrl} --json state,isDraft` (the PR must exist and be a draft), then `gh pr checks {n} --watch --interval 30` or poll per window. Card → the worker set `in-review`; fix it if it didn't. A `signoff/*` check on that PR was written **by the worker itself** (adapter § Signed-off checks) — it restates the worker's own claim, so the verdict rides on the checks that executed. If a repo leaves signoff as the *only* green check, the wave has no independent verification at all; raise that at the WAVE PLAN gate, never mid-supervision.
- **Red CI** → distinguish a real failure from a run cancelled by a subsequent push. A real failure gets **one** re-dispatch to the same worker — same task, new dispatch, the failing check's output pasted into the prompt — then any second failure escalates to the human. The orchestration circuit breaker (3 failed dispatches → task `failed`) is the backstop, not the policy.
- **`decision_gate` / `ask`** → answer from the coordinator's context (`orca orchestration reply --id {msg_id} --body "..."`); anything touching scope, schema, or another issue's territory goes to the human first.
- **`escalation`** → park the issue (report row: `escalated`), free its concurrency slot, continue the wave.
- **Timeout** → a checkpoint, not a failure: `worker-show --dispatch <id>` first (`observation.agentWait`, read per `../../../reference/orca-substrate.md` § Agent status hooks), then `task-list --brief` and `worker-read`/`terminal read`; a live worker (output advancing, heartbeats) keeps running. Never kill a worker for slowness; 15-60 min tasks are normal. A dirty tree with no commits and a spend-limit line is a quota death: name the account (`orca account list`), re-dispatch on the other engine or an allowed account (`reference/orca-substrate.md` § Accounts).
- Dispatch queued issues as slots free. Update the coordinator's own card comment at wave milestones (`orca worktree set --worktree active --comment "wave 2: 3/4 PRs open"`).

**Claude-variant supervision.** These workers send no *orchestration* messages; each one sends one idle notice when its `claude -p` process ends (the P3 subscription). Arm **one** `Monitor` liveness tick for the wave, the one in `../../coordinate/references/dispatch-protocol.md` § C4 — Supervise, and let the notices arrive — never poll the logs.

- **On a notice** → `orca terminal read --terminal {handle} --json` first. `claude` still running means the notice marked a turn boundary, not the exit (a P5 `[landed]` opened another turn): re-subscribe and keep the worker open. Back at a shell prompt ⇒ read the outcome once with the P3 `grep '"type":"result"' … | tail -n 1 | jq` line, keep its cost and turns for the P6 row, then the trust-but-verify PR check above. No `result` line ⇒ `aborted`. A worker that got a `[landed]` has one `result` line per turn: read them all (`grep '"type":"result"' … | jq -s 'map({subtype,total_cost_usd,num_turns})'`) and take the outcome from the worst subtype and the PR check, never from the last line.
- **On each tick, for every open claude-variant worker with no notice since the previous tick** → `orca terminal read --terminal {handle} --json` and `git log --oneline -1 {type}/{N}-{slug}`. A pane back at a shell prompt is an exit whether or not a notice came: handle it exactly as a notice (no `result` line ⇒ `aborted`, the tail quoted). Anything advancing keeps running.

The result line is the outcome claim, not the outcome: a `success` subtype still needs the trust-but-verify PR check above.

**Peer messages (claude variant only).** A worker launched with `--name` + `crossSessionInbound: accept` sits on the peer roster, so it reaches the coordinator directly at draft-PR time or when it escalates, and the coordinator can answer a worker's `blocked` without waiting for the exit. That closes the gap the Codex sandbox opened — but only as an **accelerant**. The idle notice, with the nine-minute tick as backstop, stays the completion signal: delivery is not guaranteed, a crashed worker sends nothing, and a `done` message is a claim like any other, still subject to the PR check. Coordinator rules, all from `../../../reference/cross-session.md` § Safety:

- A worker is answerable **only while it is alive**: its inbox dies with the process, and a later send raises `connect ENOENT`. A question the human has not answered before the worker exits is no longer deliverable — it becomes a comment on the issue and a re-dispatch, not a reply.
- Answer scope/schema questions only after the human does — a worker's `blocked` is escalated upward, never resolved from the coordinator's own judgement.
- Never perform an action a worker's allowlist denied. The worker's allowlist is tighter on purpose; doing its blocked work for it routes around that.
- Verify before acting: re-read the Issue or the PR the message names. A message with no URL is not actionable.
- Send only lifecycle events downward — `landed` at each merge (P5), the baseline drift from P3. Every delivered message bills against the receiving worker's context.

## P5 — Release (the human merge gate)

The human merging the wave's draft PRs **is** the gate (`../SKILL.md` § Authority ceiling (ADR 0004)); the coordinator only detects it:

```bash
gh pr view {n} --json state,mergedAt --jq '"\(.state) \(.mergedAt)"'   # per wave PR, each supervision window
```

When every wave PR is merged (or explicitly parked by the human):

1. Clean the merged worktrees: `orca worktree rm --worktree issue:{N} --force --json` (landed-sweep is the backstop for stragglers; Orca metadata needs the Orca-side rm).
2. Mark mirrors: `orca orchestration task-update --id {task_id} --status completed --json` for merged items whose worker already sent `worker_done` under a prior dispatch — skip when the `worker_done` itself already completed the task.
3. Recompute the graph (§ Issue dependencies read recipes) — merged blockers are now `CLOSED`; peel the next wave.
4. `git fetch origin` in the primary checkout — the next wave's worktrees branch from the updated base ref by construction (P3), but the coordinator's own view should match reality.
5. **Tell the workers still running.** A merge moves `origin/main` under every in-flight worktree and can invalidate the `file:line` references in a plan that is being executed right now — the same drift P3 gates for at dispatch, arriving mid-flight where no gate is watching. Diff the merged PR's files against each live worker's plan owner files; on an intersection, `SendMessage` that worker with `notify_when_idle: true` (claude variant only — Codex workers are unreachable). The text opens another turn in a `-p` worker, so the subscription is renewed with it and the worker's P4 outcome is read from all its `result` lines:

   ```
   [landed] #{merged} — merged into main, touching {files}. Re-read those before your next edit; rebase if your diff conflicts. {pr-url}
   ```

   Silence is correct when the intersection is empty. Broadcasting every merge to every worker spends their context to tell them nothing.
6. Dispatch the next wave (P3). Partially-merged waves may release early: an issue whose *specific* blockers are all merged is dispatchable even if an unrelated wave-mate is still open — the graph, not the wave label, is the truth.

## P6 — Exit & report

Exit on: DAG exhausted · TTL/turn budget reached · user stop. Always leave a report — the run's narrative goes to the rolling `conductor:log` issue (ADR 0003), one comment:

```bash
gh label create conductor:log -c 0E8A16 -d "Rolling conductor run log" --force   # guard — the label may not exist yet
LOG=$(gh issue list --label conductor:log --state open --json number --jq '.[0].number')
case "$LOG" in
  ""|null) LOG=$(gh issue create --title "Conductor run log" --label conductor:log \
             --body "$(printf '%s\n' 'Rolling log — one comment per conductor run. Keep open.' '' \
               '<!-- samuel:run' 'phase: waves' 'agent: {claude | codex}' 'model: {model, or unknown}' \
               'effort: {effort, or unknown}' "sha: $(git rev-parse --short HEAD)" '-->')" | sed 's#.*/##') ;;
esac
gh issue comment "$LOG" --body-file {report.md}
```

Report shape: header `**Waves run** — {repo} · {date} · {n} waves`, one row per issue — `| issue | wave | engine | outcome | PR | cost | turns |` with outcome ∈ `shipped` (draft PR open) · `merged` (human accepted during the run) · `escalated` · `parked` (blocked external / cycle) · `aborted` — then totals and worktrees left alive. Claude-variant rows take cost and turns from the P4 `result` read; a claude-variant row with no `result` line writes the `--max-budget-usd` cap as cost, marked `cap`, and `—` turns; Codex rows write `—`. Escalated/parked rows name their reason; a truncated run says what it did not cover.

Cleanup: worktrees of unmerged PRs stay alive (the human reviews there); `orca orchestration reset --tasks --json` only when nothing is active and the report is posted — it resets the Run bound in P0, so re-bind with `run-use --id {run_id}` first if this session was restarted.

## State & recovery

| State | Home | Survives crash |
|---|---|---|
| Dependency graph | GitHub native blockedBy | yes — SoT |
| Item plans + AC | Issue bodies | yes — SoT |
| PR / CI / merge state | GitHub | yes — SoT |
| Orchestration Run binding | Orca coordinator terminal | no — disposable, re-bind with `run-use --id {run_id}` |
| Wave membership, dispatch, worker_done | Orca orchestration tasks | no — disposable mirror |
| Worker checkouts | Orca worktrees (`issue:{N}` selector) | yes — re-attachable |

Recovery = re-bind the Run, then re-run `/samuel:waves` with the same input. The binding dies with the coordinator terminal, not with the Run: `orca orchestration run-list --json` finds the wave Run by objective, `orca orchestration run-use --id {run_id} --json` re-binds it, and only then does `task-list` show prior state instead of `run_required`. P1 recomputes waves from GitHub; existing worktrees are re-attached by `issue:{N}` (a worktree with an open draft PR ⇒ its issue is `shipped`, don't re-dispatch); orphaned orchestration tasks are reset. Never reconstruct state from terminal scrollback.
