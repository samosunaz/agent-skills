# Pipeline context

Run `bash "{plugin-root}/scripts/record.sh" context` in the target checkout. It takes no arguments and prints one `key=value` per line. Read the output as data, never as shell commands.

```text
item=42
slug=menu-import
branch=feat/42-menu-import
repo=owner/name
phase=plan
spec_required=false
constitution=CONSTITUTION.md
```

- Git supplies `branch`, `item` and `slug` from `<prefix>/<N>-<slug>`. A detached HEAD or another branch shape exits 2 before any GitHub request.
- `repo` comes from `.claude/samuel.md` in the checkout. If absent in a linked worktree, use the primary checkout’s copy. Missing or invalid config exits 2. See `tracker.md`.
- `constitution` is `CONSTITUTION.md` when present at the checkout root, otherwise `none`.
- Only `phase` and `spec_required` need GitHub. The last standalone `spec_required: true` or `spec_required: false` line in the Brief or plan wins. If absent or unreadable, use `false`. A failed lookup returns local fields with `phase=unknown` and exit 0. Never advance unattended on that default.

Resolve autonomy and orchestration on each invocation. Explicit turn instructions override attended defaults (`autonomy.md`). Unattended runs follow their goal and authority ceiling. Check isolation with Git per `worktree-isolation.md`. The host owns worktree cleanup.

## Phase values

First matching row wins. Use `record.sh read` for evidence and `record.sh gate` for autonomous close. Phase alone never authorizes a push.

| Signal | Phase |
|---|---|
| Closed Issue or `pipeline:in-review` | `end` |
| `pipeline:blocked` or unresolved lookup | `unknown` |
| Living journal, failed validation, or sealed journal awaiting a report | `implement` |
| Validation `PASS` or `PASS WITH NOTES` | `validate` |
| Filled Executor Plan or `pipeline:planned` / `pipeline:ready` | `plan` |
| Published spec | `spec` |
| Otherwise, including pickup with an empty plan | `setup` |

Pickup sets `pipeline:in-progress` before implementation starts. Analysis is read-only and leaves the phase unchanged. A failed validation stops the current run. A later fix resumes implementation. A sealed journal alone still needs validation.

## Skill injection

Copy the single `Pipeline` command in [analyze](../skills/analyze/SKILL.md) and its matching `allowed-tools` entry. Claude Code substitutes `${CLAUDE_SKILL_DIR}` before the shell runs. Rule 4 in `lint-skill-context.sh` checks the exact call and permission. Other modes require their own scoped grants.

On `NO_ITEM`, standalone skills can use an explicit Issue and the configured repo. Before acting on an item, run the command without redirection to distinguish a missing branch from a configuration error. Never combine one item’s records with another branch’s identity. After pickup or a change to the Issue, resolve again.
