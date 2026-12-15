# Process Records — on the Issue, never in the tree

A work item produces process records on its way to a PR: the spec, the implementation journal, the validation report and the session handoff. They live on the item's **GitHub Issue**, one **issue artifact** per kind, named by one **index line** in the Brief. The repository keeps only what outlives the task: code, tests, ADRs, dossiers, `README.md`, `CLAUDE.md`, `REVIEW.md` and `CONSTITUTION.md` (storage map: `tracker.md`).

`../scripts/record.sh` is the only writer and reader of every record, and this file is its contract. Skills call it and never repeat its logic. Run it from the target checkout with the absolute path of the installed plugin directory (the parent of this `reference/` directory) as `{plugin-root}`:

```bash
bash "{plugin-root}/scripts/record.sh" context  # no flags, see pipeline-context.md
bash "{plugin-root}/scripts/record.sh" {mode} --repo {repo} --item {item} …
```

A skill writes `{plugin-root}` as `{skill-dir}/../..`, where `{skill-dir}` is the absolute directory of its own `SKILL.md`: its `allowed-tools` grants `bash` on that exact path only (`${CLAUDE_SKILL_DIR}` in place of `{skill-dir}`), scoped to the modes each skill uses, and any other form of the path asks for permission.

It runs `gh version`, `gh auth status`, `gh issue view|edit|comment` and `gh issue artifact list|view|create|edit`, plus read-only Git. It never runs `delete` or `gh api`, and content always travels in a file.

## Kinds

| Kind | First line of the record | Written by | Read by |
|---|---|---|---|
| spec | `<!-- samuel:spec -->` | `/samuel:spec` | `plan`, `analyze`, `validate`, `feature-dossier` |
| journal | `<!-- samuel:journal -->` | `/samuel:implement` at each phase close, `/samuel:validate` when it seals | `implement` on resume, `validate`, `done`, `session-handoff`, `create-review-md` |
| validation | `<!-- samuel:validation -->` | `/samuel:validate` | `done`, `conductor`, `create-review-md` |
| handoff | `<!-- samuel:handoff -->` | `/samuel:session-handoff create` | `session-handoff resume`, `conductor` |

`Status` values: spec `draft | clarified`; journal `living | sealed`; validation `PASS | PASS WITH NOTES | FAIL`; handoff the phase it stopped in (`pipeline-context.md` § Phase values).

## Shape

The skill writes only the body. The script writes the marker, the header and the `samuel:run` block (`github-operations.md` § Run metadata) from the `--phase --agent --model --effort [--run-id] [--worker]…` it is given, and stamps `sha` from `HEAD`. A body that ends in its own run block is refused.

```markdown
<!-- samuel:validation -->
### Validation record · #42
- **Item**: #42
- **Base**: `{40-hex merge-base with origin/HEAD, else origin/main, else origin/master}`
- **Reviewed SHA**: `{40-hex HEAD the record is about}`
- **Status**: PASS
- **Checks**: `bun run gate` → PASS
- **Evidence**: {where the output is}
- **Limits**: {what these checks cannot prove}
- **Surface**: fallback        ← only on a comment the script wrote

{body}

<!-- samuel:run
…
-->
```

`--checks`, `--evidence` and `--limits` are required for validation and default to `not run`, `none` and `none stated` elsewhere. The heading `{Kind} record · #{item}` is the search handle a human types. Code references follow `github-operations.md` § Linking.

## Index and source

One line per kind at the end of the Brief, right before `<!-- samuel:plan -->`:

```markdown
> **Validation record:** artifact {M} · {url}
> **Spec record:** comment · {url}
```

A body rewrite re-emits these lines byte-identical, like the rest of the Brief. The script splices its own line (fetch → splice → re-fetch → compare → edit, three tries) and reads it back. The splice also replaces the body's run block of the writing phase and keeps every other block.

**One source per kind**, resolved in this order: the index line (an artifact or a comment), then, with no index line, the newest trusted marked comment an earlier version posted (`surface=legacy`). A record is never written on two surfaces.

