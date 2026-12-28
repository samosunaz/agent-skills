# GitHub Operations

**GitHub Issues are the single source of truth** for the samuel pipeline, and the `gh` CLI is the only interface (**no GitHub MCP**). A work item is one Issue; its body carries both the human **Brief** and the self-contained **Executor Plan**; a PR closes it; green CI is the merge gate. Built for unattended/cloud sessions.

## Why gh-only (no MCP)

The target environment has `gh` authenticated but **no GitHub MCP server**. Do not search for or assume `mcp__github__*` tools. Everything is `gh` subcommands, which work headless (droplet, cron, `claude -p`).

## Repo resolution — the SSH-alias problem

The origin remote may be an SSH alias (e.g. `git@github.com-samosunaz:owner/repo.git`, not literal `github.com`). This **breaks naïve owner/repo detection** — never parse `git remote get-url`. Resolve the repo two ways, both explicit:

1. **One-time setup (idiomatic):** `gh repo set-default owner/repo`. This writes an explicit resolution into git config and bypasses URL parsing, so subsequent `gh issue`/`gh pr` commands work **without `-R`** even behind the alias. Run it once per clone/worktree.
2. **Per-command:** pass `-R owner/repo` on every **write** (`issue create/edit/comment`, `pr create`). Use the configured `repo` from `record.sh context` or, before pickup, `.claude/samuel.md`.

> **Multi-account note.** `gh` may be authenticated as a personal identity (e.g. `samosunaz`) distinct from a work identity that has **no access** to the repo. Trust `gh auth status` + `gh repo view owner/repo`, not the git user.email. If `gh repo view owner/repo` fails with 404, it is an auth/account problem, not a missing repo.

### Detection at skill start

```bash
gh auth status                       # confirm authenticated
gh repo view owner/repo --json nameWithOwner -q .nameWithOwner   # confirm access (explicit owner/repo)
```

If `gh` is missing → tell the user: `"gh CLI required. Install: https://cli.github.com"`. If `gh repo view owner/repo` 404s → wrong account or no access; stop and report. If no default is set and no `repo` is known → ask the user once, then `gh repo set-default owner/repo`.

## TL;DR — the human scan block

**Every Issue and PR body opens with it.** Four lines, read in ten seconds, that answer: do I engage with this now, and how hard?

The rest of the body is written for agents — a cold executor needs the full plan, the reviewer needs the diff rationale. A human deciding whether to *enter* needs neither. Without the block, the only way to triage is to read agent-facing prose at agent-facing volume, which is where the human becomes the bottleneck.

```markdown
> **What:** {the observable change — one sentence, start with the verb}
> **Why:** {the pain it removes, or the bet it opens}
> **Caveat:** {the one thing that can bite — breaking change, pending decision, risk. "None" is a valid and frequent answer}
> `{chips}`
```

Chips differ by surface, everything above them doesn't:

| Surface | Chips | Written by |
|---|---|---|
| Issue (`pipeline:*`) | `` `{S\|M\|L}` [· `direct`] · `risk {low\|medium\|high}` · `~{estimate}` `` | `/samuel:plan`; `kickoff` and `repo-audit` at capture |
| Roadmap bet (`roadmap:*`) | `` `{S\|M\|L}` · `confidence {high\|medium\|low}` · `{now\|next\|later}` `` | `/samuel:roadmap` |
| PR | `` `{n} files · +{a}/-{b}` · `risk {low\|medium\|high}` · `review ~{n} min` `` | `/samuel:done` |

Estimates go in concrete units (`~2 h`, `~1 afternoon`), never "some work" — the number is what a context-switch decision is made on.

Size chip on an Issue doubles as a split signal: **S** = 1–2 files, local, no design decision · **M** = 3–4 files or one design decision · **L** = beyond that, so check § Sizing in `plan-templates.md` before planning it. `direct` after an **S** marks the lane § Sizing defines: implemented in the open session, never dispatched.

**The prose inside the block follows the STE standard** — `../skills/tldr/SKILL.md`. This section owns the block's *structure* (four lines, the chips, where it sits); the standard owns its *sentences*: one reading each, active voice with a subject, one idea per line, a number instead of "varios"/"significant", no filler adjective. Compressing a finished body into four lines is the standard's highest-traffic case, and the same rules run on the Brief and the rest of the PR body below it.

### What kills a TL;DR

- **Restating the title.** The reader just read it. Add the thing the title couldn't fit.
- **Listing files or steps.** That's the Executor Plan / the diff, two scrolls down.
- **Opening with "This PR implements…" / "This issue seeks to…".** Start at the change itself.
- **Writing it first.** It's a *synthesis*: compose the body, then compress downward. On a PR that means after the journal and validation records are read, not before.
- **A `Caveat:` that needs two lines.** That's not a warning, that's an unscoped item — split it or plan it.

No HTML marker of its own: on an Issue it's the first block *inside* `<!-- samuel:brief -->`, on a PR it's the first block of the body. Skills that splice a section already carry it along verbatim.

**One exemption**, so the block stays signal and not ritual: a mechanical follow-up whose entire body is a single instruction line (`docs: dossier — {capability}`, `governance: constitution — {principle}`) is already its own TL;DR. Everything a human plans, reviews, or merges carries the block.

### The block only renders on GitHub conversational surfaces

Issue bodies, PR bodies, and comments render with **hardbreaks on** — each newline becomes a `<br>`, so the four lines stay four lines. Committed `.md` files don't: the same block collapses into one run-on paragraph. Verified against `gh api /markdown`:

```bash
gh api /markdown --method POST -f mode=gfm      -f text='> **What:** a
> **Why:** b'   # → <p>…a<br> …b</p>   ✅ four lines
gh api /markdown --method POST -f mode=markdown -f text='> **What:** a
> **Why:** b'   # → <p>…a …b</p>       ❌ collapsed
```

So the block belongs to Issues and PRs and nowhere else. Don't lift it into a dossier, `ROADMAP.md`, or any committed doc — those need explicit `<br>`, two trailing spaces, or a list, and at that point you want that file's own format, not this one.

### Holding the convention outside the skills

