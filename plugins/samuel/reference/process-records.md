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

1. Compose the body in a file and post it with `gh issue comment {item} -R {repo} --body-file {file}`. Keep the file in private scratch (§ Scratch), never in the tree. `gh` prints the new comment's URL.
2. Read the latest record of that kind back (§ Read). It must have the URL just printed, `Item: #{item}`, and the `Reviewed SHA` you wrote.
3. A mismatch, or a post that printed no URL, is a failed write. Stop and report it. Never continue on a record you could not read back.

## Read — the latest record of a kind

```bash
gh issue view {item} -R {repo} --json comments \
  --jq '[.comments[] | select((.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR")) and (.body | startswith("<!-- samuel:validation -->")))] | last // empty | "\(.url)\n\(.body)"'
```

`startswith` matches only a comment that opens with the marker, so a review that quotes a record does not count as one. The `authorAssociation` filter drops a marker posted by someone without write access, which on a public repo would otherwise forge a verdict. Empty output means there is no record.

## Accept or reject

A consumer acts on a record only when every check holds. Otherwise it stops and routes back to the producer. A missing or stale record is never a soft warning.

| Check | Fails when | Then |
|---|---|---|
| Exists | No comment opens with the marker | The phase never ran or its post failed. Run the producer. |
| Item | `Item` is not the item being worked | Wrong issue or orphaned context (`task-context.md` § Lifecycle). Stop. |
| Revision | validation: `Reviewed SHA` ≠ the revision acted on (`git rev-parse HEAD`, or the PR head) | Stale proof. Re-run `/samuel:validate`. |
| Status | The status does not allow the step (for example a `living` journal at `done`) | Run the step that sets it. |

A journal or handoff record is expected to trail `HEAD`. Report the commits since its `Reviewed SHA` as "changed since the record" instead of rejecting it.

## Scratch

A journal grows during a phase, and a spec grows during clarification. Keep that draft in `.claude/scratch/{item}/{kind}.md`. `.claude/` is ignored, and `git check-ignore -q .claude/scratch` confirms it before the first write. When it is not ignored, keep the draft in the conversation and post at the moments the Kinds table names.

Scratch is never the source of truth. A session that finds no scratch rebuilds it from the latest record. Scratch is never committed, never published anywhere except the item's own Issue, and `/samuel:done` deletes `.claude/scratch/{item}/` with the task context.

## Captures

A screenshot or recording that evidences a change goes onto the PR or Issue with `gh … --attach` (`github-operations.md` § Attaching captures). Until it is attached, it stays outside the tree, in scratch or `/tmp`. A transient capture is never committed. A dossier's `assets/` image is product documentation and stays committed.

## Recovery

Earlier versions committed records under `docs/features/<slug>/` (`implementation-notes.md`, `validation.md`, `spec.md`, `handoff-*.md`). Read them from Git. Do not repost them.

```bash
git log --oneline --all -- 'docs/features/<slug>/'    # the commits that touched them
git show {sha}:docs/features/<slug>/validation.md     # a record as it was at {sha}
```

In this repository they, and the research notes under `docs/research/`, were removed after `c8f664857e1405db64423fcc5e79d166f7210fd1`. `git show c8f6648:docs/features/<slug>/<file>` or `git show c8f6648:docs/research/<file>` reads any of them.

An open item whose branch still commits a journal or spec from before the change: post its current content as the item's first record of that kind, then `git rm` the file on the same branch, so the PR does not ship it.

## Gotchas

_Add a line each time Claude trips on something._

- A comment holds at most 65,536 characters. A record that does not fit means the item is too big. Post the header, the counters and every open entry, and state what was cut.
- The marker is an HTML comment, so it does not render. Keep the visible heading: it is what a human scans and searches for.