- **Legacy comments stay readable** without migration. The **first authorized publish** of a kind creates the artifact and indexes it; the old comments stay untouched as history and are never read again for that kind.
- **Safe fallback, first publication only.** When `gh` is older than 2.103.0, or the artifacts of the Issue cannot be listed, `--on-fail comment` posts the record as a comment with `- **Surface**: fallback` and indexes it; `--on-fail stop` writes nothing. An indexed comment keeps the kind in comments (sticky): each write posts a new comment and moves the index line.
- **An indexed artifact stays the source.** Its write is one edit, never retried by the script. After a failed edit, one readback decides: this exact record counts as success; the unchanged earlier version exits 5; any other body exits 8, because someone else wrote meanwhile; an unreadable artifact exits 5 as uncertain. In every failure the index and the draft stay untouched, and the caller's rerun re-reads the source first. An indexed artifact this login cannot verify exits 8. Neither ever falls back to a comment or creates a second artifact, except by an explicit **take-over** (§ Recovery). A create that fails while artifacts list is an ambiguous outcome, not a missing feature: it exits 5 without a fallback, and the same publish again reuses the artifact if it landed. A create that GitHub refuses for this login (HTTP 401/403, a permission message) is not ambiguous: it exits 5 with the stage `rejected`.

**Provenance.** A record reads `verified=yes` only when its first line is the marker, every header field appears once, `Item` is this Issue, both SHAs are 40-hex, `Status` is valid for the kind, a trailing run block carries `phase`, `agent`, `model`, `effort` and a `sha` that prefixes `Reviewed SHA`, and its author (and, for an artifact, its last editor) is trusted. Trusted logins are the active login, a login with `OWNER`, `MEMBER` or `COLLABORATOR` on a comment of the Issue, and the repository owner. The owner is the owner segment of the canonical Issue URL that GitHub returns, used only when that URL names the requested `owner/name` (compared case-insensitively) and compared case-insensitively with the actor login. On an organization repository it matches no actor. A legacy comment by a trusted author for this item reads `verified=legacy`. Anything else reads `verified=no` and authorizes nothing. Source trust is a claim to report, not a proof: name the author when it is not the active login.

Cross-account limits: a member or collaborator who is not the personal owner and has not commented on the Issue is unverified to every other login, so a record they authored or last edited reads `verified=no` there until they comment once. A renamed or transferred repository whose canonical URL no longer names the requested `owner/name` trusts no owner until the stored `repo` in `.claude/samuel.md` names the new one. Artifacts carry no association of their own, and the script calls no `gh api`, so it cannot check collaborator permission directly.

## Commands

```bash
record.sh status  --repo R --item N                       # discovery only; verifies nothing
record.sh read    --repo R --item N --kind K [--current] [--out F]
record.sh draft   --repo R --item N --kind spec|validation|handoff   # prints the private draft path
record.sh publish --repo R --item N --kind K --status S --body-file F \
  --phase P --agent A --model M --effort E [--run-id ID] [--worker "role agent model effort"]… \
  [--checks C --evidence E --limits L] --on-fail comment|stop [--expect SOURCE] \
  [validation: --tested HEAD --tested-base BASE] [--take-over]
record.sh baseline --repo R --item N                      # § Close gate
record.sh gate     --repo R --item N                      # § Close gate
record.sh journal open|sync --repo R --item N … [open: --take-over]   # § Journal
record.sh scratch  --repo R --item N [--clean]            # § Journal
```

