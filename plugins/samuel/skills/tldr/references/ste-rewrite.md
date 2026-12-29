# STE rewrite guide

Spoke of `/samuel:tldr`. Operational rules for rewriting prose to the Simplified Technical English standard.

Table of contents:

1. Jargon: keep vs replace
2. Deletion patterns
3. Sentence surgery
4. Before/after pairs
5. Self-check

## 1. Jargon: keep vs replace

"Tech jargon" is two different problems. One list stays. The other goes.

### Keep, in English, unexpanded

These name exactly one thing. A translation invents a second name for it, which is the failure this standard exists to prevent.

`PR` · `issue` · `branch` · `worktree` · `commit` · `squash` · `rebase` · `merge` · `rollback` · `deploy` · `CI` · `lint` · `gate` · `hook` · `endpoint` · `payload` · `schema` · `migration` · `cache` · `race condition` · `timeout` · `prompt` · `subagent` · `diff` · `stack trace`

The rule holds when the surrounding text is in another language. Writing in Spanish does not license "solicitud de extracción" for `PR` or "rama" for `branch`.

### Replace or delete

Use only details the source supplies. Keep any qualifier that changes the meaning.

| Jargon | Use instead |
|---|---|
| leverage, utilize | use |
| surface (verb) | show |
| streamline | simplify |
| facilitate, enable, unlock | let, or delete |
| architected | designed |
| delve into, deep dive | review |
| align on | agree on |
| circle back | revisit X |
| bandwidth | time |
| low-hanging fruit | name the task |
| best practices | name the practice |
| robust, solid, powerful | say what it withstands, or delete |
| seamless, elegant, clean | delete |
| comprehensive | name the stated scope |
| significant, substantial | use the reported change |
| performant | give the reported metric |
| scalable | give the stated load limit |
| production-ready | keep the readiness assessment and its limits |
| properly, correctly | delete |
| in order to | to |
| basically, essentially | delete |
| it's worth noting that | delete |
| as mentioned above | name the thing |
| at the end of the day | delete |
| landscape, ecosystem (metaphor) | name the real system |

`orchestrate` is the edge case. Keep it when it names agent or workflow orchestration, which is a real thing in this stack (`/samuel:coordinate`). Replace it with "coordinate" anywhere else.

## 2. Deletion patterns

| Pattern | Example | Action |
|---|---|---|
| Opener | "Let me look at the file to understand…" | Delete. Show the result. |
| Closer | "Want me to update the tests too?" | Delete, unless it is a real blocking question. |
| Self-narration | "Now that I've read `auth.ts`, I can see that…" | Keep `auth.ts` with the finding. Cut the narration. |
| Recap | Prose describing the diff shown above it | Cut only what the reader already has. |
| Empty hedge | "I think it is safe to say the build failed." | "The build failed." |
| Filler adjective | "a robust and elegant solution" | Delete both adjectives. |
| Motivational closer | "Great work!" | Delete. |
| Tricolon | Three claims in a row | Split the sentence. Keep every distinct claim. |
| Em dash | "The hook fails — the path does not exist" | "The hook fails. The path does not exist." |

Keep the reason for uncertainty when given. "I did not run the tests, so I do not know if they pass." Sequence alone does not establish cause.

## 3. Sentence surgery

**Split a subordinated chain.**

- Before: "Given that the worktree already exists and the branch is created, the next step is to check that the context is loaded before starting implementation."
- After: "The worktree and branch already exist. Check that the context is loaded before starting implementation."

**Name the referent.**

- Before: "We renamed `parseUser`. That change breaks the import at `auth.ts:14`."
- After: "Our `parseUser` rename breaks the import at `auth.ts:14`."

**Keep every consequence attached to its condition.**

- Before: "A lock on a branch prevents new pushes to that branch and leaves existing builds running."
- After: "If a branch is locked, existing builds continue. The lock blocks new pushes to that branch."

**Break the noun stack.**

- Before: "GitHub issue pipeline label sync workflow"
- After: "the workflow that syncs pipeline labels on GitHub issues"

**Keep an unknown count unknown.**

- Before: "It is worth mentioning that several tests failed."
- After: "Several tests failed."

## 4. Before/after pairs

### Pair A: agent status report

Before:

> Perfect, I've gone ahead and refactored the authentication module, leveraging the existing repository pattern. This should significantly improve testability. It's worth noting that I also updated a few tests that were failing. Would you like me to look at anything else?

After:

> I refactored the authentication module to use the existing repository pattern. I expect the change to make the module much easier to test. I also updated a few failing tests.

### Pair B: instructions

Before:

> In order to proceed correctly with the deploy, it would be advisable to first validate that the CI pipeline has passed successfully, and once you have verified that, you could consider merging the PR, keeping in mind that if there are conflicts they would need to be resolved beforehand.

After:

> Before deploying, you should check that CI passed. If CI passed, you can consider merging the PR. Resolve any conflicts before merging.

### Pair C: diagnosis

Before:

> After investigating the code, we think the most likely explanation is a race condition that occurs when multiple concurrent requests attempt to leverage the same cache instance.

After:

> Our code review suggests the likely cause is a race condition when concurrent requests share the same cache.

### Pair D: protected span

Before:

> The following command should reset the worktree to a clean state.
> ```bash
> git reset --hard origin/main
> ```
> Be aware that the command discards local changes to tracked files.

After:

> This command discards local changes to tracked files. It should reset the worktree to a clean state.
> ```bash
> git reset --hard origin/main
> ```

The warning moves ahead of the command. The command stays identical.

### Pair E: the TL;DR block of a PR

Structure and chips: `../../../reference/github-operations.md` § TL;DR. This pair is about the prose inside it.

Before:

> **What:** This PR implements the Redis read-through cache from #47 for `GET /events/:id`.
> **Why:** It is worth noting that the event page calls this endpoint, whose p95 response time was 340 ms.
> **Caveat:** In order for the cache key to include the tenant ID, you must run migration `0031` before deploying.

After:

> **What:** Adds the Redis read-through cache from #47 to `GET /events/:id`.
> **Why:** The event page calls this endpoint, whose p95 response time was 340 ms.
> **Caveat:** Run migration `0031` before deployment so the cache key includes the tenant ID.

## 5. Self-check

Check silently before printing.

1. Is it clear what changes and what stays unchanged?
2. Does each condition still lead to every stated consequence?
3. Does the source support each claim at the same level of certainty?
4. Is every protected span byte-identical?
5. Does the rewrite use the source language and consistent terms, with one reading per sentence?
