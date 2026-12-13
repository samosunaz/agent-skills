# Process Records — on the Issue, never in the tree

A work item produces process records on its way to a PR: the spec, the implementation journal, the validation report and the session handoff. They live on the item's **GitHub Issue as marked comments**. The repository keeps only what outlives the task: code, tests, ADRs, dossiers, `README.md`, `CLAUDE.md`, `REVIEW.md` and `CONSTITUTION.md` (storage map: `tracker.md`). Records that older versions committed to the tree stay readable in Git history (§ Recovery). Nothing reposts them.

## Kinds

| Kind | First line of the comment | Written by | Read by |
|---|---|---|---|
| spec | `<!-- samuel:spec -->` | `/samuel:spec` | `plan`, `analyze`, `validate` |
| journal | `<!-- samuel:journal -->` | `/samuel:implement` at each phase close, `/samuel:validate` when it seals | `implement` on resume, `validate`, `done`, `session-handoff`, `create-review-md` |
| validation | `<!-- samuel:validation -->` | `/samuel:validate` | `done`, `conductor`, `create-review-md` |
| handoff | `<!-- samuel:handoff -->` | `/samuel:session-handoff create` | `session-handoff resume`, `conductor` |

Every write posts a **new** comment. The latest record of a kind supersedes the earlier ones, and the earlier ones stay in the timeline as history. Records are append-only on purpose: the unattended deny list blocks `gh api` (`../skills/conductor/references/autonomous-run.md` § 2), and `gh issue comment --edit-last` edits whichever comment was posted last, which is not always the record.

## Shape

The marker is the first line. A visible header follows it, then the kind's body, then the `samuel:run` block (`github-operations.md` § Run metadata), which carries the engine, model, effort and posting SHA.

```markdown
<!-- samuel:validation -->
### Validation record · #42 — {title}
- **Item**: #42
- **Base**: `origin/main` @ `{short SHA}`
- **Reviewed SHA**: `{full SHA the record is about}`
- **Status**: {PASS | PASS WITH NOTES | FAIL}
- **Checks**: `{command}` → {PASS | FAIL | SKIP}, one per check
- **Evidence**: {where the output is: quoted below, the PR checks, a CI run URL}
- **Limits**: {what these checks cannot prove, or "none stated"}

{body of the kind}

<!-- samuel:run
phase: validate
…
-->
```

- Every kind carries `Item`, `Base`, `Reviewed SHA` and `Status`. `Checks`, `Evidence` and `Limits` are required on `validation` and optional elsewhere.
- `Status` values: spec `draft | clarified`; journal `living | sealed`; validation the verdict; handoff the phase it stopped in.
- The visible heading `{Kind} record · #{item}` is the search handle a human types. The marker is the handle a skill matches.
- Code references follow `github-operations.md` § Linking: SHA permalinks once the branch is pushed, plain `path:line` before that.

## Write, then read back

Posting a record is a GitHub write. It needs the run's authority to comment on the item's own Issue: the human's approval at the checkpoint that produces the record (interactive and `attended-auto`), or an unattended run launched with that goal (`autonomy.md`). A run without it does not post. It keeps the draft in scratch (§ Scratch), reports the record as **unposted** with the draft's path, and stops where a later step needs the record.

1. Compose the body in a file in private scratch (§ Scratch), never in the tree, and post it with `gh issue comment {item} -R {repo} --body-file {file}`. `gh` prints the new comment's URL.
2. Read the latest record of that kind back (§ Read). It must have the URL just printed, `Item: #{item}`, the `Reviewed SHA` you wrote, and `viewerDidAuthor: true`.
3. A mismatch, a post that printed no URL, or a read that failed is a failed write. Keep the draft, report it, and stop. Never continue on a record you could not read back.

**Overflow.** A comment holds at most 65,536 characters. Never cut a record to fit without saying so. Use one of two shapes, and read every piece back:

- **Scoped parts** — the record's header gains `- **Parts**: {n}`, and each further comment opens with `<!-- samuel:{kind}:part {i}/{n} -->` and states which sections it carries. A consumer that cannot read all `{n}` parts after the record treats it as incomplete (§ Accept or reject).
- **A linked artifact** — the record carries its header and summary and links the full text in an artifact the owner has authorized for this run, such as a CI run's log. The record names the link's scope and the reader verifies that the link resolves before relying on it.