- `status` prints `SOURCE kind=… state=indexed|fallback|legacy|missing|ambiguous surface=… ref=… url=… named=… [reason=…]` per kind. A failed lookup exits 5; it is never absence.
- `read` prints `RECORD kind=… surface=artifact|comment|legacy ref=… url=… revision=… base=… digest=… source=… ancestry=… author=… editor=… verified=yes|legacy|no status=…`, then the record, or writes only its body to `--out`. `source` (`{surface}:{ref}:{digest}`, or `none`) is the identity of what the read saw. A record whose `Item` is another Issue exits 4. With `--current` it exits 0 only for a `verified` (`yes` or `legacy`) record whose `Reviewed SHA` is `HEAD`; an indexed validation must also have the current merge-base as `Base`.
- `publish` prints `RECORD kind=… surface=… ref=… url=… source=…` after the readback matched what was sent. A republish of an artifact is a new **version** of it; an identical record already indexed is reported without a new version.
- `--expect` (required for journal and handoff, passed by `/samuel:validate` for validation) is the `source=` of the writer's last read, or `none` after a missing one. A different source exits 8 and writes nothing, unless it already holds exactly this record (the writer's own retry). It is optimistic detection, not a lock.

## Authority to publish

The skill decides it before calling the script; the script never infers it.

- **Interactive.** Publish without another question only when the task already authorizes writing to this Issue. Otherwise offer it where the skill already asks. Without a yes, keep the draft in private scratch, report it as **unposted** with its path, and stop every step that needs the published record.
- **Review only.** A run asked only to review writes nothing to the tracker.
- **Autonomous.** A run launched for item N (`/samuel:conductor`, `/samuel:iaas`) may publish N's records within that mandate, never another item's, including a take-over of an unverified indexed artifact (§ Recovery). A required record that cannot be published is a hard stop.
- `--on-fail` is never inferred. Pass `comment`, so a runner whose `gh` or repository lacks artifacts still publishes an indexed record; pass `stop` only when the run must not post comments.

Approval of the plan alone does not authorize publication. Exclude secrets and private data from every record.

## Accept or reject

A consumer acts on a record only when every check holds. Otherwise it stops and routes back to the producer. A missing, stale, unknown or ambiguous record is never a soft warning.

| Check | Fails when (`read` exit) | Then |
|---|---|---|
| Retrieved | a lookup failed, or an index is pending or ambiguous (5) | Report the stage and cause and stop; § Recovery. |
| Exists | a successful read found no source (3) | The phase never ran or its write failed. Run the producer. |
| Item | `Item` is not this Issue (4) | Wrong Issue. Check the branch and the requested item. Stop. |
| Source | `verified=no` (4 with `--current`) | Untrusted or malformed. Report the author and stop. |
| Revision | validation: `--current` exits 4 | Stale proof. Re-run `/samuel:validate`. |
| Status | the status does not allow the step (a `living` journal at `done`) | Run the step that sets it. |

A journal or handoff is expected to trail `HEAD`: report `ancestry` and the commits since its `Reviewed SHA` as "changed since the record" instead of rejecting it.

## Close gate

A validation describes one exact tree: the commit its checks ran on, over one merge-base, with nothing uncommitted.

- `baseline` runs before the first check and calls no `gh`: `BASELINE item=#N head=… base=… clean=yes|no`. A dirty tree or no default-branch ref exits 8.
- `publish --kind validation` needs `--tested {head} --tested-base {base}` from that baseline and rechecks a clean tree, `HEAD` and merge-base before each write. Any change exits 8 and the report stays in its draft. All three verdicts publish.
- `gate` is the one close decision of an **autonomous** `/samuel:done` and of `/samuel:conductor --ship`, run right before the push. It prints `GATE result=go|stop reason=… item=… revision=… base=… status=… source=…` and exits 0 only on a clean checkout (checked before and after the reads) whose indexed validation is `verified=yes` for this item, exactly `PASS`, at `HEAD` and the current merge-base, and whose validation draft in this workspace's scratch, when one exists, is the published body. A draft that differs is a newer result that never landed (a FAIL whose publish failed), so an older PASS at the same `HEAD` stops with `unpublished-draft`. The signal is local: a draft left in another workspace is not seen. Otherwise exit 4 (`dirty`, `wrong-item`, `legacy`, `unverified`, `unpublished-draft`, `status`, `stale-head`, `stale-base`), 3 (`missing`), 5 (`index-missing`, `index-pending`, `index-ambiguous`, `index-malformed`, `issue-unreadable`, `artifact-unreadable`, `artifacts-unlisted`, `status-failed`) or 7 (`gh-low`). Every non-zero exit stops the close.
- **Interactive closes keep their rules**: `/samuel:done` reads `read --kind validation --current` and may close on `PASS WITH NOTES`, or on a legacy record at `HEAD`.