Items opened by hand in the GitHub UI never touch a skill, so they're where the convention rots first. `.github/ISSUE_TEMPLATE/work-item.md` and `.github/PULL_REQUEST_TEMPLATE.md` in this repo pre-fill the block (plus the brief/plan markers) — copy both into a consumer repo to get the same floor there. They don't interfere with the pipeline: `gh issue create --body` / `gh pr create --body` bypass templates entirely, so skills keep full control of the body they compose.

## The work-item model — one Issue, two sections

A samuel work item is a single GitHub Issue. Its **body** has two marker-delimited sections carrying three reading speeds, so one artifact serves a human triaging, a human reviewing, and an agent executing:

```markdown
<!-- samuel:brief -->
> **What:** {…}
> **Why:** {…}
> **Caveat:** {…}
> `{chips}`

## Brief
**Scope:** {1–2 lines, what's in}
**Out of scope:** {what's explicitly not}

### Acceptance Criteria
- [ ] AC1: {measurable outcome}
- [ ] AC2: {measurable outcome}

<!-- samuel:plan -->
## Executor Plan
> Self-contained. Assumes zero prior context. Written for an autonomous executor.
{full plan — see reference/plan-templates.md for the section schema}
```

Three reading speeds, one artifact:

- **TL;DR** = ten seconds. Triage: engage now or not.
- **Brief** = one screen, human-facing. Prioritize, review, check the AC.
- **Executor Plan** = agent-facing. Self-contained: a cold agent with no chat history executes from it alone.
- The `<!-- samuel:brief -->` / `<!-- samuel:plan -->` HTML-comment markers let skills locate and rewrite a single section without disturbing the other (GitHub renders them invisibly).
- A freshly-captured idea may have a TL;DR + Brief and **no plan yet** (`pipeline:triage`). `/samuel:plan` fills the Executor Plan section and flips the label to `pipeline:planned`.

Templates for both sections live in `reference/plan-templates.md`.

## Labels — the status & routing surface

Labels carry coarse status. `record.sh context` combines them with the Issue body and records to derive the phase. Namespaced to avoid clashing with the repo's own labels. Create them once per repo:

```bash
gh label create "roadmap:now"          -R owner/repo -c 0E8A16 -d "Active bet — next to commit (discovery)" --force
gh label create "roadmap:next"         -R owner/repo -c FBCA04 -d "Seriously considered, behind Now (discovery)" --force
gh label create "roadmap:later"        -R owner/repo -c C5DEF5 -d "Parked option, revisit (discovery)" --force
gh label create "pipeline:triage"      -R owner/repo -c FBCA04 -d "Brief captured, no executor plan yet" --force
gh label create "pipeline:planned"     -R owner/repo -c 1D76DB -d "Executor plan written" --force
gh label create "pipeline:ready"       -R owner/repo -c 0E8A16 -d "Planned + unblocked — autopilot may pick it up" --force
gh label create "pipeline:in-progress" -R owner/repo -c D93F0B -d "Branch open, implementing" --force
gh label create "pipeline:in-review"   -R owner/repo -c 5319E7 -d "PR open, awaiting human merge" --force
gh label create "pipeline:blocked"     -R owner/repo -c B60205 -d "Blocked by a dependency or open question" --force
gh label create "promo:blog"           -R owner/repo -c D4AF37 -d "User-facing: blog/social candidate at release" --force
gh label create "promo:bip"            -R owner/repo -c C77DFF -d "Building in public: process/tooling story for LinkedIn/X" --force
```

| Dimension | Labels | Owner |
|---|---|---|
| Roadmap *(discovery)* | `roadmap:now` → `roadmap:next` → `roadmap:later` | `/samuel:roadmap` — bets not yet committed |
| Status *(delivery)* | `pipeline:triage` → `planned` → `ready` → `in-progress` → `in-review` (close on merge) | the pipeline skills |
| Type | `type:feat` `type:fix` `type:refactor` `type:perf` `type:chore` `type:docs` `type:test` | maps to branch prefix + PR/commit type |
| Priority | `priority:high` `priority:medium` `priority:low` | sorting in `/samuel:next` |
| Promo *(release markers)* | `promo:blog` (what shipped) · `promo:bip` (how it was built) | proposed by `/samuel:done` Step 4 — metadata, applied in every mode |

> **`roadmap:*` (discovery) and `pipeline:*` (delivery) are mutually exclusive** on an issue. `/samuel:roadmap` proposes bets as `roadmap:*`; committing one swaps it for `pipeline:triage`. See `reference/product-ownership.md`.
> **`promo:blog` marks a shipped capability as user-facing** — precision comes from marking it at close, where the context lives, not from parsing changelogs at release time. It stacks on top of the status label and survives the close; it is not part of the status machine.
> **`promo:bip` marks the *making of*** — the same instinct on the process axis: this cycle produced a story for **other builders**, not for users. Orthogonal to `promo:blog`; a user-facing feature built in a notable way carries both.
> `pipeline:ready` is the autopilot inbox: an issue that is planned **and** has no unmet dependency. Only `ready` issues are eligible for unattended pickup.

### `promo:bip` — the building-in-public marker

Fires when the cycle produced at least one of: a **hard number of your own** (USD, turns, tokens, ms, counts), a change to the **system itself** (a skill created or improved, a workflow, model routing, governance), an **autonomous run** that shipped solo or failed instructively, or a **reversal/surprise** worth telling. It does *not* fire on routine feature work with no process story, and it does *not* fire on material that can't be told without internal company data — generalize it or leave the label off.

The label alone loses the angle: months later the only way to recover *why* it was marked is to re-read the whole PR. So applying it posts one comment, written where the context is alive:

```bash
gh issue comment N -R owner/repo --body "$(cat <<'EOF'
<!-- samuel:bip -->
**Pillar:** A (autonomous runs) · B (system/skills) · C (product)
**Hook:** {one line carrying the hard number}
**Evidence:** {journal D-003, V-001 · PR #N · run report}
EOF
)"
```

A `Hook` with no real number of your own is usually the tell that the item isn't a story yet. Harvest the queue with:

```bash
gh issue list -R owner/repo --state all --label "promo:bip" --json number,title,url,closedAt --jq 'sort_by(.closedAt)'
```

## Issue dependencies — the native DAG

GitHub Issues carry first-class dependencies (`blockedBy` / `blocking`). They are the pipeline's dependency graph: declared explicitly at planning time, read by coordinators (`/samuel:waves`) to compute execution order. Never infer dependencies from titles or body text when the native edge can be declared.