## Read — the latest record of a kind

```bash
gh issue view {item} -R {repo} --json comments \
  --jq '[.comments[] | select((.viewerDidAuthor or (.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR"))) and (.body | startswith("<!-- samuel:validation -->")))] | last // empty | "\(.url)\t\(.author.login)\t\(.authorAssociation)\t\(.viewerDidAuthor)\n\(.body)"'
```

- `startswith` matches only a comment that opens with the marker, so a review that quotes a record does not count as one.
- **Source trust is a claim to report, not a proof.** `viewerDidAuthor: true` means the account this run uses wrote the record. `authorAssociation` says how the author relates to the repository; it does not prove write access. The filter drops comments from authors with no association, which on a public repo would otherwise forge a verdict. A record by another account is accepted only when the consumer expects that author, and the report names the login. A record the filter drops, such as one a CI bot posted under `github.token`, reads as absent here: re-run its producer rather than trust it.
- **Incomplete retrieval is not absence.** `gh issue view --json comments` pages through every comment. A non-zero exit, a rate limit, or any error means the read is **unknown**: report it and stop. Only a successful read with empty output means there is no record.

## Accept or reject

A consumer acts on a record only when every check holds. Otherwise it stops and routes back to the producer. A missing, stale, unknown or incomplete record is never a soft warning.

| Check | Fails when | Then |
|---|---|---|
| Retrieved | The read errored or a declared part is missing | Unknown or incomplete. Report it and stop. |
| Exists | A successful read returned no record | The phase never ran or its post failed. Run the producer. |
| Source | The author is neither this account nor one the consumer expects | Untrusted. Report the login and stop. |
| Item | `Item` is not the item being worked | Wrong issue or orphaned context (`task-context.md` § Lifecycle). Stop. |
| Revision | validation: `Reviewed SHA` ≠ the revision acted on (`git rev-parse HEAD`, or the PR head) | Stale proof. Re-run `/samuel:validate`. |
| Status | The status does not allow the step (for example a `living` journal at `done`) | Run the step that sets it. |

A journal or handoff record is expected to trail `HEAD`. Report the commits since its `Reviewed SHA` as "changed since the record" instead of rejecting it.

## Scratch

A journal grows during a phase, a spec during clarification, and a handoff before a new session. Keep each draft in `.claude/scratch/{item}/{kind}.md`. `.claude/` is ignored, and `git check-ignore -q .claude/scratch` confirms it before the first write. When it is not ignored, keep the draft in the conversation, say so, and post only with authority.

Scratch is never the source of truth, never committed, and never published anywhere except the item's own Issue. A session that finds no scratch rebuilds it from the latest record. A draft that was never posted is the only copy of that work: keep it until it is posted or the human discards it. `/samuel:done` deletes `.claude/scratch/{item}/` only when every draft in it matches a record it read back.

## Captures

A screenshot or recording that evidences a change goes onto the PR or Issue with `gh … --attach` (`github-operations.md` § Attaching captures). Until it is attached, it stays outside the tree, in scratch or `/tmp`. A transient capture is never committed. A dossier's `assets/` image is product documentation and stays committed.

## Recovery

Earlier versions committed records under `docs/features/<slug>/` (`implementation-notes.md`, `validation.md`, `spec.md`, `handoff-*.md`). Read them from Git. Do not repost them.

```bash
git log --oneline --all -- 'docs/features/<slug>/'    # the commits that touched them
git show {sha}:docs/features/<slug>/validation.md     # a record as it was at {sha}
```

In this repository they, and the research notes under `docs/research/`, were removed after `c8f664857e1405db64423fcc5e79d166f7210fd1`. `git show c8f6648:docs/features/<slug>/<file>` or `git show c8f6648:docs/research/<file>` reads any of them.

An open item whose branch still commits a journal or spec from before the change: say so and ask. With the human's approval, post its current content as the item's first record of that kind (§ Write, then read back) and only after the read-back `git rm` the file on that branch, so the PR does not ship it. Without approval, leave both the file and the Issue as they are and report the branch as unmigrated.

## Gotchas

- A record that needs parts usually means the item is too big. Say so in the report; the parts still carry everything.
- The marker is an HTML comment, so it does not render. Keep the visible heading: it is what a human scans and searches for.