## Journal and drafts — private scratch

Drafts live outside Git, in a private directory per repo, item and workspace: `${SAMUEL_SCRATCH_ROOT:-$HOME/.cache/samuel}/{hash}`, mode 0700. A relative root, a root inside the checkout, a symlink or a foreign directory exits 5 before any read or write. `draft` prints `{scratch}/{kind}.md` for spec, validation and handoff; a new session in the same checkout finds it there.

| Step | Command | Result |
|---|---|---|
| Open, resume | `journal open` | Loads the published journal (indexed or legacy) body into `journal.md`, or resumes the working copy when repo, item, workspace and source still match and `HEAD` descends from where it was opened. Unsynced notes that differ from the published journal move to `unsynced-*.md` and the call exits 8: reconcile them, then sync. A published revision this checkout lacks or is behind exits 8 with the scratch untouched; after a legitimate rebase use `--rebased`. Unverified exits 4, unreadable 5. After an unverified exit, `journal open --take-over` loads that body as the working copy and marks it so the next `sync` publishes it with `--take-over` (status `living`; § Recovery). |
| Sync | `journal sync {run flags} --on-fail … [--status living\|sealed]` | Publishes a snapshot of `journal.md` with `--expect` the stored source. Without `--status` it keeps the published status and publishes nothing when nothing changed. A source that moved since open exits 8 `REMOTE_CHANGED`. |
| Inspect, clean | `scratch [--clean]` | Lists the working copy, preserved notes and drafts. `--clean` removes the scratch only when the journal is synced with its published source and every draft equals its published body; anything else exits 8 with nothing removed. |

Whoever holds the workspace writes the journal; a sub-agent edits `journal.md` at the path its brief names and never syncs. Sync at every phase close and before a handoff. A draft that was never posted is the only copy of that work: keep it until it is posted or the human discards it.

## Recovery

| Exit | Meaning | Interactive | Autonomous |
|---|---|---|---|
| 2 | usage | Fix the call | Fix the call |
| 3 | missing | Continue without it, or run the producer | A step that needs it stops |
| 4 | stale, unverified, wrong item; any `gate` stop | History, not proof | Hard stop at a close |
| 5 | operation failed; the stage is on stderr (pre-write, uncertain, index pending, unindexed, ambiguous) | Report it; never say it was published | Hard stop |
| 6 | comment over 65,536 characters | Condense the body | Condense once, else hard stop |
| 7 | `gh` older than 2.103.0 with `--on-fail stop`, or an indexed artifact it cannot read | Upgrade `gh` | Hard stop |
| 8 | conflict: source, `HEAD`, base or tree changed; nothing overwritten | Reconcile, then write again | Hard stop |