### Read an issue's blockers

With gh ≥ 2.94.0:

```bash
gh issue view N -R owner/repo --json blockedBy --jq '{total: .blockedBy.totalCount, listed: (.blockedBy.nodes | length), open: [.blockedBy.nodes[] | select(.state == "OPEN") | .number], all: [.blockedBy.nodes[].number]}'
```

Require `listed == total`. The CLI reads at most 50 blockers. If the list is short, re-read at the GraphQL page limit:

```bash
gh api graphql -f query='query {
  repository(owner: "OWNER", name: "REPO") {
    issue(number: N) {
      blockedBy(first: 100) { totalCount nodes { number state } }
    }
  }
}' --jq '.data.repository.issue.blockedBy'
```

If the node count is still below `totalCount`, treat the issue as blocked and report the incomplete list.

**Satisfaction rule:** a blocker is satisfied only when its `state` is `CLOSED`. For pipeline items that happens through the merged PR's `Closes #N` — so "blocker closed" and "blocker's code is on `main`" coincide by construction. An OPEN blocker parks the issue regardless of its labels: `pipeline:ready` + an open blocker means *eligible later*, not *dispatchable now*.

### Read the graph for a set (one call, no N+1)

Batch with aliases at the GraphQL page limit. Apply the same count check to each issue: one whose node count is still below `totalCount` is treated as blocked and reported.

```bash
gh api graphql -f query='query {
  repository(owner: "OWNER", name: "REPO") {
    i42: issue(number: 42) { number blockedBy(first: 100) { totalCount nodes { number state } } }
    i43: issue(number: 43) { number blockedBy(first: 100) { totalCount nodes { number state } } }
  }
}' --jq '[.data.repository | to_entries[].value]'
```

### Declare an edge (write)

With gh ≥ 2.94.0, set known blockers when creating the issue. `gh` sends one `addBlockedBy` mutation per blocker, and re-adding an existing edge **fails loudly** (`Validation failed: Target issue has already been taken`, non-zero exit) while leaving the graph correct. So an existing issue is **read-then-add**: compare against the complete blocker list (`all` above, closed blockers included) and add only the missing edges, never blind-add inside a loop that dies on the first existing edge.

```bash
gh issue create -R owner/repo --title "TITLE" --body "BODY" --blocked-by M
gh issue edit N -R owner/repo --add-blocked-by M
gh issue edit N -R owner/repo --remove-blocked-by M
```

Declare edges at planning time (`/samuel:plan`, `/samuel:roadmap` when committing a multi-item bet) — a graph declared after dispatch is a graph nobody executed.

> **Guards.** GraphQL emits real JSON `null`s, so `--jq` over these results doesn't hit the `gh --jq` empty-list trap directly — but the moment a recipe post-processes with `.[0]` or string interpolation, the repo rule applies unchanged: `.[0]//empty`, never a bare `.[0].x` (see CLAUDE.md § Critical Patterns). An issue with no blockers returns `nodes: []` — iterate it; don't index it.

## Linked branches — the issue knows its branch before the PR

`Issue.linkedBranches` is GitHub's Development-panel relation. `gh issue develop --list` reads it. A PR's `Closes #N` does not fill it (that relation is `closedByPullRequestsReferences`), so a branch pushed unlinked stays invisible to this read. `/samuel:start-task` reads it before creating a branch and writes it after.

### Read: the resume check

Run:

```bash
gh issue develop --list {N} -R {repo}
```

Piped, the rows are `name<TAB>url` with no header. With no linked branch it prints nothing and exits 0. Keep a row only when `name` matches `{type}/{N}-{slug}` for this exact Issue and `url` ends with `/{repo}/tree/{name}`, comparing the `owner/name` part with the stored `repo` case-insensitively (GitHub returns the canonical casing). An empty name means the ref is gone (`ref` is nullable), so treat that row as stale. Use this read, because the conductor deny lists block `gh api *` (`plugins/samuel/skills/conductor/references/autonomous-run.md` § 2). A non-zero exit prints one line, `Linked-branch check failed: {first stderr line}. Continuing as a fresh pickup.`, and the pickup continues fresh.

### Choose: name rules

- Zero kept rows: a fresh pickup.
- A row with the derived name: resume that branch.
- Otherwise, exactly one row: resume it under its own name and announce that. The issue's record wins over a re-derived slug.
- Two or more rows, none with the derived name:
  - Interactive and `attended-auto`: list them at CONFIRM and ask, offering each row or fresh.
  - Autonomous: stop the pickup and report the list.
- Then run `git fetch origin {branch}`. If it fails, the branch is stale: print one line and pick up fresh.
- If the read itself fails, print one line and pick up fresh.

After a failed fetch, print `Linked branch {branch} has no remote ref. Starting fresh.`

### Resume: check out the linked branch

| Environment | Commands |
|---|---|
| CI and branch mode | `git checkout -b {branch} --track origin/{branch}` |
| Local worktree | `git worktree add --track -b {branch} ../{repo}-{item} origin/{branch}`, then `EnterWorktree(path: ../{repo}-{item})` where the harness exposes it. |
| Orca | worktree-isolation.md § 3 with `--base-branch origin/{branch}`, then § 4's two-argument rename. |

A local `{branch}` that already exists is reused:

- Checked out in a worktree (`git worktree list`): enter or point at that path.
- Otherwise, branch mode: `git checkout {branch}`.
- Otherwise, local worktree mode: `git worktree add ../{repo}-{item} {branch}`.
- In Orca: stop and report (worktree-isolation § 5).

A resume skips § Link and still sets the upstream when `git rev-parse --abbrev-ref {branch}@{u}` fails.

After reusing a local branch and setting its upstream, compare it with `origin/{branch}` (`git status -sb` in the checkout that holds it, after the fetch in § Choose):

- Behind: `git merge --ff-only origin/{branch}` in that checkout.
- Diverged: stop and report. Never reset.
- Ahead or equal: keep it.

Use `record.sh context` to recover the item and slug from the resumed branch. The Issue holds its process records (`process-records.md`).

### Link: create the remote branch through the issue

Run this from the calling checkout:

```bash
gh issue view {N} -R {repo} --json id --jq .id
git rev-parse {branch}
gh api graphql -f query='mutation($issue:ID!,$oid:GitObjectID!,$name:String!){createLinkedBranch(input:{issueId:$issue,oid:$oid,name:$name}){linkedBranch{ref{name}}}}' \
  -f issue={issue id} -f oid={sha} -f name={branch} --jq '.data.createLinkedBranch.linkedBranch.ref.name'
git fetch origin {branch}
git branch --set-upstream-to=origin/{branch} {branch}
```

Success is exit 0 with stdout equal to `{branch}`; anything else is a failure — a GraphQL error under `--jq` exits 1 and prints the raw error body on stdout. The `oid` must already exist on the remote. That is why the link is exempt from the outward-action stop (`autonomy.md` § Hard stops). Do not use `gh issue develop --name … --base …`: it bases the remote branch on the remote tip, not on the local commit.

### When the link fails

Any mutation failure, including an empty or `null` result, prints exactly one line, `Not linked to #{N}: {first error line}. Continuing local-only; /samuel:done pushes the branch unlinked.`, and skips the fetch and the upstream step. The failures this covers: no write access, a commit that exists only locally, a deny list on `gh api` (always under the conductor), and a ref that already exists. A fetch or upstream failure after a successful link prints one line and continues. The pickup never stops for a link failure.

## Issue operations

### List the autopilot inbox (pickable work)

```bash
gh issue list -R owner/repo --state open --label "pipeline:ready" \
  --json number,title,labels,assignees --jq 'sort_by(.number)'
```
Sort by `priority:*` then number. For a human menu in `/samuel:next`, also list `pipeline:planned` and `pipeline:triage`.

### Read a work item (the autonomous-pickup contract)

A cold agent gets **everything** from one call — no branch, no path, no chat history needed:

```bash
gh issue view N -R owner/repo --json number,title,body,labels,comments
```
The `body` contains Brief + Executor Plan. The `comments` contain recorded decisions, `Upstream decision` impact notices (§ Blast radius), and legacy or fallback process records; the records themselves are read with `record.sh` from the index lines in the body (`process-records.md`). This single command is the contract that makes issue-as-SoT work for headless pickup — `comments` is part of it, not an extra.

### Create a work item

```bash
gh issue create -R owner/repo \
  --title "{type}: {imperative summary}" \
  --label "type:feat,priority:medium,pipeline:triage" \
  --body "$(cat <<'EOF'
<!-- samuel:brief -->
> **What:** ...
> **Why:** ...
> **Caveat:** ...
> `M` · `risk low` · `~2 h`

## Brief
...
<!-- samuel:plan -->
## Executor Plan
_Not planned yet — run /samuel:plan._
EOF
)"
```
Capture returns the issue URL/number — record it. The TL;DR is not optional at capture — an issue born without one gets triaged by reading its plan, which is the failure mode § TL;DR exists to prevent.

### Edit one body section (fetch → splice → write)

`gh` has no section-level edit. Fetch the body, replace the target marker block, write it back:

```bash
gh issue view N -R owner/repo --json body -q .body > /tmp/issue-N.md
# splice between <!-- samuel:plan --> and EOF (or the next marker) in the skill body using Read/Edit
gh issue edit N -R owner/repo --body-file /tmp/issue-N.md
```
Always preserve the other marker block verbatim. `--body` replaces the **entire** body — never pass a partial body without the brief.

### Transition status

```bash
gh issue edit N -R owner/repo --add-label "pipeline:planned" --remove-label "pipeline:triage"
gh issue edit N -R owner/repo --add-label "pipeline:in-progress" --remove-label "pipeline:ready"
```

### Check / uncheck acceptance criteria

AC live as a task-list in the Brief. To check one, fetch the body, flip `- [ ]` → `- [x]` for that line, write it back (same fetch→splice→write as above). The PR closing the issue is the durable record; this is for live visibility.

## Decisions — three levels by durability

GitHub has no native durable-decision index — Issue comments die when the Issue closes. So route decisions by **how long they matter**:

1. **Sub-threshold** (D/V/T/Q) → the **journal** record on the Issue, drafted in private scratch and synced at phase close. Schema: `reference/implementation-notes.md`; record contract: `reference/process-records.md`.
2. **Task-level** (plan-reality mismatch, an approach pivot inside the task) → an **Issue comment**, visible in the timeline and folded into the PR body by `/samuel:done`:
   ```bash
   gh issue comment N -R owner/repo --body "**Decision (phase: {phase}):** {what} — **Why:** {why}."
   ```
   Also record the matching `D-NNN`/`V-NNN` in the journal, linking to the comment.
3. **Durable / architectural** — the ones you'll want to find months later, independent of this task ("D1 over KV", "multi-processor payments") → a committed **ADR** at `docs/decisions/NNNN-slug.md`. This is the **only durable record**: Issue comments die with the Issue; an ADR is git-versioned and persists. It rides the feature branch, so it merges atomically with the code it justifies. The Issue comment links to it.

> Rule of thumb: matters only to *this* task → a comment. Constrains *future* work → write the ADR. Most are comments; few are ADRs.

### ADR format (MADR 4.0.0 profile)

