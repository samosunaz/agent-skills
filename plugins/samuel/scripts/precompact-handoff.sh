#!/bin/sh
# PreCompact hook: injects handoff rules into the compaction summary so the resumed
# session gets a self-contained handoff. Missing Git or pipeline data never
# suppresses the rules.
# Output is plain stdout: Claude Code appends it to the compaction instructions. PreCompact
# has no hookSpecificOutput variant, and a JSON one fails validation (2.1.289).

cat > /dev/null 2>&1

cat <<'EOF'
COMPACTION HANDOFF RULES (from /samuel:session-handoff / Frequent Intentional Compaction).
The post-compaction session resumes with ZERO context beyond your summary — write it as a
self-contained handoff, not a recap. Structure it with these sections and rules:

1. Task & Progress — what the user asked for; what is DONE (with file:line evidence); what
   REMAINS as concrete, ordered next steps; the exact step in flight when compaction hit.
2. Key learnings — decisions made and why, constraints and gotchas discovered, approaches
   tried and rejected (so they are not retried).
3. Exact references — keep verbatim: file paths with line numbers, branch names, Issue/PR
   numbers, IDs, URLs, commands already run and their relevant outcomes. Never paraphrase
   an identifier.
4. Work in flight — uncommitted changes, background tasks/agents still running, pending
   verifications or user approvals, and any journal, spec or handoff draft in the
   private record scratch (record.sh scratch prints it) not yet published to the
   Issue as a samuel:* record (name its path: it is the only copy).
5. Resume protocol — the first actions for the resumed session, plus the sources of truth
   to reconcile against (git status/log, the GitHub Issue and its samuel:journal /
   samuel:handoff records, the tracker) instead of trusting this summary blindly.

Style: terse bullets over prose; reference code by path:line, never inline large code
blocks; state blockers and open questions explicitly.
EOF
if context=$(bash "$(dirname "$0")/record.sh" context 2>/dev/null); then
  printf '\nActive pipeline (refresh with record.sh context on resume):\n%s\n' "$context"
else
  branch=$(git branch --show-current 2>/dev/null)
  [ -z "$branch" ] || printf '\nActive git branch: %s\n' "$branch"
fi
exit 0