- **Index pending** — the write happened, the index edit did not; the message names why. Publish again, the same record or a newer one (a new `HEAD`, more journal notes): the script adopts its own unindexed artifact of that kind (created and last edited by this login, marked, for this item), writes this record to it as a new version when it differs, and indexes it. No second artifact, no hand edit.
- **Unindexed or ambiguous write** — an artifact named `samuel {kind}` that no index line names and that this login cannot adopt (another login created or edited it, it is not this item's record, or there are several). The script never picks or overwrites one. Restore the index line by hand (`status` and the message print it), then publish again.
- **Index missing** — the Brief has no index line, yet the kind was written (a body rewrite dropped the line, or a write stopped before its index edit). `read` and `gate` exit 5 with the cause, and print one `CANDIDATE {line}` per artifact or fallback comment on stderr. With one candidate, put that exact line back at the end of the Brief, before `<!-- samuel:plan -->`; with several, restore the line the Issue's edit history shows. The script never picks one.
- **Edit failed** (exit 5) — the indexed artifact kept its last version, or could not be read back, and the index did not move. Run `status`, then publish the same record again; a journal or handoff rerun keeps its `--expect`.
- **Changed during the edit** (exit 8) — another writer's version landed while this edit failed. Read it and reconcile; nothing was overwritten.
- **Concurrency is optimistic, not atomic.** `--expect` and the post-failure readback detect a change between the script's read and its write. A concurrent edit that lands between that read and a *successful* edit is not detected: GitHub keeps both as versions and this one is latest, so the other writer must reconcile from the version history. One that lands after the edit but before the final readback makes the readback differ, and the publish exits 5 instead of reporting success.
- **Unverified indexed artifact** (exit 8; `gate` exit 4 `unverified`) — its creator or last editor is not trusted here, or it is not this item's record. Editing or restoring it never helps: an edit cannot change its creator. If only the last editor is untrusted and that login is a collaborator, one comment of theirs with `OWNER`, `MEMBER` or `COLLABORATOR` association on the Issue is the evidence. Otherwise **take it over**: the publishing skill reruns the same publish with `--take-over`, in any autonomy level and without asking, and announces it in one line: who created the old record, that it stays as history, and that no verdict is inherited (the script prints that line on stderr as `TAKE_OVER kind=… old=artifact:{M} author=… editor=…`). The script creates a new artifact of that kind from this call alone, moves the index line to it, and leaves the old artifact untouched. Nothing of the old record carries over: a validation is published from a fresh `baseline` and its own checks, so a PASS is re-earned, never inherited. `--expect` still applies: with it, an unverified source exits 8 with the same `CONFLICT: UNVERIFIED` tag, and the rerun keeps that `--expect` and adds `--take-over`. The rerun of a take-over whose index edit failed adopts its own artifact, as § Index pending describes. `--take-over` is refused with exit 2 and writes nothing when there is nothing to recover: no indexed artifact, or one this login trusts. A `gate` stop with `unverified` is recovered the same way: validate again, and the validation publish takes over. **An unverified journal** is taken over at open: `journal open` exits 4, the skill reruns `journal open --take-over` and announces it in one line (the script prints `TAKE_OVER kind=journal …`). A journal that names another item is taken over the same way, but nothing of it is loaded: the working copy starts empty (`state=new`). Otherwise the old journal's body becomes the working copy and the next `journal sync` publishes it as this login's new record, even unchanged, with status `living` unless the sync passes `--status`: a seal is never inherited. `--take-over` on `journal open` is refused with exit 2 when the journal is missing or trusted; `journal sync` takes no flag, it reads the mark from the scratch state.
- **Create rejected** (exit 5, `rejected`) — GitHub refused to create the artifact for this login (typically a token that may read artifacts but not write them), and nothing landed. A retry with the same login fails the same way, so stop retrying. The draft stays at its path: publish it from a login that may write artifacts, or after this one is granted that access. A rate limit is not a refusal: a 403 that says `rate limit` or `abuse` is transient, like any other create failure while artifacts list, and the message asks to publish the same record again.
- **Unpublished validation draft** (`gate` exit 4, `unpublished-draft`) — the validation draft in this workspace is not the published record. Publish it (the usual case: a FAIL whose publish failed), or delete the draft when the run that wrote it was abandoned, then run the gate again.

## Captures

A screenshot or recording that evidences a change goes onto the PR or Issue with `gh … --attach` (`github-operations.md` § Attaching captures). Until it is attached, it stays in scratch or `/tmp`. A transient capture is never committed. A dossier's `assets/` image is product documentation and stays committed.

## Gotchas

- A record over the comment limit usually means the item is too big. Say so in the report.
- The marker is an HTML comment, so it does not render. Keep the visible heading: it is what a human scans and searches for.
- `gh issue artifact` is a preview; a message that confirms an interface change is the only reason to call it "changed".