ADRs follow [MADR 4.0.0](https://adr.github.io/madr/) with requirement keywords from BCP 14 ([RFC 2119](https://www.rfc-editor.org/rfc/rfc2119), [RFC 8174](https://www.rfc-editor.org/rfc/rfc8174)). The `format` token matches the generator the source registry uses, so a later `CURRENT.md` generator reads these files unchanged.

```markdown
---
id: "{NNNN}"
format: madr-4-lizos
topic: {kebab-topic}
replaces: []                # ids this record restates whole, e.g. ["0002"]
date: {ISO}
item: "#{issue}"
---

# {title: the decision as one sentence}

## Context and Problem Statement
{the problem and the forces at play}

## Decision Drivers
* {driver}

## Considered Options
* {option A}
* {option B}

## Decision Outcome

We chose option "{A}", because {reason}.

### Rule

- Rule: {one testable requirement with MUST / MUST NOT / SHOULD / SHOULD NOT / MAY}

We rejected option "{B}", because {reason}.

### Consequences
* Good, because {…}
* Bad, because {…}

### Confirmation
{the test, lint or review step that shows the rules hold}

## More Information
{related ADRs, issues, PRs}
```

Rules for the record:

- **No hand-written status.** An ADR is accepted when it merges. The record that replaces it is the only status signal.
- **Every `- Rule:` line carries one BCP 14 keyword in capitals.** A line without a keyword is a description, so it belongs in Context or Consequences.
- **A merged ADR is frozen.** Change a decision by writing a successor that restates the **whole topic** and lists the old id in `replaces`. Do not add amendment sections, and do not supersede "decision point N only": a reader must get the current rule from one file. The only edit to the old file is the frontmatter line `superseded_by: "{MMMM}"`, in the same PR. A record from before this profile has no frontmatter: add a block with only that line.
- **The threshold is high.** Write an ADR only for a decision that is hard to reverse, has two or more real options, or constrains future work. Naming, glossary entries, style and how-tos go to `CLAUDE.md`, a context file, a lint or the code.

Number sequentially (`0001-…`); the `docs/decisions/` directory is the index (GitHub renders it, `ls`/grep find it) — the durable layer for architectural decisions. Records written before this profile stay as they are until a successor restates their topic.

### Validation record

`/samuel:validate` publishes its full report as the `samuel:validation` record (`process-records.md`), with the reviewed SHA, the checks it ran and their limits, so the timeline tells the whole story and `/samuel:done` can reject a stale verdict.

## Blast radius — propagating decisions across issues

A recorded decision sometimes constrains work **outside its own Issue**: sibling sub-issues under the same parent, issues this one blocks, or issues whose Brief declares `Depends on:` the current one. Comments and journal records are per-issue surfaces — without an explicit push, the affected issues execute plans the decision just invalidated. `/samuel:implement`'s blast-radius step (e.1) owns the push; these are its recipes.

### Discover the affected set

```bash
# Read the parent and native dependents together.
gh issue view {N} -R {owner}/{repo} --json url,parent,blocking
# If parent is present, use its URL even when it lives in another repository.
gh issue view {parent.url} --json subIssues
# Verify the Depends on line in each text match.
gh issue list -R {owner}/{repo} --state open --search '"Depends on: #{N}" in:body' --json url,title
```

Compare each connection's `nodes` count with `totalCount` before filtering. For a short list, page through `gh api --paginate repos/{owner}/{repo}/issues/{N}/dependencies/blocking` or `gh api --paginate repos/{parent-owner}/{parent-repo}/issues/{parent}/sub_issues`. Report any remaining gap. Keep open issues, exclude self and deduplicate by case-insensitive web URL (`url` in gh, `html_url` in REST). Use that URL for reads and approved writes.

### Assess, then post — one comment per affected issue

Read each candidate's Brief + Executor Plan and classify: **unaffected** (report only, no write) · **aware** (context changed, plan holds → comment only) · **invalidated** (approach/AC no longer hold → comment + label). The comment:

```markdown
**Upstream decision — from #{A}:** {the decision, one line}
**Why:** {reason}
**Impact here:** {what in this issue's Brief/plan is affected}
**Refs:** {decision comment URL · ADR path}

Re-plan before pickup: `/samuel:plan {this issue}`.
```

For a cross-repo target, qualify `#{A}` as `owner/repo#{A}` in the comment and the duplicate check so the backlink reaches the deciding issue.

Label rules, by the affected issue's state:

- `pipeline:ready` + invalidated → demote to `pipeline:planned` — the autopilot must never pick up a plan known to be stale.
- Now blocked on unresolved follow-up work → `pipeline:blocked`.
- `pipeline:in-progress` (another session is working it) → comment only; never touch its labels.

### Notify the live session — after the comment, never instead of it

The `pipeline:in-progress` row above is the case the comment serves worst: another session is executing that plan **right now** and will not re-read the Issue before it finishes. When such an issue is `invalidated`, check the peer roster for a session working it — the worktree convention makes the name `issue-{N}` (`./cross-session.md` § Addressing) — and send one line:

```
[decision] #{N} — a decision on #{A} invalidates {what}. Stop before your next edit and re-read the issue. {decision comment URL}
```

Order is the rule, not a preference: post the comment first, then point at it. The message carries no authority — the receiving session verifies against the Issue and decides. It cannot reach a Codex worker, a session on another machine, or a session that has finished, which is why the comment remains the mechanism and this remains an accelerant.

### Safety & idempotence

- **Checkpoint before writing**: posting to other issues is outward-facing — `/samuel:implement` presents the full impact map and WAITs for approval before any cross-issue write. The peer message rides the same approval; it is part of the cross-issue write, not a separate lighter action.
- **Never cross-post unattended**: a conductor run folds the candidate impact map into its handoff/stop report instead; the human posts after review. It **may** still send the peer message above, anchored to a comment on **its own** issue rather than the one it is forbidden to write — an ephemeral warning to a session that would otherwise keep building on an invalidated plan is exactly what the run can offer while the cross-issue write waits for a human.
- **Idempotent re-runs**: before posting on an issue, list its comments and skip if an `Upstream decision — from #{A}` for the same decision already exists (list-first, skip-and-report).

## Closing — dossier & doc follow-ups

When a change alters product behavior, the living **feature dossier** (`docs/product/<capability>/README.md`) and any README/CLAUDE.md pointer are **committed on the feature branch and ride the same PR** — code + docs merge atomically. Two paths at close:

- **Interactive** — `/samuel:validate` (doc-impact) and `/samuel:done` surface `/samuel:feature-dossier "{capability}"`; running it updates the dossier in the branch, so it lands in the PR.
- **Autonomous (`--ship`)** — don't inflate the run with the heavy dossier pass (sub-agents + Mermaid). Instead `/samuel:done` opens a **follow-up Issue** so it isn't lost:
  ```bash
  gh issue create -R owner/repo --title "docs: dossier — {capability}" \
    --label "type:docs,pipeline:triage" \
    --body "Update the feature dossier for **{capability}** — changed by #{item} (PR {url}). Run /samuel:feature-dossier \"{capability}\"."
  ```
  It enters the inbox as a normal work item, planned/executed later like any other.

## PR operations

```bash
gh pr create -R owner/repo --base main --head {branch} \
  {--draft for autonomous runs} \
  --title "{type}({scope}): {description}" \
  --body "$(cat <<'EOF'
> **What:** ...
> **Why:** ...
> **Caveat:** ...
> `4 files · +120/-30` · `risk low` · `review ~5 min`

## Summary
{synthesized from the journal record + brief + commits}

## Changes
{key files}

## Test plan
- [ ] {from acceptance criteria}

Closes #N
EOF
)"
```

- **`Closes #N`** in the body auto-closes the issue on merge — the link that ties PR ↔ issue. Always include it.

### Attaching captures

Attach only captures cleared for the surface the user authorized. `gh` ≥ 2.99 accepts up to 50 images or videos on `issue create|edit|comment` and `pr create|edit|comment` with push access. Check the intended command's `--help` for `--attach`. If absent, report the missing uploads without publishing local paths. Keep the body and captures together in private scratch and run there so relative paths resolve consistently.

```bash
# The body references the file by its local path; gh rewrites it to the uploaded asset URL.
gh pr create -R owner/repo --base main --head {branch} --title "…" \
  --body-file pr-body.md \
  --attach './before.png#Hero before: grey placeholder plate' \
  --attach './after.png#Hero after: image-free mode'
```

- **Reference, then attach.** Write `![alt](./before.png)` where the capture belongs in the body. `gh` rewrites that path to the uploaded URL and keeps the Markdown and alt text. An attached file the body does not reference is appended at the end, away from the text that explains it.
- **Alt text says what the reader should see**, not the file name: the file name is the fallback, and `before.png` tells a reader nothing.
- **Images and video only.** A log or a JSON report is not a capture. Quote it in a fenced block or leave it to the commit.
- The same file cannot be attached twice in one command. Give a video its own paragraph and omit the alt suffix.
- Only the **body's** local path is rewritten. A capture referenced in a `samuel:run` block or a comment you compose later needs its own `--attach` on that command.
- **`--draft`** for unattended runs: the agent opens the PR, CI runs, the human reviews → marks ready → merges. Interactive runs may open ready-for-review directly.
- **Title** = valid conventional commit (matches commitlint if present). **No AI attribution**, ever.
- **Body** opens with the TL;DR block (§ TL;DR) — English, four lines, written last. `## Summary` is the agent-facing layer underneath it, not a substitute: a summary explains the change, the TL;DR decides whether it gets read.
- After creating: `gh issue edit N --add-label "pipeline:in-review" --remove-label "pipeline:in-progress"`.

### Recover partial uploads

**Never repeat the create or post a replacement comment.** Even a nonzero exit can return the written item's URL. If the response was lost, locate the original by branch, issue title or comment ID. Stop and report uncertainty if you cannot identify it uniquely.

1. Read the **current** body into `current.md` in scratch. For a PR or issue use `gh pr view {url} --json body --template '{{.body}}'` or its `gh issue view` equivalent. For a conversation comment use the numeric ID from `#issuecomment-{id}`. Stop on a failed read.
2. Check the original authorized file list against the exact Markdown destinations still pending. This example checks two captures on a comment.

```bash
gh api repos/{owner}/{repo}/issues/comments/{id} --template '{{.body}}' > current.md &&
jq -Rs --argjson files '["./captura-1.png","./captura-2.png"]' '. as $body | [$files[] | . as $file | select($body | contains("(" + $file + ")"))]' current.md
```

3. Confirm each match is still a capture in the body and was among the failed uploads. Ignore examples, unrelated links and uploaded URLs. For `[]` make no edit. If only `./captura-2.png` remains, choose **one** matching edit from the same directory.
   - **PR or issue** — `gh pr edit {url} --attach ./captura-2.png` or `gh issue edit {url} --attach ./captura-2.png`. Omit body flags.
   - **Conversation comment** — verify the last comment by the active login on that item still has the original ID and unchanged body. Only then run `gh issue comment {N} -R {owner}/{repo} --edit-last --body-file current.md --attach ./captura-2.png` (use `gh pr comment` for a PR). Never pass `--create-if-none`. Stop if the target is uncertain.
4. Edits replace the whole body and can race another writer. If it changes, recompute from the fresh body before editing. Re-read the same ID after the edit, even on error. Verify the pending list is empty and only the intended paths became asset URLs. Report any discrepancy or missing upload.

## Wait on a pull request

Detect Event Streams **once per session** on first use for the active account on `github.com`. Reuse the result across passes and listener cycles for that account. The local command check alone cannot establish account access.

```bash
gh event listen --help >/dev/null 2>&1 && gh event subscription list >/dev/null 2>&1 && echo events || echo unavailable
```

On other hosts or `unavailable`, skip the watch and report why. For an authorized watch, **listen before reading**. Start this in the background, shortening the timeout to the remaining watch budget if necessary.

```bash
gh event listen --resource {pr_url} --event com.github.pull_request.review.submitted.v1,com.github.pull_request.state.changed.v1,com.github.pull_request.merge_conflict.v1,com.github.pull_request.check_suite.status.changed.v1 --timeout 30m
```

As soon as stderr reports `Listening for events.`, read current state. Repeat on every reattach and every exit. Events before attachment or during a disconnect are lost, duplicates can arrive, and one suite cannot establish CI status. Decide from these reads, including submitted review IDs for `/samuel:address-pr-comments` Step 10.

```bash
gh pr view {number} -R {owner}/{repo} --json state,reviewDecision,mergeable,headRefOid,statusCheckRollup
gh api --paginate "repos/{owner}/{repo}/pulls/{number}/reviews?per_page=100" --jq '.[] | select(.state != "PENDING") | .id'
```

Exit 0 means an event and 8 means timeout. On any other exit or a failed state read, stop and report the error. Stop the listener when the wait ends or a new pass starts.

## Enumeration IDs — `#` is for GitHub artifacts only

On any GitHub-rendered surface (issue bodies, comments, PR bodies), `#{n}` is a **reference**, not a number — GitHub autolinks it to Issue/PR {n} and plants spurious backlinks on unrelated timelines. The rules:

- `#N` / `owner/repo#N` — **only** when referencing an actual Issue or PR.
- Everything else that needs enumeration uses **element-initial IDs**: `{INITIALS}{n}`.
- Table columns are `| ID |`, never `| # |`. Markdown ordered lists (`1.`) are fine — they don't autolink.

| Element | IDs | Surface |
|---|---|---|
| Review findings (severity in the ID) | `B{n}` `I{n}` `N{n}` (Blocker · Important · Nit) | validation report, PR comments |
| Brief Acceptance Criteria | `AC{n}` — issues born before 2026-07 carry `SC-{n}`; both readable | Issue body |
| Spec | `FR-###` (functional requirements) · `SC-###` (success criteria) | spec record (`process-records.md`) |
| Journal | `D-NNN` `V-NNN` `T-NNN` `Q-NNN` | journal record (`process-records.md`) |
| Unknowns audit | `U{n}` (unknowns) · `Q{n}` (quiz questions) | find-unknowns output |
| User Story priority | `P1` `P2` `P3` | spec record |

## Linking — references that never rot

Dense linking is what makes the Issue-as-SoT navigable years later. The rules, by surface:

| Reference | Write it as | Why |
|---|---|---|
| Issue/PR, same repo | `#N` | GitHub autolinks + backlinks the timeline |
| Issue/PR, cross-repo | `owner/repo#N` | same, across repos |
| The delivering PR → its Issue | `Closes #N` — only in that PR | auto-close on merge; anything else uses plain `#N` |
| Code cited in **durable docs** (ADRs, dossiers) | **permalink with SHA** (recipe below) | a `blob/main/...` link rots when the file moves; the SHA link points at the exact code that motivated the decision, forever |
| Code cited on **GitHub conversational surfaces** (Issue Briefs & comments, PR bodies, review findings) | **permalink with SHA** when the commit is on the remote; plain `path:line` only while it isn't | plain text isn't clickable and rots silently; a permalink on its own line renders the snippet inline in the thread |

```bash
# permalink to file:line at the current commit (durable docs + GitHub surfaces); line ranges: #L42-L57
echo "https://github.com/{owner}/{repo}/blob/$(git rev-parse HEAD)/path/to/file.ts#L42"
# human shortcut: open the file on GitHub and press "y" (canonicalizes the URL to the SHA)
```

Two guards on the permalink rule: the SHA must be **on the remote** — a permalink to an unpushed commit 404s, so pre-push surfaces (e.g. the `/samuel:validate` record) fall back to plain `path:line`. And the Executor Plan's `### Relevant code` is the deliberate exception: plain relative paths, because the pickup drift check machine-reads them (`plan-templates.md`).

## CI as the merge gate

The repo's CI (e.g. `.github/workflows/ci.yml` running `bun run gate`) is the gate. Two checkpoints:

1. **Local, before the PR:** the conductor/validate runs the project's gate command (`bun run gate` or equivalent) and refuses to open a non-draft PR on a red gate. Fail fast, locally.
2. **Remote, on the PR:** CI re-runs on push. `gh pr checks N -R owner/repo` reports status. Merge only on green — that decision stays human.

### Signed-off checks — when checkpoint 2 is local

A repo may retire a CI job whose only work is re-running what checkpoint 1 already ran, and require a **signed commit status** in its place: `gh signoff gate` ([basecamp/gh-signoff](https://github.com/basecamp/gh-signoff)) writes the `signoff/gate` status, and `gh signoff install gate` makes branch protection require it. Declared per repo as `signoff` in `.claude/samuel.md` (`tracker.md`); absent — the common case — checkpoint 2 stays wholly remote. `/samuel:done` emits it in Step 3 **after `git push`**: the extension refuses a commit that is not on a remote.

Three rules, because a signed check and an executed check are indistinguishable on the PR page:

- **Sign only what ran.** The command names the contexts the local gate covers and nothing else. A job that still runs remotely — a browser e2e suite, a cross-platform matrix — keeps its own required check. Signing that one locally swaps a real verification for a claim about it, and nothing on the PR shows the swap.
- **Sign only the gated SHA.** `/samuel:validate` records the SHA its gate ran against as the validation record's `Reviewed SHA`; `/samuel:done` refuses to sign when `HEAD` has moved past it. Otherwise the status attests a commit no gate ever saw.
- **A signed check is not independent evidence.** Whoever verifies work they did not do — the human at merge, the waves coordinator at `worker_done` — reads the checks that actually executed. An agent signing its own PR has asserted, not verified; the assertion is worth exactly the gate output recorded in the validation record behind it.

## Run metadata — who produced this artifact

Before each authorized GitHub write through a Samuel skill, apply this rule to the final body, including bodies composed from command examples. Every body a skill writes carries a `samuel:run` block: issue bodies and PR bodies, on create and on every edit, issue comments, PR comments, and review bodies. For inline review comments, including `comments[].body` in a batched review, stamp the parent review body. For thread replies, stamp the address pass's Resolution comment. Commits carry no block: the squash commit links to its PR, and the PR's block records the SHA. Writes with no body (labels, assignees, dependency edges, reactions, commit statuses) carry nothing, and neither does text a CI workflow composes without an agent.

Append the metadata as an HTML comment:

```
<!-- samuel:run
phase: audit
round: 2
agent: claude
model: claude-opus-5-5
effort: xhigh
sha: f917ba48
run: run_6876fb2702f7
worker: audit codex gpt-6.3-astra xhigh
-->
```

- **`phase`** (required): one of `spec | plan | implement | audit | address | simplify | validate | done | conductor | waves | coordinate | cascade | kickoff | next | roadmap | premise | repo-audit | api-contract | api-request | tldr | biz-tldr | create-review-md | find-unknowns | session-handoff`. Extend only when a posting skill needs another value.
- **`agent`** (required): `claude | codex | opencode | antigravity`. Use the posting engine here and each worker’s own engine in its `worker:` line.
- **`model`** and **`effort`** (required) follow the field resolution below.
- **`sha`** (required): the short HEAD SHA at the moment of posting.
- **`round`** (required only for `audit` / `address`): the pass number `P` — the same count as that surface's own `review-pass` / `address-pass` marker.
- **`run`** (optional): the run/job id when one exists — a conductor run, an Orca run, an iaas job.
- **`worker`** (one line per worker, omitted when there is none): `worker: <role> <agent> <model> <effort>` for each delegated worker whose output this artifact carries — the code a PR ships, the findings a comment relays, the verdict a report quotes, the plan a body holds. `<role>` is what the worker did (`plan`, `implement`, `audit`, `review`, `research`); `<agent>` uses the `agent` values. Work the poster did itself, in its own process, is not a worker, and neither is a retriever whose facts the poster checked and rewrote in its own words.

**Field resolution.** Resolve `model` and `effort` independently, including when a skill or template says to use the launcher or `unknown`.

- **Claude Code** uses the exact model ID from the session system prompt, including under `claude -p`. Effort comes from the launcher's effective value when supplied.
- **Codex** uses the rollout for the current `CODEX_THREAD_ID`. Verify that `session_meta.payload.id` equals that ID and extract only `model` and `effort` from the latest `turn_context.payload`.
- **Antigravity** uses the effective model ID and effort reported for the current session or dispatch. Treat `pro`, `flash` and `inherit` as aliases. For named profiles verify each role before accepting work. The fallback below cannot satisfy this check.
- **Workers** resolve from the worker's side, per field: the runtime's launch receipt (an Orca dispatch's `launch.effective`), then the runtime model ID and effort the worker states in its own report, then the exact values the launch passed (`--model` / `--effort`, an agent definition's `effort:`). A worker brief or agent definition whose output can reach GitHub asks the worker to report its runtime model ID, because Claude workers launch with an alias (`--model opus`, `model: opus` in a definition) and an alias never fills `model`.
- **Fallback.** For each field without runtime evidence, use the exact effective value supplied for this launch, then `unknown` if unavailable. Use the exact runtime model ID. Launch aliases such as `opus` and engine-prefixed values such as `codex-gpt-6.3-astra` are invalid. Profiles, engine names, configured defaults, and other sessions cannot establish the value.

**Placement.** The block is appended as its **own separate block**, after any existing pass marker — it never replaces or merges into `<!-- samuel:review-pass … -->` or `<!-- samuel:address-pass -->`. Those markers are matched with `startswith` / `contains` on their exact prefix (§ Passes in `pr-self-audit/references/review-output.md`, § Pass markers in `address-pr-comments/references/pr-comment-resolution.md`); folding a multi-line block into either would silently break that match and reset every pass count back to 1.

**Rewritten bodies.** An issue or PR body that several phases write holds one block per phase, at the end of the body, in the order the phases first wrote it. A writer replaces the block whose `phase` matches its own and re-emits every other block byte-identical, the same splice discipline as the marker sections (§ Gotchas). A rewrite that drops another phase's block erases that record from the body; only the body's edit history (`userContentEdits` in GraphQL) still holds it.

**Reading it back.** Read each comment or review's `body` line by line. Only an exact `<!-- samuel:run` line outside a backtick or tilde fence opens a block. A fence stays open until its matching close or the end of the body. Read the final group of complete blocks in order. Whitespace may separate or follow them. A null body or a body without trailing blocks yields no records.

```jq
gh api repos/{owner}/{repo}/issues/{n}/comments --paginate --jq '
def field(lines; key): (lines | map(select(startswith(key))) | .[0]) as $l
  | if $l == null then "unknown" else ($l | sub("^" + key + "[ \t]*"; "")) end;
def trailing_blocks:
  reduce (split("\n")[] | rtrimstr("\r")) as $line
    ({blocks: [], lines: null, fence: null};
     if .fence != null then
       (.fence + "+") as $close
       | if ($line | test("^ {0,3}" + $close + "[ \\t]*$")) then .fence = null else . end
     elif ($line | test("^ {0,3}(`{3,}|~{3,})")) then
       .fence = ($line | match("`+|~+").string) | .blocks = [] | .lines = null
     elif $line == "<!-- samuel:run" then
       if .lines != null then .blocks = [] else . end | .lines = []
     elif .lines != null then
       ($line | split("-->")) as $parts
       | if ($parts | length) < 2 then .lines += [$line]
         elif ($parts | length) == 2 and ($parts[1] | test("^\\s*$")) then
           .blocks += [.lines + [$parts[0]]] | .lines = null
         else .blocks = [] | .lines = null end
     elif ($line | test("^\\s*$")) then .
     else .blocks = [] end)
  | select(.lines == null) | .blocks[];
.[] | .id as $id | (.body // "") | trailing_blocks as $lines
  | { id: $id, phase: field($lines; "phase:"), model: field($lines; "model:"),
      workers: ($lines | map(select(startswith("worker:")) | sub("^worker:[ \t]*"; ""))) }'
```

For one issue or PR body, read `repos/{owner}/{repo}/issues/{n}` and start the pipeline at `.id as $id`. A missing field yields `unknown`.

**Why**: it ties each artifact to every model that produced it, straight from GitHub — the SoT — so cost-per-accepted-change and model comparisons are readable without cross-referencing a separate log. Without `worker:` lines a PR whose code a delegated worker wrote is credited to the model that opened it. The `conductor:log` run reports already record cost/turns/tokens per run; this is the per-artifact complement.

## Gotchas

- **Never parse `git remote get-url`** for owner/repo. Use the configured `repo` from `.claude/samuel.md` with explicit `-R`.
- `-R owner/repo` is mandatory on writes when a default isn't set; harmless when it is. When in doubt, pass it.
- `gh issue edit --body` / `--body-file` **replaces the whole body**. Always include both marker sections — splicing one section means re-emitting the other unchanged.
- `gh repo view owner/repo` 404 = wrong `gh` account or no access (multi-account setup), not a missing repo. Check `gh auth status`.
- No `mcp__github__*` tools exist in this environment. Don't reach for them.
- `--jq` needs `gh`'s built-in jq expression syntax; pipe to a real `jq` only if installed.
- Draft PRs don't trigger some required checks until marked ready — `gh pr ready N` when the human is satisfied.
- `gh label create` is not idempotent without `--force` (errors if the label exists). Use `--force` in setup.
- Issue body task-lists (`- [ ]`) render as checkboxes only at the top level of the body; nested ones under a section still work but GitHub's progress bar only counts top-level. Keep AC at the Brief's top level.
- **Blast-radius comments are outward-facing writes** — human-approved, idempotent (list the target's comments first; skip when an `Upstream decision` for the same decision already exists), and never posted by an unattended run.
- The TL;DR block relies on GitHub's hardbreak rendering, which is **on** for Issue/PR bodies and comments and **off** for committed `.md` files (§ TL;DR). Same text, two renderings — verify with `gh api /markdown -f mode=gfm` before assuming a multi-line block survives.
- Issue and PR templates in `.github/` shape only the **web UI**; `gh issue create --body` / `gh pr create --body` ignore them entirely. A template can't break a skill, and a skill won't pick up a template's improvements — keep both in sync by hand.
- **Issue numbers are repository-local.** Follow `parent`, `subIssues`, `blockedBy` and `blocking` nodes by URL (§ Blast radius).
