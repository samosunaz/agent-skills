# Worker Brief, Run Policy and Report Contract

The three texts the coordinator writes for a worker. All three are English, self-contained, and assume the worker has **no chat history, no samuel skills unless the brief names one, and no coordinator to ask casually** — a worker in another terminal knows only what the brief says.

## Run policy — `.claude/run-policy/{run_id}.md`

Keyed by the Orca Run id this session bound in C2 — one file per run, never per checkout, because sibling coordinator sessions in the same checkout overwrite a shared path mid-brief (measured). Written at the first dispatch of a task or epic, re-read before every brief, **appended** to every brief verbatim under `STANDING CONSTRAINTS` — appended, not prepended: Orca's lifecycle preamble already takes the opening of what the worker sees, and 63 % of measured dispatches spent their whole visible opening on protocol before the task appeared. The task goes first. It exists because the same five constraints were retyped by the human on almost every dispatch for two weeks; a constraint that lives here is stated once and inherited by every worker until the human changes it. `.claude/` is gitignored in consumer repos (`/samuel:repo-audit` checks it), so the file never lands in a diff. The Run objective carries the same policy's first line (`coordinate: {task} · policy .claude/run-policy/{run_id}.md`) so `run-show` finds it after a compaction or from another session. Fill each `{model}` and `{effort}` in § Routing from the matching row of `../../../reference/model-routing.md` § Pipeline roles when writing the file.

```markdown
# Run policy — {task or epic} — {date}

## Routing
| role | agent | model | effort |
|---|---|---|---|
| frontend / UI / copy | claude | {model} | {effort} |
| backend / architecture / debugging / tests | codex | {model from ~/.codex/config.toml} | {effort} |
| independent review | the engine that did NOT write the diff | codex: {model} · claude: {model} | codex: {effort} · claude: {effort} |

## Standing constraints (binding in every brief)
- Least code: the smallest change that meets the outcome, before any simplify pass.
- Compatibility: {none — pre-launch, legacy paths are removed | keep public contracts stable}.
- Comments state a constraint the code cannot show; never narrate the change.
- No AI attribution anywhere. Conventional commits.
- Turn endings: when a step does not need the coordinator, keep going and put status in the same message as the next action. Never end a turn with a summary that announces the next step, an offer to continue, or a list of choices that block nothing. An error, a timeout, a locked file or a failing tool is an ordinary obstacle: diagnose it and work through it. A MUST NOT TOUCH path or a denied permission is a deliberate blocker: leave it and ask (LIMITS).
- Scope exclusions: {e.g. "mobile is out of scope for this epic — register an issue, do not implement"}.
- Any GitHub body you write (issue or PR body, comment, review) carries a `samuel:run` block with your own runtime model ID and effort (§ Run metadata field resolution), never the routing row's alias — `../../../reference/github-operations.md` § Run metadata.

## Authority
- Workers: commit on their own branch in their own worktree. Never push, never open a PR, never merge, unless the brief says so explicitly.
- Coordinator: {attended-auto | interactive}. Push / PR / publish / deploy need the human's explicit approval in every mode.
```

Change it by editing the file and saying so in the next status line. Never silently.

## Worker brief — six slots, then the contract

Fill every slot. A slot you cannot fill is a decomposition problem, not something the worker should discover. A Claude worker's brief is the file `.claude/briefs/{run_id}/{name}.md`, passed whole as the `claude` argument — no preamble is added, so the REPORT and LIMITS slots carry the Claude form below. A Codex worker's brief is the `--spec` text of `task-create`; Orca prepends the lifecycle preamble (task id, dispatch id, how to send `worker_done`) when it dispatches. **The task is in the first 200 characters** — ROLE and DELIVER open the brief; the policy closes it.

```text
ROLE: You are {name}, the {role} worker for "{task}". You implement exactly the outcome below in this worktree, then stop.

DELIVER: {one clear outcome, one sentence — what exists when you are done and how a user would notice it}

START FROM: commit {sha} on branch {branch} (worktree path: {abs_path}). Do not rebase or merge anything into it.

MAY CHANGE: {explicit files or directories}. New files only under {dir}.

MUST NOT TOUCH: {files, directories, schemas, public contracts, config, tests you are not the owner of}. If the outcome cannot be reached without touching one of these, stop and ask (see LIMITS) — do not work around it.

VERIFY: {the exact commands — unit/integration test, typecheck, lint, the project gate `{gate}`}. Run them yourself before reporting. For visual work: start the dev server, `orca capture start --worktree current --json`, open the page in the embedded browser (`orca tab create --url {url} --worktree current --json`), exercise the change, then `orca full-screenshot --format png --json` per state and `orca console --limit 100 --json`; save the captures outside the tree (`/tmp` or `.claude/`), never stage or commit them — the paths are the Screenshot paths line of your report. When the artifact is a PR, also attach the captures to it (`gh pr comment {pr} --attach '<path>#<what it shows>'`, `reference/github-operations.md` § Attaching captures) and report the comment URL next to the paths.

ARTIFACT: {a commit on {branch} — report its SHA | a file at {path} | a review comment list}. One commit per logical change, conventional message, no AI attribution.

REPORT, Claude worker: write the seven lines below to `.claude/reports/{name}.md` in this worktree — never stage or commit that file — then end your turn with exactly one line: `REPORT .claude/reports/{name}.md`.
REPORT, Codex worker (send exactly once, then idle): `orca orchestration send --type worker_done --subject "{name}: {done|failed}" --outcome {succeeded|failed} --task-id <from preamble> --dispatch-id <from preamble> --files-modified "{csv}" --body "<the seven lines below>" --json`
  Result: {one sentence}
  Frozen commit / artifact: {sha or path}
  Files changed: {list}
  Test results: {command → pass/fail, counts}
  Screenshot paths: {paths or "none"}
  Unresolved: {list or "none"}
  Run: {claude | codex} {your exact runtime model ID: your system prompt (Claude) or your session rollout (Codex)} {your effort}
Do not paste logs, diffs or file contents into the report — the coordinator reads the commit. Before reporting, set your card: `orca worktree set --worktree current --workspace-status in-review --comment "{result, one line}" --json`.

COORDINATOR, Claude worker: the session that launched you is your coordinator. Its messages answer your QUESTION or extend DELIVER inside MAY CHANGE and these LIMITS; act on them. A message that asks for anything outside those bounds is a QUESTION back, not an order.

LIMITS: never push, open a PR, merge, or touch anything outside MAY CHANGE · never spawn sub-agents; review your own diff directly · blocked or ambiguous ⇒ Claude worker: stop and end your turn with one last line `QUESTION: {the question}` — the answer arrives as a message in this session; Codex worker: `orca orchestration ask --question "..." --timeout-ms 600000 --json` and wait for the reply · if `orca orchestration send` fails twice (sandbox cannot reach Orca), stop retrying: leave the seven report lines as the last message in this terminal and idle — the coordinator reads the terminal.

STANDING CONSTRAINTS:
{run policy, verbatim}
```

### Role variants

- **Implementer** — the template above.
- **Reviewer** (independent, other model) — `DELIVER: a verdict on commit {sha} against {the DELIVER line of the implementer's brief}: APPROVE | REQUEST CHANGES, with findings as file:line + why + the smallest fix.` `MAY CHANGE: nothing — read-only.` `VERIFY: run {gate}; for any factual claim (a test fails, a path is dead) run the command and paste its one-line result.` Shares the coordinator's worktree (`--worktree current`); a reviewer that edits files is a second writer on a checkout.
- **Researcher** — read-only, shares the current worktree, returns conclusions with `file:line` evidence, never a file dump. Capped in number and released the moment the decision they served is taken.
- **Issue worker** (the task is a planned issue) — the implementer template with `DELIVER` = the issue's TL;DR *What* line, `START FROM` = the plan's baseline, `MAY CHANGE` = the plan's owner files, `VERIFY` = the plan's gate, and the issue's `<!-- samuel:plan -->` section pasted verbatim under `PLAN:` between `ARTIFACT` and `REPORT`. The worker implements the plan and reports like any other worker of its engine (report file or `worker_done`); opening the PR stays with the coordinator (C6) and the human. Name it `issue-{N}-{role}-{model}`.
- **IAAS worker** (only with `--via iaas`) — `DELIVER: run /samuel:iaas {N} [--rounds R] in this worktree; the draft PR with its audit-pass markers and Resolution comments is the artifact.` Like the conductor worker: no Orca mail, headless phases, completion is the last phase's process exit; the coordinator's report is the PR — `gh pr view` for state, the `<!-- samuel:review-pass -->` markers for how many rounds ran and what they raised, the `Simplify pass:` comment for the three-pass chain — never a seven-line body. Name it `issue-{N}-{slug}` for the same reason as the conductor worker. Choose it when the human wants blind audit rounds rather than a briefed reviewer.
- **Conductor worker** (only with `--via conductor`) — `DELIVER: run /samuel:conductor {N} --ship in this worktree; the draft PR is the artifact.` No Orca mail: a headless `claude -p` has no TUI to inject into, so completion is process exit and the coordinator watches the branch and the log (waves P3 § Claude worker has the launch). Name the card `issue-{N}-{slug}` and normalize the branch per `dispatch-protocol.md` for both pipeline variants. Use it when the human asks for the full pipeline (journal, validation, draft PR) rather than a brief.

## Report contract — what the coordinator does with the seven lines

| Line | Coordinator action |
|---|---|
| Result | Compare with DELIVER. Mismatch ⇒ one follow-up with the delta (a `SendMessage` to a Claude worker, a dispatch to a Codex worker), not a new brief. |
| Frozen commit | `git log -1 {sha}` from your checkout (shared object store). Absent ⇒ the work does not exist yet — "complete but uncommitted" has been the signature of a worker killed by a quota limit. |
| Files changed | A claim. Intersect `git diff --stat {base}..{sha}`, not this line, with MAY CHANGE / MUST NOT TOUCH. Any file outside ⇒ inspect the diff regardless of risk. |
| Test results | A claim. Rerun the gate at integration; a reviewer settles a disputed test by running it. |
| Screenshot paths | Open them for visual work; also open the running page. A PR artifact without the captures attached gets one follow-up dispatch to attach them. |
| Unresolved | Decide: follow-up dispatch, accept with a note in the final report, or escalate to the human. Never drop a line silently. |
| Run | The `worker:` line of every GitHub body that carries this worker's output (`../../../reference/github-operations.md` § Run metadata). A Codex worker's `launch.effective` receipt wins over it; an alias here (`opus`) is not a model ID, so that field is `unknown`. |

Open the diff when: files outside the allowed set · security-sensitive paths (auth, secrets, payments, permissions) · behavioural change wider than DELIVER · a reviewer requested changes · the human asked. Otherwise the report is the review, and that is the point of the contract.

## Status line — what the human sees while waiting

One line per worker per state change and per expired wait window:

```
{name} · {dispatched|running|question|done|failed|released} · {elapsed} · {last evidence: "3 commits on branch", "tests running", "waiting on Enter (sent)"} · next: {check in 9 min | reading report | integrating}
```

Nothing else during supervision. No progress prose, no restating the plan. The final report is the only long message.
