#!/usr/bin/env bash
# Behavioral test for plugins/samuel/scripts/record.sh against a fake gh written
# below. No network and no credentials: gh resolves to the fake, its host is
# mock.invalid and every token variable is blank.
set -euo pipefail
cd "$(dirname "$0")/.."
SCRIPT="$PWD/plugins/samuel/scripts/record.sh"
DIGEST="$PWD/plugins/samuel/skills/create-review-md/scripts/review-md.sh"
command -v jq >/dev/null || { echo "test-record: jq is required"; exit 1; }

work=$(mktemp -d "${TMPDIR:-/tmp}/test-record.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/ghconfig" "$work/scratch"
cat > "$work/bin/gh" <<'MOCK'
#!/usr/bin/env bash
# Fake gh. State: $GH_MOCK_STATE/issues/{n}/{body.md,artifacts/{m}/v{k}.md+meta.json,comments/{k}.md+.json}.
# GH_MOCK_LOGIN (default bot), GH_MOCK_ASSOC (default MEMBER), GH_MOCK_VERSION
# (default 2.107.0), GH_MOCK_NOART=1 (artifacts unsupported), GH_MOCK_FAIL=sub[:n][:after],...
# GH_MOCK_CANON (owner/name GitHub reports as the Issue's canonical repository; default -R).
# GH_MOCK_DENY=create|ratelimit: every artifact create fails with an HTTP 403
# (a permission refusal, or a secondary rate limit).
# GH_MOCK_RACE=login: the next artifact edit first lands that login's version
# (s/Local/Concurrent/ of the caller's body), then fails for the caller.
set -euo pipefail
S=${GH_MOCK_STATE:?}
LOGIN=${GH_MOCK_LOGIN:-bot}
printf 'gh %s\n' "$*" >> "$S/calls.log"
for a in "$@"; do case "$a" in delete|api) echo "fake gh: '$a' refused" >&2; exit 99 ;; esac; done
repo=acme/widget json= jq_q= body_file= name= pos=()
while [ $# -gt 0 ]; do
  case "$1" in
    -R|--repo) repo=$2; shift 2 ;; --json) json=$2; shift 2 ;; -q|--jq) jq_q=$2; shift 2 ;;
    -F|--body-file) body_file=$2; shift 2 ;; --name) name=$2; shift 2 ;;
    --type|--hostname|--state|--limit) shift 2 ;; --active) shift ;;
    *) pos+=("$1"); shift ;;
  esac
done
set -- "${pos[@]+"${pos[@]}"}"
tick() { local n; n=$(( $(cat "$S/seq" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$S/seq"; printf '2026-12-01T00:%02d:%02dZ' $((n / 60)) $((n % 60)); }
fail_when() {
  local sub=$1 phase=$2 spec n s k w
  [ "$phase" = before ] && { n=$(( $(cat "$S/count.$sub" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$S/count.$sub"; }
  n=$(cat "$S/count.$sub" 2>/dev/null || echo 0)
  IFS=, read -ra specs <<<"${GH_MOCK_FAIL:-}"
  for spec in "${specs[@]+"${specs[@]}"}"; do
    IFS=: read -r s k w <<<"$spec"
    [ "$s" = "$sub" ] || continue
    case "$k" in after) w=after; k= ;; esac
    [ -z "$k" ] || [ "$k" = "$n" ] || continue
    if [ "${w:-}" = after ] && [ "$phase" = after ]; then echo "fake gh: $sub failed after writing" >&2; exit 1; fi
    if [ "${w:-}" != after ] && [ "$phase" = before ]; then echo "fake gh: $sub failed" >&2; exit 1; fi
  done
  return 0
}
emit() { if [ -n "$jq_q" ]; then jq -r "$jq_q"; else jq .; fi; }
pick() { jq --arg f "$json" 'def keep: with_entries(select(.key as $k | ($f | split(",") | index($k))));
  if type == "array" then map(keep) else keep end'; }
I() { mkdir -p "$S/issues/$1/artifacts" "$S/issues/$1/comments"; touch "$S/issues/$1/body.md"; printf '%s' "$S/issues/$1"; }
artifact_json() { local d="$1" k; k=$(ls "$d" | grep -c '^v[0-9]*\.md$' || true)
  jq --rawfile b "$d/v$k.md" --argjson k "$k" '. + {body: $b, versions: [range(1; $k + 1) | {number: .}]}' "$d/meta.json"; }
comments_json() { local d=$1 f out='[]'
  for f in $(ls "$d/comments" | grep '\.json$' | sort -n); do
    out=$(jq -c --slurpfile m "$d/comments/$f" --rawfile b "$d/comments/${f%.json}.md" --arg me "$LOGIN" \
      '. + [$m[0] + {body: $b, viewerDidAuthor: ($m[0].author.login == $me)}]' <<<"$out")
  done; printf '%s' "$out"; }
issue_json() { local n=$1 d; d=$(I "$n")
  jq -n --rawfile b "$d/body.md" --argjson c "$(comments_json "$d")" --arg n "$n" --arg r "${GH_MOCK_CANON:-$repo}" \
    --arg state "${GH_MOCK_ISSUE_STATE:-CLOSED}" --arg label "${GH_MOCK_LABEL:-}" \
    '{number: ($n | tonumber), title: "Fixture \($n)", state: $state, labels: [select($label != "") | {name: $label}], body: $b, comments: $c, url: "https://github.com/\($r)/issues/\($n)"}'; }
case "${1-} ${2-}" in
  "version "*) fail_when version before
    printf 'gh version %s (2026-12-10)\n' "${GH_MOCK_VERSION:-2.107.0}" ;;
  "auth status") fail_when auth before
    jq -n --arg h "${GH_HOST:-github.com}" --arg l "$LOGIN" '{hosts: {($h): [{active: true, login: $l}]}}' | emit ;;
  "issue list") fail_when issue-list before
    all='[]'; for n in $(ls "$S/issues" 2>/dev/null | sort -n); do all=$(jq -c --argjson i "$(issue_json "$n")" '. + [$i]' <<<"$all"); done
    printf '%s' "$all" | pick | emit ;;
  "issue view") fail_when issue-view before
    issue_json "$3" | pick | emit ;;
  "issue edit") fail_when issue-edit before
    d=$(I "$3"); cp "$body_file" "$d/body.md"; fail_when issue-edit after ;;
  "issue comment") fail_when issue-comment before
    d=$(I "$3"); k=$(( $(ls "$d/comments" | grep -c '\.json$' || true) + 1 ))
    url="https://github.com/$repo/issues/$3#issuecomment-$((1000 * $3 + k))"
    cp "$body_file" "$d/comments/$k.md"
    jq -n --arg l "$LOGIN" --arg a "${GH_MOCK_ASSOC:-MEMBER}" --arg u "$url" --arg t "$(tick)" \
      '{author: {login: $l}, authorAssociation: $a, url: $u, createdAt: $t}' > "$d/comments/$k.json"
    fail_when issue-comment after
    echo "$url" ;;
  "issue artifact")
    [ "${GH_MOCK_NOART:-0}" = 0 ] || { echo "fake gh: issue artifacts are not enabled for this repository" >&2; exit 1; }
    sub=${3-} n=${4-} m=${5-}; d=$(I "$n")
    case "$sub" in
      list) fail_when artifact-list before
        all='[]'; for a in $(ls "$d/artifacts" | sort -n); do all=$(jq -c --argjson a "$(artifact_json "$d/artifacts/$a")" '. + [$a]' <<<"$all"); done
        printf '%s' "$all" | pick | emit ;;
      view) fail_when artifact-view before
        [ -d "$d/artifacts/$m" ] || { echo "fake gh: no artifact $m" >&2; exit 1; }
        artifact_json "$d/artifacts/$m" | pick | emit ;;
      create) [ "${GH_MOCK_DENY:-}" != create ] || { echo "HTTP 403: Resource not accessible by integration (https://api.mock.invalid/graphql)" >&2; exit 1; }
        [ "${GH_MOCK_DENY:-}" != ratelimit ] || { echo "HTTP 403: You have exceeded a secondary rate limit. Please wait a few minutes before you try again." >&2; exit 1; }
        fail_when artifact-create before
        m=$(( $(ls "$d/artifacts" | sort -n | tail -1 || echo 0) + 1 )); mkdir -p "$d/artifacts/$m"
        cp "$body_file" "$d/artifacts/$m/v1.md"; t=$(tick)
        jq -n --argjson m "$m" --arg nm "$name" --arg l "$LOGIN" --arg t "$t" --arg u "https://github.com/$repo/issues/$n/artifacts/$m" \
          '{number: $m, name: $nm, type: "generic", creator: {login: $l}, updatedByActor: {login: $l}, updatedAt: $t, url: $u}' > "$d/artifacts/$m/meta.json"
        fail_when artifact-create after ;;
      edit) a="$d/artifacts/$m"
        if [ -n "${GH_MOCK_RACE:-}" ] && [ ! -e "$S/raced" ]; then touch "$S/raced"
          k=$(( $(ls "$a" | grep -c '^v[0-9]*\.md$' || true) + 1 )); sed s/Local/Concurrent/ "$body_file" > "$a/v$k.md"
          jq --arg l "$GH_MOCK_RACE" --arg t "$(tick)" '.updatedByActor = {login: $l} | .updatedAt = $t' "$a/meta.json" > "$a/meta.tmp"; mv "$a/meta.tmp" "$a/meta.json"
          echo "fake gh: artifact edit failed" >&2; exit 1; fi
        fail_when artifact-edit before
        k=$(( $(ls "$a" | grep -c '^v[0-9]*\.md$' || true) + 1 )); cp "$body_file" "$a/v$k.md"
        jq --arg l "$LOGIN" --arg t "$(tick)" '.updatedByActor = {login: $l} | .updatedAt = $t' "$a/meta.json" > "$a/meta.tmp"; mv "$a/meta.tmp" "$a/meta.json"
        fail_when artifact-edit after ;;
      *) echo "fake gh: unsupported artifact $sub" >&2; exit 2 ;;
    esac ;;
  *) echo "fake gh: unsupported: $*" >&2; exit 2 ;;
esac
MOCK
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" GH_HOST=mock.invalid GH_CONFIG_DIR="$work/ghconfig" GH_TOKEN= GITHUB_TOKEN= SAMUEL_SCRATCH_ROOT="$work/scratch"
unset GH_MOCK_ISSUE_STATE GH_MOCK_LABEL GH_MOCK_FAIL GH_MOCK_LOGIN GH_MOCK_ASSOC GH_MOCK_VERSION GH_MOCK_NOART GH_MOCK_CANON GH_MOCK_DENY
[ "$(command -v gh)" = "$work/bin/gh" ] || { echo "test-record: gh does not resolve to the fake"; exit 1; }
# Inside a git hook GIT_DIR points at the repo being committed; never write there.
unset $(git rev-parse --local-env-vars)

g() { git -c user.name=t -c user.email=t@example.invalid "$@"; }
mkdir -p "$work/origin"
( cd "$work/origin" && git init -q -b main && g commit -q --allow-empty -m base )
git clone -q "$work/origin" "$work/a" 2>/dev/null
cd "$work/a"
g checkout -q -b feat/7-x
g commit -q --allow-empty -m one
git worktree add -q "$work/b" HEAD 2>/dev/null   # a second session's checkout of the same branch tip
R=acme/widget

fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { # name expected-exit command...
  local name=$1 want=$2; shift 2
  rm -f "$GH_MOCK_STATE"/count.*
  set +e; "$@" > "$work/out" 2> "$work/err"; local got=$?; set -e
  if [ "$got" = "$want" ]; then ok "$name"; else bad "$name: exit $got, want $want"; sed 's/^/     /' "$work/err" "$work/out" | head -20; fi
}
has() { if grep -qF -- "$3" "$2"; then ok "$1"; else bad "$1: '$3' not in $2"; sed 's/^/     /' "$2" | head -8; fi; }
hasnt() { if grep -qF -- "$3" "$2"; then bad "$1: '$3' in $2"; else ok "$1"; fi; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: got '$2', want '$3'"; fi; }

D() { printf '%s/issues/7' "$GH_MOCK_STATE"; }
fresh() { export GH_MOCK_STATE="$work/state.$1"; mkdir -p "$(D)/artifacts" "$(D)/comments"
  printf '<!-- samuel:brief -->\n## Brief\n\nText.\n\n<!-- samuel:plan -->\n## Executor Plan\n\nSteps.\n\n<!-- samuel:run\nphase: plan\nagent: claude\nmodel: m\neffort: high\nsha: 00000000\n-->\n' > "$(D)/body.md"
  cp "$(D)/body.md" "$work/body0.md"; }
arts() { ls "$(D)/artifacts" | grep -c . || true; }
vers() { ls "$(D)/artifacts/$1" | grep -c '^v' || true; }
ncomments() { ls "$(D)/comments" | grep -c '\.json$' || true; }
idx() { grep -c "^> \*\*$1 record:\*\* " "$(D)/body.md" || true; }
# A comment as an earlier version posted it: login association body-file.
seed_comment() { GH_MOCK_LOGIN=$1 GH_MOCK_ASSOC=$2 gh issue comment 7 -R "$R" --body-file "$3" > /dev/null; }
RUN=(--phase validate --agent claude --model claude-opus-5-5 --effort medium)
rd() { bash "$SCRIPT" read --repo "$R" --item 7 --kind "$@"; }
src_of() { local s; s=$(rd "$1" 2>/dev/null | sed -nE '1s/.* source=([^ ]+) .*/\1/p'); echo "${s:-none}"; }
mbase() { git merge-base HEAD origin/main; }
pub() { # kind status on-fail [extra...]
  local k=$1 st=$2 of=$3 ex=(); shift 3
  case "$k" in journal|handoff) ex=(--expect "${EXPECT:-$(src_of "$k")}") ;;
    validation) ex=(--tested "${TESTED:-$(git rev-parse HEAD)}" --tested-base "${TESTED_BASE:-$(mbase)}" --checks "bun run gate → PASS" --evidence "quoted below" --limits "none stated") ;; esac
  bash "$SCRIPT" publish --repo "$R" --item 7 --kind "$k" --status "$st" "${RUN[@]}" \
    --body-file "${BODY_FILE:-$work/body.md}" --on-fail "$of" "${ex[@]}" "$@"
}
printf '### Overall: PASS\n\nFinding with `code` and $dollar.\n' > "$work/body.md"
printf '### Overall: FAIL\n\nAnother report.\n' > "$work/other.md"
HEAD_SHA=$(git rev-parse HEAD)
legacy() { # kind item sha status → a comment body as PR #130 wrote it
  printf '<!-- samuel:%s -->\n### %s record · #%s\n- **Item**: #%s\n- **Base**: `origin/main` @ `abc1234`\n- **Reviewed SHA**: `%s`\n- **Status**: %s\n\nLegacy body %s.\n\n<!-- samuel:run\nphase: validate\nagent: claude\nmodel: m\neffort: e\nsha: %s\n-->\n' \
    "$1" "$1" "$2" "$2" "$3" "$4" "$4" "${3:0:8}"
}

# --- branch and Issue context --------------------------------------------------
fresh context
export GH_MOCK_ISSUE_STATE=OPEN GH_MOCK_LABEL=pipeline:triage
ctx() { bash "$SCRIPT" context; }
mkdir .claude
printf '%s\n' '---' 'repo: acme/widget   # the configured repo' '---' > .claude/samuel.md
cd "$work/b"
check "context: detached" 2 ctx
g checkout -q -b release/v2
check "context: incidental digits are not an item" 2 ctx
has "context: explains branch format" "$work/err" '<prefix>/<N>-<slug>'
[ ! -f "$GH_MOCK_STATE/calls.log" ] && ok "context: no gh without item" || bad "context: called gh without item"
g checkout -q -b fix/7-parse-v2
printf '%s\n' '## Brief' '<!-- samuel:plan -->' '## Executor Plan' '_Not planned yet — run /samuel:plan._' \
  '<!-- samuel:run' 'phase: plan' '-->' > "$(D)/body.md"
check "context: linked worktree uses repo config" 0 ctx
eq "context: stub and defaults" "$(cat "$work/out")" 'item=7
slug=parse-v2
branch=fix/7-parse-v2
repo=acme/widget
phase=setup
spec_required=false
constitution=none'
has "context: explicit target" "$GH_MOCK_STATE/calls.log" "issue view 7 -R acme/widget"
mkdir .claude
printf 'repo: local/override\n' > .claude/samuel.md
touch CONSTITUTION.md
GH_MOCK_FAIL=issue-view check "context: offline" 0 ctx
eq "context: local values survive gh failure" "$(cat "$work/out")" 'item=7
slug=parse-v2
branch=fix/7-parse-v2
repo=local/override
phase=unknown
spec_required=false
constitution=CONSTITUTION.md'
rm .claude/samuel.md CONSTITUTION.md
rmdir .claude
for label in planned ready; do
  eq "context: pipeline:$label" "$(GH_MOCK_LABEL=pipeline:$label ctx | grep '^phase=')" phase=plan
done
export GH_MOCK_LABEL=pipeline:in-progress
printf '## Brief\nspec_required: true\n' > "$(D)/body.md"
check "context: pickup alone is not implementation" 0 ctx
has "context: still setup" "$work/out" phase=setup
has "context: explicit Brief hint" "$work/out" spec_required=true
check "context: publish spec" 0 pub spec clarified stop
eq "context: spec" "$(ctx | grep '^phase=')" phase=spec
printf '\n<!-- samuel:plan -->\n## Executor Plan\nspec_required: false\n### Steps\n1. Parse.\n' >> "$(D)/body.md"
check "context: plan after pickup" 0 ctx
has "context: plan supersedes spec" "$work/out" phase=plan
has "context: plan hint wins" "$work/out" spec_required=false
check "context: publish living journal" 0 pub journal living stop
eq "context: living" "$(ctx | grep '^phase=')" phase=implement
check "context: seal journal" 0 pub journal sealed stop
eq "context: seal alone still needs validation" "$(ctx | grep '^phase=')" phase=implement
for verdict in FAIL 'PASS WITH NOTES' PASS; do
  check "context: publish $verdict" 0 pub validation "$verdict" stop
  want=validate
  [ "$verdict" != FAIL ] || want=implement
  eq "context: validation $verdict" "$(ctx | grep '^phase=')" "phase=$want"
done
eq "context: artifact failure" "$(GH_MOCK_FAIL=artifact-view ctx | grep '^phase=')" phase=unknown
eq "context: blocked" "$(GH_MOCK_LABEL=pipeline:blocked ctx | grep '^phase=')" phase=unknown
eq "context: in review" "$(GH_MOCK_LABEL=pipeline:in-review ctx | grep '^phase=')" phase=end
eq "context: closed" "$(GH_MOCK_ISSUE_STATE=CLOSED ctx | grep '^phase=')" phase=end
fresh contextcomment
GH_MOCK_NOART=1 check "context: publish fallback" 0 pub validation PASS comment
eq "context: indexed fallback" "$(ctx | grep '^phase=')" phase=validate
unset GH_MOCK_ISSUE_STATE GH_MOCK_LABEL
g checkout -q --detach HEAD
cd "$work/a"
rm .claude/samuel.md
rmdir .claude

# --- usage ----------------------------------------------------------------------
fresh usage
check "usage: unknown kind" 2 pub analyze PASS stop
check "usage: status outside the kind's set" 2 pub validation READY stop
check "usage: --on-fail is never inferred" 2 bash "$SCRIPT" publish --repo "$R" --item 7 --kind spec --status draft "${RUN[@]}" --body-file "$work/body.md"
check "usage: journal needs --expect" 2 bash "$SCRIPT" publish --repo "$R" --item 7 --kind journal --status living "${RUN[@]}" --body-file "$work/body.md" --on-fail stop
check "usage: run metadata required" 2 bash "$SCRIPT" publish --repo "$R" --item 7 --kind spec --status draft --body-file "$work/body.md" --on-fail stop
printf 'Body.\n\n<!-- samuel:run\nphase: spec\n-->\n' > "$work/withrun.md"
BODY_FILE="$work/withrun.md" check "usage: the body carries no run block of its own" 2 pub spec draft stop
check "missing before anything" 3 rd spec
eq "missing: nothing written" "$(arts):$(ncomments)" 0:0

# --- legacy comments stay readable (PR #130 behavior) ---------------------------
fresh legacy
legacy validation 7 "$HEAD_SHA" PASS > "$work/l1.md"; seed_comment owner OWNER "$work/l1.md"
legacy validation 7 "$HEAD_SHA" FAIL > "$work/l2.md"; seed_comment stranger NONE "$work/l2.md"
check "legacy: newest trusted comment is readable" 0 rd validation --current
has "legacy: surfaced as legacy" "$work/out" "surface=legacy"
has "legacy: verified=legacy, untrusted ignored" "$work/out" "verified=legacy status=PASS"
check "legacy: status discovers it" 0 bash "$SCRIPT" status --repo "$R" --item 7
has "legacy: status line" "$work/out" "SOURCE kind=validation state=legacy surface=legacy"
check "legacy: the gate never accepts it" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "legacy: gate reason" "$work/out" "reason=legacy"
legacy validation 70 "$HEAD_SHA" PASS > "$work/l3.md"; seed_comment owner OWNER "$work/l3.md"
check "legacy: a newer record of another item stops the read" 4 rd validation
legacy validation 7 "$(printf '0%.0s' {1..40})" PASS > "$work/l4.md"; seed_comment owner OWNER "$work/l4.md"
check "legacy: stale revision refused with --current" 4 rd validation --current
printf '<!-- samuel:handoff -->\r\n### Handoff record · #7\r\n- **Item**: #7  ·  **Base**: main  ·  **Reviewed SHA**: `%s`  ·  **Status**: implement\r\n\r\nOld joined header.\r\n' "$HEAD_SHA" > "$work/l5.md"
seed_comment owner OWNER "$work/l5.md"
check "legacy: a joined header still reads" 0 rd handoff
has "legacy: joined header fields" "$work/out" "revision=$HEAD_SHA"

# --- migration on the first authorized write, no dual writing -------------------
fresh migrate
legacy validation 7 "$HEAD_SHA" FAIL > "$work/l1.md"; seed_comment owner OWNER "$work/l1.md"
n0=$(ncomments)
check "migrate: first publish over a legacy comment" 0 pub validation PASS stop
has "migrate: an artifact" "$work/out" "RECORD kind=validation surface=artifact ref=1"
eq "migrate: no new comment, legacy untouched" "$(ncomments):$(cmp -s "$work/l1.md" "$(D)/comments/1.md" && echo same)" "$n0:same"
eq "migrate: one index line" "$(idx Validation)" 1
eq "migrate: index sits in the Brief" "$(awk '/^> \*\*Validation record:/{a=NR} /^<!-- samuel:plan -->/{p=NR} END{print (a && a < p)}' "$(D)/body.md")" 1
check "migrate: indexed read" 0 rd validation --current
has "migrate: verified" "$work/out" "surface=artifact"
has "migrate: verified PASS" "$work/out" "verified=yes status=PASS"
has "provenance: run block stamped at HEAD" "$(D)/artifacts/1/v1.md" "sha: ${HEAD_SHA:0:8}"
has "provenance: Reviewed SHA" "$(D)/artifacts/1/v1.md" "- **Reviewed SHA**: \`$HEAD_SHA\`"
has "body: run block of this phase added" "$(D)/body.md" "phase: validate"
has "body: other blocks kept" "$(D)/body.md" "phase: plan"
check "migrate: gate goes" 0 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: go line" "$work/out" "GATE result=go item=#7"
check "second publish is a new version" 0 pub validation "PASS WITH NOTES" stop
eq "second publish: one artifact, two versions, one index" "$(arts):$(vers 1):$(idx Validation)" 1:2:1
check "an identical retry adds no version" 0 pub validation "PASS WITH NOTES" stop
eq "retry: still two versions" "$(vers 1)" 2
check "gate stops on PASS WITH NOTES" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: status reason" "$work/out" "reason=status"
check "interactive --current accepts PASS WITH NOTES" 0 rd validation --current

# --- the close gate binds to tree, HEAD and base --------------------------------
pub validation PASS stop > /dev/null
touch dirty.txt
check "gate: dirty tree" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: dirty reason" "$work/out" "reason=dirty"
check "publish: a dirty tree is not published" 8 pub validation PASS stop
rm dirty.txt
check "baseline" 0 bash "$SCRIPT" baseline --repo "$R" --item 7
has "baseline line" "$work/out" "head=$HEAD_SHA base=$(mbase) clean=yes"
g commit -q --allow-empty -m two
check "gate: stale head" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: stale-head reason" "$work/out" "reason=stale-head"
check "read --current: stale head" 4 rd validation --current
TESTED=$HEAD_SHA check "publish: HEAD moved since the baseline" 8 pub validation PASS stop
pub validation PASS stop > /dev/null
( cd "$work/origin" && g commit -q --allow-empty -m upstream ) && git fetch -q origin && g merge -q --no-edit origin/main
TESTED_BASE=$(git rev-parse HEAD~1) check "publish: base moved" 8 pub validation PASS stop
g reset -q --hard HEAD~1; git update-ref refs/remotes/origin/main "$(git rev-parse HEAD~1)"
HEAD_SHA=$(git rev-parse HEAD)

# --- partial writes and their recovery ------------------------------------------
fresh retry
GH_MOCK_FAIL=issue-edit:1 check "index edit fails after create" 5 pub spec draft stop
has "names the pending index" "$work/err" "index pending"
check "read refuses a pending index" 5 rd spec
check "status reports it" 0 bash "$SCRIPT" status --repo "$R" --item 7
has "status: unindexed artifact" "$work/out" "SOURCE kind=spec state=ambiguous surface=none ref=none url=none named=1 reason=unindexed-artifacts"
check "the exact retry indexes it" 0 pub spec draft stop
eq "retry: one artifact, one version, indexed" "$(arts):$(vers 1):$(idx Spec)" 1:1:1

# --- a changed record after a failed index edit adopts its own artifact (M1) ----
fresh adopt
rm -rf "$work/scratch"/*
JRUN=(--phase implement --agent claude --model m --effort e)
bash "$SCRIPT" journal open --repo "$R" --item 7 > "$work/o" 2>&1
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/o")
printf '> **Status**: living\n\n### D-001 · first\n' > "$jf"
GH_MOCK_FAIL=issue-edit:1 check "adopt: the first journal sync loses its index edit" 5 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
printf '\n### D-002 · written before the rerun\n' >> "$jf"
check "adopt: the next sync of a changed journal adopts its artifact" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
has "adopt: says so" "$work/err" "adopting this login's unindexed artifact 1"
eq "adopt: one journal artifact, two versions, indexed" "$(arts):$(vers 1):$(idx Journal)" 1:2:1
check "adopt: the journal opens again" 0 bash "$SCRIPT" journal open --repo "$R" --item 7
GH_MOCK_FAIL=issue-edit:1 check "adopt: a validation FAIL loses its index edit" 5 pub validation FAIL comment
g commit -q --allow-empty -m fix
check "adopt: a PASS at a new HEAD adopts and indexes it" 0 pub validation PASS comment
eq "adopt: one validation artifact, two versions, indexed" "$(arts):$(vers 2):$(idx Validation)" 2:2:1
check "adopt: the gate goes on the adopted record" 0 bash "$SCRIPT" gate --repo "$R" --item 7
g reset -q --hard HEAD~1
printf '<!-- samuel:spec -->\nnot mine\n' > "$work/foreign.md"
GH_MOCK_LOGIN=stranger gh issue artifact create 7 -R "$R" --name "samuel spec" --type generic --body-file "$work/foreign.md"
check "adopt: another login's unindexed artifact is never adopted" 5 pub spec draft stop
has "adopt: names it" "$work/err" "not this login's own record"
eq "adopt: the foreign artifact is untouched" "$(vers 3):$(idx Spec)" 1:0
rm -rf "$work/scratch"/*

fresh after
GH_MOCK_FAIL=artifact-create:after check "create fails after writing: classified by readback" 0 pub spec draft comment
eq "after: one artifact, no comment" "$(arts):$(ncomments)" 1:0
fresh uncertain
GH_MOCK_FAIL=artifact-list:2 check "unreadable after create: uncertain, no fallback" 5 pub spec draft comment
has "uncertain stage" "$work/err" "uncertain write"
eq "uncertain: no comment" "$(ncomments)" 0

# --- safe fallback when artifacts are unavailable -------------------------------
fresh noart
GH_MOCK_NOART=1 check "no artifacts + stop: nothing written" 5 pub spec draft stop
eq "noart stop: nothing" "$(ncomments):$(idx Spec)" 0:0
GH_MOCK_NOART=1 check "no artifacts + comment: fallback" 0 pub spec draft comment
has "fallback: comment surface" "$work/out" "surface=comment"
has "fallback: marked" "$(D)/comments/1.md" "- **Surface**: fallback"
eq "fallback: indexed" "$(idx Spec)" 1
GH_MOCK_NOART=1 check "fallback: read without artifacts" 0 rd spec
has "fallback: verified" "$work/out" "verified=yes status=draft"
check "sticky: the next write stays in comments" 0 pub spec clarified comment
eq "sticky: no artifact, two comments" "$(arts):$(ncomments)" 0:2
has "sticky: index moved to the new comment" "$(D)/body.md" "issuecomment-7002"
fresh lowgh
GH_MOCK_VERSION=2.90.0 check "old gh + stop: exit 7" 7 pub spec draft stop
GH_MOCK_VERSION=2.90.0 check "old gh + comment: fallback" 0 pub spec draft comment
eq "old gh: comment, no artifact" "$(ncomments):$(arts)" 1:0
GH_MOCK_VERSION=2.90.0 check "old gh: validation falls back too" 0 pub validation PASS comment
GH_MOCK_VERSION=2.90.0 check "old gh: the gate accepts an indexed fallback PASS" 0 bash "$SCRIPT" gate --repo "$R" --item 7
fresh lowgh-art
pub validation PASS stop > /dev/null
GH_MOCK_VERSION=2.90.0 check "old gh: an indexed artifact cannot be gated" 7 bash "$SCRIPT" gate --repo "$R" --item 7
has "old gh: gate reason" "$work/out" "reason=gh-low"
GH_MOCK_VERSION=2.90.0 check "old gh: reading the indexed artifact exits 7" 7 rd validation
fresh pending
GH_MOCK_NOART=1 GH_MOCK_FAIL=issue-edit:1 check "fallback posted, index edit fails" 5 pub spec draft comment
check "read refuses a pending fallback" 5 rd spec
GH_MOCK_NOART=1 check "the exact retry indexes the comment" 0 pub spec draft comment
eq "pending: one comment, indexed" "$(ncomments):$(idx Spec)" 1:1

# --- trust, item and shape ------------------------------------------------------
fresh foreign
pub spec draft stop > /dev/null
GH_MOCK_LOGIN=stranger gh issue artifact edit 7 1 -R "$R" --body-file "$(D)/artifacts/1/v1.md"
check "an untrusted editor is read as unverified" 0 rd spec
has "foreign: verified=no" "$work/out" "verified=no"
check "--current refuses it" 4 rd spec --current
EXPECT=$(src_of spec) check "a journal-style expect never writes over it" 8 bash "$SCRIPT" publish --repo "$R" --item 7 --kind spec --status draft "${RUN[@]}" --body-file "$work/body.md" --on-fail stop --expect "$(src_of spec)"
fresh wrongitem
pub spec draft stop > /dev/null
sed 's/^- \*\*Item\*\*: #7$/- **Item**: #70/' "$(D)/artifacts/1/v1.md" > "$work/w.md"; gh issue artifact edit 7 1 -R "$R" --body-file "$work/w.md"
check "an indexed record of another item stops the read" 4 rd spec

# --- journal: private scratch, sync, cross-session handoff ----------------------
fresh journal
JRUN=(--phase implement --agent claude --model claude-opus-5-5 --effort medium)
check "journal open: new" 0 bash "$SCRIPT" journal open --repo "$R" --item 7
has "open: state=new" "$work/out" "JOURNAL state=new"
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
case "$jf" in "$work/scratch/"*) ok "scratch lives outside the checkout" ;; *) bad "scratch path $jf" ;; esac
eq "scratch is private" "$(stat -f %Lp "$(dirname "$jf")" 2>/dev/null || stat -c %a "$(dirname "$jf")")" 700
check "sync with nothing written" 3 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
printf '> **Status**: living\n\n### D-001 · first\n' > "$jf"
GH_MOCK_FAIL=issue-edit:1 check "first sync interrupted at the index" 5 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
check "the same sync again recovers it" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
eq "journal: one artifact, one version" "$(arts):$(vers 1)" 1:1
check "unchanged sync publishes nothing" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
has "unchanged" "$work/out" "state=unchanged"
g commit -q --allow-empty -m step2
printf '\n### D-002 · second\n' >> "$jf"
check "sync after an own commit" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
eq "journal: two versions" "$(vers 1)" 2
# Session A hands off; session B (another checkout) resumes from the Issue alone.
hd=$(bash "$SCRIPT" draft --repo "$R" --item 7 --kind handoff)
printf 'Phase 2 of 3. Next: step 3.\n' > "$hd"
check "handoff: publish with expect none" 0 bash "$SCRIPT" publish --repo "$R" --item 7 --kind handoff --status implement \
  --phase session-handoff --agent claude --model claude-opus-5-5 --effort medium --body-file "$hd" --on-fail stop --expect none
( cd "$work/b" && git fetch -q "$work/a" feat/7-x && git -c advice.detachedHead=false checkout -q FETCH_HEAD )
cd "$work/b"
check "session B reads the handoff" 0 rd handoff --current
has "B: handoff verified" "$work/out" "verified=yes status=implement"
check "session B opens the journal" 0 bash "$SCRIPT" journal open --repo "$R" --item 7
has "B: loaded from the Issue" "$work/out" "JOURNAL state=loaded"
jb=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
[ "$jb" != "$jf" ] && ok "B: its own scratch" || bad "B shares A's scratch"
has "B: the journal body" "$jb" "D-002 · second"
hasnt "B: no header or run block in the working copy" "$jb" "samuel:run"
printf '\n### D-003 · from B\n' >> "$jb"
check "B syncs" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
cd "$work/a"
printf '\n### D-009 · stale A note\n' >> "$jf"
check "A's sync sees the remote change" 8 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
has "REMOTE_CHANGED" "$work/err" "REMOTE_CHANGED"
check "A reopens: notes preserved, B's journal loaded" 8 bash "$SCRIPT" journal open --repo "$R" --item 7
has "A: preserved" "$work/err" "preserved in"
has "A: loaded B's note" "$jf" "D-003 · from B"
ls "$(dirname "$jf")"/unsynced-*.md > /dev/null 2>&1 && ok "A: notes kept on disk" || bad "A: notes lost"
EXPECT=none check "a stale handoff expect conflicts" 8 bash "$SCRIPT" publish --repo "$R" --item 7 --kind handoff --status implement \
  --phase session-handoff --agent claude --model m --effort e --body-file "$work/other.md" --on-fail stop --expect none
check "scratch --clean refuses preserved notes" 8 bash "$SCRIPT" scratch --repo "$R" --item 7 --clean
rm "$(dirname "$jf")"/unsynced-*.md
check "scratch --clean after sync and a matching draft" 0 bash "$SCRIPT" scratch --repo "$R" --item 7 --clean
[ ! -e "$(dirname "$jf")" ] && ok "scratch removed" || bad "scratch still there"

# --- a legacy journal migrates on its first sync --------------------------------
fresh legacy-journal
printf '<!-- samuel:journal -->\n### Journal record · #7 — x\n- **Item**: #7  ·  **Base**: `main @ abc`  ·  **Reviewed SHA**: `%s`  ·  **Status**: living\n\n> **Status**: living\n\n### D-001 · legacy\n\n<!-- samuel:run\nphase: implement\nagent: claude\nmodel: m\neffort: e\nsha: %s\n-->\n' "$HEAD_SHA" "${HEAD_SHA:0:8}" > "$work/lj.md"
seed_comment owner OWNER "$work/lj.md"
rm -rf "$work/scratch"/*
check "legacy journal opens" 0 bash "$SCRIPT" journal open --repo "$R" --item 7
has "legacy journal: loaded from the comment" "$work/out" "surface=legacy"
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
has "legacy journal: body only" "$jf" "D-001 · legacy"
hasnt "legacy journal: header stripped" "$jf" "Journal record"
printf '\n### D-002 · new\n' >> "$jf"
check "legacy journal: first sync migrates" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
eq "legacy journal: an artifact, one comment" "$(arts):$(ncomments)" 1:1
has "legacy journal: living kept" "$(D)/artifacts/1/v1.md" "- **Status**: living"
check "legacy journal: seal" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop --status sealed
check "sealed journal reads" 0 rd journal
has "sealed" "$work/out" "status=sealed"

# --- trust across accounts: the repository owner needs no comment ---------------
fresh owner
R=alice/widget
rm -rf "$work/scratch"/*
JRUN=(--phase implement --agent claude --model claude-opus-5-5 --effort medium)
jo() { bash "$SCRIPT" journal open --repo "$R" --item 7; }
js() { bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop; }
GH_MOCK_LOGIN=alice check "owner: alice opens a journal" 0 jo
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
printf '> **Status**: living\n\n### D-001 · by alice\n' > "$jf"
GH_MOCK_LOGIN=alice check "owner: alice syncs it" 0 js
GH_MOCK_LOGIN=alice check "owner: alice publishes a spec" 0 pub spec draft stop
eq "owner: two artifacts, no comment on the Issue" "$(arts):$(ncomments)" 2:0
check "owner: the bot reads alice's journal as verified" 0 rd journal
has "owner: verified=yes for another login" "$work/out" "author=alice editor=alice verified=yes"
rm -rf "$work/scratch"/*
check "owner: the bot opens the journal from the Issue" 0 jo
has "owner: loaded, not unverified" "$work/out" "JOURNAL state=loaded"
jb=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
has "owner: alice's note in the bot's copy" "$jb" "D-001 · by alice"
check "owner: the bot resumes its own copy" 0 jo
has "owner: resumed" "$work/out" "JOURNAL state=resumed"
printf '\n### D-002 · by bot\n' >> "$jb"
check "owner: the bot syncs over alice's version" 0 js
eq "owner: one journal artifact, two versions" "$(vers 1)" 2
check "owner: the bot edits alice's spec in place" 0 pub spec clarified stop
eq "owner: the spec stays one artifact" "$(arts):$(vers 2)" 2:2
GH_MOCK_CANON=Alice/Widget check "owner: the canonical URL matches case-insensitively" 0 rd spec --current
has "owner: case-insensitive owner" "$work/out" "verified=yes"
GH_MOCK_LOGIN=alice check "residual: a non-owner editor without a comment is unverified for alice" 0 rd journal
has "residual: verified=no" "$work/out" "editor=bot verified=no"
GH_MOCK_CANON=mallory/widget check "owner: a canonical URL of another repository trusts no owner" 0 rd spec
has "owner: redirected repository, verified=no" "$work/out" "author=alice editor=bot verified=no"
GH_MOCK_LOGIN=mallory gh issue artifact edit 7 2 -R "$R" --body-file "$(D)/artifacts/2/v2.md"
check "owner: an unrelated editor stays unverified" 0 rd spec
has "owner: mallory edit, verified=no" "$work/out" "editor=mallory verified=no"
GH_MOCK_LOGIN='alice[bot]' gh issue artifact edit 7 2 -R "$R" --body-file "$(D)/artifacts/2/v2.md"
check "owner: a bot named after the owner stays unverified" 0 rd spec
has "owner: alice[bot] edit, verified=no" "$work/out" "editor=alice[bot] verified=no"
R=acme/widget
check "owner: alice is no owner of acme/widget" 0 rd journal
has "owner: unrelated owner, verified=no" "$work/out" "verified=no"
GH_MOCK_LOGIN=mallory gh issue artifact edit 7 1 -R "$R" --body-file "$(D)/artifacts/1/v1.md"
GH_MOCK_LOGIN=mallory gh issue comment 7 -R "$R" --body-file "$work/other.md" > /dev/null
check "owner: a comment of no association trusts nobody" 0 rd journal
has "owner: mallory commenter, verified=no" "$work/out" "editor=mallory verified=no"

# --- an indexed artifact never moves to comments or to another artifact --------
fresh indexed
pub validation PASS stop > /dev/null
cp "$(D)/body.md" "$work/indexed-body.md"
GH_MOCK_FAIL=artifact-edit check "indexed: every edit fails → exit 5, no fallback" 5 pub validation FAIL comment
has "indexed: the stage" "$work/err" "edit failed"
eq "indexed: no comment, one artifact, one version" "$(ncomments):$(arts):$(vers 1)" 0:1:1
cmp -s "$work/indexed-body.md" "$(D)/body.md" && ok "indexed: index unchanged" || bad "indexed: the body changed"
[ -s "$work/body.md" ] && ok "indexed: the draft is kept" || bad "indexed: draft lost"
check "indexed: the earlier PASS is still the source" 0 rd validation
has "indexed: PASS kept" "$work/out" "surface=artifact ref=1"
GH_MOCK_FAIL=artifact-edit:1 check "indexed: a failed edit that left the source unchanged exits 5" 5 pub validation FAIL comment
has "indexed: names the unchanged source" "$work/err" "still holds its earlier version"
eq "indexed: nothing written by the failed edit" "$(ncomments):$(arts):$(vers 1)" 0:1:1
check "indexed: the caller's rerun writes it" 0 pub validation FAIL comment
eq "indexed: one new version, no comment" "$(ncomments):$(arts):$(vers 1)" 0:1:2
cp "$GH_MOCK_STATE/calls.log" "$work/calls.before"
GH_MOCK_FAIL=artifact-edit:1,artifact-view:2 check "indexed: an unreadable readback after a failed edit exits 5" 5 pub validation PASS comment
has "indexed: uncertain stage" "$work/err" "uncertain write"
tail -n +$(( $(wc -l < "$work/calls.before") + 1 )) "$GH_MOCK_STATE/calls.log" > "$work/calls.delta"
eq "indexed: one edit attempt, no retry, nothing written" "$(grep -c 'artifact edit' "$work/calls.delta" 2>/dev/null || true):$(vers 1)" 1:2
GH_MOCK_FAIL=artifact-edit:1:after check "indexed: an edit that reports failure after writing reads back exact" 0 pub validation PASS comment
eq "indexed: exactly one more version" "$(ncomments):$(arts):$(vers 1)" 0:1:3
GH_MOCK_FAIL=artifact-list check "indexed: listing fails, the indexed artifact is still edited" 0 pub validation FAIL comment
eq "indexed: no comment after a list failure" "$(ncomments):$(arts):$(vers 1)" 0:1:4
GH_MOCK_LOGIN=stranger gh issue artifact edit 7 1 -R "$R" --body-file "$(D)/artifacts/1/v4.md"
cp "$(D)/body.md" "$work/indexed-body.md"
check "indexed: an unverifiable source stops the write" 8 pub validation PASS comment
has "indexed: names the editor" "$work/err" "editor=stranger"
eq "indexed: no alternative artifact, no comment" "$(ncomments):$(arts):$(vers 1)" 0:1:5
cmp -s "$work/indexed-body.md" "$(D)/body.md" && ok "indexed: index unchanged after the refusal" || bad "indexed: the body changed"

# --- a concurrent edit is never overwritten -------------------------------------
race() { # kind status
  fresh "race-$1"; rm -f "$GH_MOCK_STATE/raced"
  echo Original > "$work/race.md"
  BODY_FILE="$work/race.md" pub "$1" "$2" stop > /dev/null
  echo Local > "$work/race.md"; cp "$work/race.md" "$work/race.keep"
  GH_MOCK_RACE=${3:-bot} BODY_FILE="$work/race.md" check "race $1: a concurrent version lands as the edit fails → conflict" 8 pub "$1" "$2" stop
  has "race $1: names the conflict" "$work/err" "changed during this edit"
  eq "race $1: two versions only" "$(vers 1)" 2
  has "race $1: the concurrent version stays latest" "$(D)/artifacts/1/v2.md" "Concurrent"
  hasnt "race $1: the local body was never written" "$(D)/artifacts/1/v2.md" "Local"
  cmp -s "$work/race.md" "$work/race.keep" && ok "race $1: the draft is intact" || bad "race $1: draft changed"
}
race journal living
race handoff implement
race spec draft
race validation PASS stranger
check "race validation: an untrusted concurrent editor reads unverified" 0 rd validation
has "race validation: verified=no" "$work/out" "editor=stranger verified=no"

fresh create-fail
GH_MOCK_FAIL=artifact-create:1 check "first publish: create fails while artifacts list → exit 5, no fallback" 5 pub spec draft comment
eq "first publish: nothing written" "$(arts):$(ncomments):$(idx Spec)" 0:0:0
has "first publish: a transient failure asks for the same publish again" "$work/err" "publish the same record again"
check "first publish: the same publish again creates and indexes it" 0 pub spec draft comment
eq "first publish: one artifact, indexed" "$(arts):$(ncomments):$(idx Spec)" 1:0:1

# --- a refused create is named as persistent (L2) -------------------------------
fresh deny
cp "$work/body.md" "$work/deny.keep"
GH_MOCK_DENY=create check "denied create: exit 5" 5 pub spec draft comment
has "denied create: named as a rejection" "$work/err" "rejected: GitHub refused"
has "denied create: says to stop retrying" "$work/err" "stop retrying"
hasnt "denied create: never asks for the same publish again" "$work/err" "publish the same record again"
eq "denied create: nothing written, no comment, no index" "$(arts):$(ncomments):$(idx Spec)" 0:0:0
cmp -s "$work/body.md" "$work/deny.keep" && ok "denied create: the draft is kept" || bad "denied create: draft changed"

# --- owner take-over of an artifact a login it cannot trust created (M1) --------
fresh takeover
R=alice/widget
GH_MOCK_LOGIN=ci check "take-over: a CI login creates a PASS validation" 0 pub validation PASS stop
GH_MOCK_LOGIN=alice check "take-over: the owner's gate stops on it" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "take-over: unverified reason" "$work/out" "reason=unverified"
has "take-over: the gate names the remedy" "$work/err" "--take-over"
GH_MOCK_LOGIN=alice check "take-over: a plain publish still refuses it" 8 pub validation FAIL stop
has "take-over: the refusal names the remedy" "$work/err" "--take-over"
cp "$(D)/artifacts/1/v1.md" "$work/ci.v1"
GH_MOCK_LOGIN=alice check "take-over: the owner publishes a new artifact" 0 pub validation FAIL stop --take-over
has "take-over: the new artifact is the record" "$work/out" "surface=artifact ref=2"
has "take-over: announces the old creator, history and no inheritance" "$work/err" "TAKE_OVER kind=validation old=artifact:1 author=ci editor=ci: the old validation record stays as history"
has "take-over: says no verdict is inherited" "$work/err" "no verdict is inherited"
eq "take-over: two artifacts, old one unversioned, one index" "$(arts):$(vers 1):$(vers 2):$(idx Validation)" 2:1:1:1
cmp -s "$work/ci.v1" "$(D)/artifacts/1/v1.md" && ok "take-over: the old artifact is untouched history" || bad "take-over: the old artifact changed"
has "take-over: the index points to the new artifact" "$(D)/body.md" "> **Validation record:** artifact 2 · "
GH_MOCK_LOGIN=alice check "take-over: the CI PASS is not inherited" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "take-over: the gate sees the owner's FAIL" "$work/out" "reason=status"
GH_MOCK_LOGIN=alice check "take-over: read" 0 rd validation
has "take-over: verified owner record" "$work/out" "author=alice editor=alice verified=yes status=FAIL"
GH_MOCK_LOGIN=alice check "take-over: refused once the indexed record is trusted" 2 pub validation PASS stop --take-over
has "take-over: nothing to recover" "$work/err" "nothing to recover"
GH_MOCK_LOGIN=alice check "take-over: refused for identical trusted content" 2 pub validation FAIL stop --take-over --expect "$(GH_MOCK_LOGIN=alice src_of validation)"
GH_MOCK_LOGIN=alice check "take-over: refused for identical trusted content with stale --expect" 2 pub validation FAIL stop --take-over --expect none
eq "take-over: the refusal wrote nothing" "$(arts):$(vers 2)" 2:1
GH_MOCK_LOGIN=alice check "take-over: the next publish edits the new artifact" 0 pub validation PASS stop
eq "take-over: no third artifact" "$(arts):$(vers 2)" 2:2
GH_MOCK_LOGIN=alice check "take-over: a PASS re-earned by the owner passes the gate" 0 bash "$SCRIPT" gate --repo "$R" --item 7
fresh takeover-retry
GH_MOCK_LOGIN=ci pub validation PASS stop > /dev/null
GH_MOCK_LOGIN=alice GH_MOCK_FAIL=issue-edit:1 check "take-over: index edit fails after create" 5 pub validation FAIL stop --take-over
GH_MOCK_LOGIN=alice check "take-over: the same publish again reuses its artifact" 0 pub validation FAIL stop --take-over
eq "take-over: still two artifacts, indexed to the second" "$(arts):$(vers 2):$(grep -c 'artifact 2 · ' "$(D)/body.md")" 2:1:1
GH_MOCK_LOGIN=ci BODY_FILE="$work/other.md" EXPECT=none pub handoff implement stop > /dev/null
hsrc=$(GH_MOCK_LOGIN=alice src_of handoff)
EXPECT=artifact:3:$(printf '0%.0s' {1..64}) GH_MOCK_LOGIN=alice check "take-over: a stale --expect still conflicts" 8 pub handoff implement stop --take-over
eq "take-over: the stale expect wrote nothing" "$(arts)" 3
GH_MOCK_LOGIN=alice EXPECT=$hsrc check "take-over: a handoff with --expect of the untrusted source" 0 pub handoff implement stop --take-over
eq "take-over: a new handoff artifact" "$(arts)" 4
fresh takeover-none
GH_MOCK_LOGIN=alice check "take-over: refused with no indexed record" 2 pub spec draft stop --take-over
eq "take-over: no source, nothing written" "$(arts):$(ncomments)" 0:0
# An autonomous rerun: the run's bot meets a validation an untrusted login created.
GH_MOCK_LOGIN=mallory pub validation PASS stop > /dev/null
check "autonomous take-over: the run's publish hits UNVERIFIED" 8 pub validation FAIL stop
has "autonomous take-over: the exit names the remedy" "$work/err" "CONFLICT: UNVERIFIED"
check "autonomous take-over: the same publish with --take-over" 0 pub validation FAIL stop --take-over
has "autonomous take-over: one announcement line" "$work/err" "TAKE_OVER kind=validation old=artifact:1 author=mallory"
check "autonomous take-over: mallory's PASS is not inherited" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "autonomous take-over: gate sees the run's FAIL" "$work/out" "reason=status"
check "take-over: publish-only flag" 2 bash "$SCRIPT" read --repo "$R" --item 7 --kind spec --take-over
R=acme/widget

# --- an unpublished newer validation blocks an older PASS at the gate (N2) ------
# --- a secondary rate limit is transient, not a rejection (L3) -----------------
fresh ratelimit
GH_MOCK_DENY=ratelimit check "rate limit: exit 5" 5 pub spec draft comment
has "rate limit: asks for the same publish again" "$work/err" "publish the same record again"
hasnt "rate limit: not called a rejection" "$work/err" "rejected"

# --- an untrusted journal and validation from a CI login (I1) -------------------
fresh ci-journal
R=alice/widget
rm -rf "$work/scratch"/*
JRUN=(--phase implement --agent claude --model m --effort e)
GH_MOCK_LOGIN=ci bash "$SCRIPT" journal open --repo "$R" --item 7 > "$work/o" 2>&1
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/o")
printf '> **Status**: sealed\n\n### D-001 · by ci\n' > "$jf"
GH_MOCK_LOGIN=ci bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop --status sealed > /dev/null
GH_MOCK_LOGIN=ci pub validation PASS stop > /dev/null
cp "$(D)/artifacts/1/v1.md" "$work/ci-journal.v1"
rm -rf "$work/scratch"/*
GH_MOCK_LOGIN=alice check "ci journal: the owner's gate stops unverified" 4 bash "$SCRIPT" gate --repo "$R" --item 7
GH_MOCK_LOGIN=alice check "ci journal: journal open stops unverified" 4 bash "$SCRIPT" journal open --repo "$R" --item 7
has "ci journal: names journal open --take-over" "$work/err" "journal open --take-over"
GH_MOCK_LOGIN=alice check "ci journal: journal open --take-over loads it" 0 bash "$SCRIPT" journal open --repo "$R" --item 7 --take-over
has "ci journal: one announcement line" "$work/err" "TAKE_OVER kind=journal old=artifact:1 author=ci editor=ci"
has "ci journal: no seal inherited" "$work/err" "no seal is inherited"
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
has "ci journal: ci's notes are the working copy" "$jf" "D-001 · by ci"
GH_MOCK_LOGIN=alice check "ci journal: the unchanged copy still syncs as a take-over" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
eq "ci journal: a new journal artifact, the old one untouched" "$(arts):$(vers 1):$(vers 3)" 3:1:1
cmp -s "$work/ci-journal.v1" "$(D)/artifacts/1/v1.md" && ok "ci journal: old journal byte-identical" || bad "ci journal: old journal changed"
has "ci journal: index on the new journal" "$(D)/body.md" "> **Journal record:** artifact 3 · "
GH_MOCK_LOGIN=alice check "ci journal: read" 0 rd journal
has "ci journal: verified, living" "$work/out" "author=alice editor=alice verified=yes status=living"
GH_MOCK_LOGIN=alice check "ci journal: validate Step 0 now opens it" 0 bash "$SCRIPT" journal open --repo "$R" --item 7
GH_MOCK_LOGIN=alice check "ci journal: take-over refused once trusted" 2 bash "$SCRIPT" journal open --repo "$R" --item 7 --take-over
has "ci journal: nothing to recover" "$work/err" "nothing to recover"
GH_MOCK_LOGIN=alice check "ci journal: the validation take-over follows" 0 pub validation FAIL stop --take-over
GH_MOCK_LOGIN=alice check "ci journal: the gate sees the owner's FAIL" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "ci journal: status reason" "$work/out" "reason=status"
check "journal sync rejects --take-over" 2 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop --take-over
R=acme/widget
rm -rf "$work/scratch"/*

# --- validation publishes with --expect from the run's read (L2) ----------------
fresh expect-validation
BODY_FILE="$work/other.md" pub validation FAIL stop > /dev/null
check "expect: a PASS that expected no record conflicts with a concurrent FAIL" 8 pub validation PASS stop --expect none
check "expect: the FAIL still stands" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "expect: status reason" "$work/out" "reason=status"
check "expect: a PASS with the current source publishes" 0 pub validation PASS stop --expect "$(src_of validation)"

# --- gate stops always print a GATE line; index pending names its cause (nits) ---
fresh nits
pub validation PASS stop > /dev/null
GH_MOCK_FAIL=issue-view check "gate: an unreadable Issue" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: GATE line on an unreadable Issue" "$work/out" "GATE result=stop reason=issue-unreadable"
line=$(grep '^> \*\*Validation record:\*\* ' "$(D)/body.md")
awk -v l="$line" '$0 == "<!-- samuel:plan -->" {print l; print ""} {print}' "$(D)/body.md" > "$work/amb.md"; cp "$work/amb.md" "$(D)/body.md"
check "gate: an ambiguous index" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: GATE line on an ambiguous index" "$work/out" "GATE result=stop reason=index-ambiguous"
fresh lost-index
mkdir -p "$work/wrap"; cat > "$work/wrap/gh" <<'W'
#!/usr/bin/env bash
"$REALGH" "$@"; rc=$?
case "$*" in "issue edit"*) cp "$STALE" "$GH_MOCK_STATE/issues/7/body.md" ;; esac
exit $rc
W
chmod +x "$work/wrap/gh"
REALGH="$work/bin/gh" STALE="$work/body0.md" PATH="$work/wrap:$PATH" check "index pending: a body replaced right after the edit" 5 pub spec draft stop
has "index pending: names the cause" "$work/err" "another edit replaced the Brief"

# --- --expect over an untrusted source names the take-over (R1) -----------------
fresh expect-untrusted
R=alice/widget
GH_MOCK_LOGIN=ci pub validation PASS stop > /dev/null
vsrc=$(GH_MOCK_LOGIN=alice src_of validation)
GH_MOCK_LOGIN=alice check "expect untrusted: validation with --expect exits 8" 8 pub validation FAIL stop --expect "$vsrc"
has "expect untrusted: validation tagged UNVERIFIED" "$work/err" "CONFLICT: UNVERIFIED"
has "expect untrusted: validation names --take-over" "$work/err" "--take-over"
GH_MOCK_LOGIN=alice check "expect untrusted: validation with --expect and --take-over" 0 pub validation FAIL stop --expect "$vsrc" --take-over
GH_MOCK_LOGIN=ci BODY_FILE="$work/other.md" EXPECT=none pub handoff implement stop > /dev/null
hsrc=$(GH_MOCK_LOGIN=alice src_of handoff)
GH_MOCK_LOGIN=alice EXPECT=$hsrc check "expect untrusted: handoff exits 8" 8 pub handoff implement stop
has "expect untrusted: handoff tagged UNVERIFIED" "$work/err" "CONFLICT: UNVERIFIED"
GH_MOCK_LOGIN=alice EXPECT=$hsrc check "expect untrusted: handoff with --take-over" 0 pub handoff implement stop --take-over

# --- a journal take-over that loses its index edit, then changes (R3) -----------
seed_ci_journal() { fresh "$1"; rm -rf "$work/scratch"/*
  GH_MOCK_LOGIN=ci bash "$SCRIPT" journal open --repo "$R" --item 7 > "$work/o" 2>&1
  jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/o")
  printf '> **Status**: living\n\n### D-001 · by ci\n' > "$jf"
  GH_MOCK_LOGIN=ci bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop > /dev/null 2>&1
  rm -rf "$work/scratch"/*; }
JRUN=(--phase implement --agent claude --model m --effort e)
seed_ci_journal takeover-lost
GH_MOCK_LOGIN=alice bash "$SCRIPT" journal open --repo "$R" --item 7 --take-over > "$work/o" 2>/dev/null
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/o")
GH_MOCK_LOGIN=alice GH_MOCK_FAIL=issue-edit:1 check "take-over lost: the first sync loses its index edit" 5 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
printf '\n### D-002 · alice\n' >> "$jf"
GH_MOCK_LOGIN=alice check "take-over lost: the changed sync adopts its own artifact" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
eq "take-over lost: two artifacts, the second has two versions, indexed" "$(arts):$(vers 2):$(grep -c 'Journal record:\*\* artifact 2 · ' "$(D)/body.md")" 2:2:1

# --- a journal that names another item can be taken over (R4) -------------------
seed_ci_journal takeover-wrongitem
sed 's/^- \*\*Item\*\*: #7$/- **Item**: #70/' "$(D)/artifacts/1/v1.md" > "$work/w.md"; GH_MOCK_LOGIN=ci gh issue artifact edit 7 1 -R "$R" --body-file "$work/w.md"
GH_MOCK_LOGIN=alice check "wrong-item journal: plain open stops" 4 bash "$SCRIPT" journal open --repo "$R" --item 7
has "wrong-item journal: names the take-over" "$work/err" "journal open --take-over"
GH_MOCK_LOGIN=alice check "wrong-item journal: open --take-over" 0 bash "$SCRIPT" journal open --repo "$R" --item 7 --take-over
has "wrong-item journal: nothing loaded" "$work/err" "nothing is loaded"
has "wrong-item journal: state new" "$work/out" "JOURNAL state=new"
jf=$(sed -nE 's/^JOURNAL .* path=([^ ]+) .*/\1/p' "$work/out")
hasnt "wrong-item journal: no foreign notes" "$jf" "D-001 · by ci"
printf '> **Status**: living\n\n### D-001 · alice\n' > "$jf"
GH_MOCK_LOGIN=alice check "wrong-item journal: the sync publishes a new journal" 0 bash "$SCRIPT" journal sync --repo "$R" --item 7 "${JRUN[@]}" --on-fail stop
GH_MOCK_LOGIN=alice check "wrong-item journal: read" 0 rd journal
has "wrong-item journal: verified for this item" "$work/out" "author=alice editor=alice verified=yes"
R=acme/widget
rm -rf "$work/scratch"/*

# --- every gate stop on a lookup prints a GATE line (N1) ------------------------
fresh gate-lines
pub validation PASS stop > /dev/null
GH_MOCK_FAIL=artifact-view check "gate: an unreadable indexed artifact" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: GATE line on an unreadable artifact" "$work/out" "GATE result=stop reason=artifact-unreadable"
cp "$(D)/body.md" "$work/gl.md"
sed 's/^> \*\*Validation record:\*\* .*/> **Validation record:** bogus · x/' "$work/gl.md" > "$(D)/body.md"
check "gate: a malformed index line" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: GATE line on a malformed index" "$work/out" "GATE result=stop reason=index-malformed"
grep -v '^> \*\*Validation record:\*\* ' "$work/gl.md" > "$(D)/body.md"
GH_MOCK_FAIL=artifact-list check "gate: artifacts cannot be listed" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "gate: GATE line when artifacts cannot be listed" "$work/out" "GATE result=stop reason=artifacts-unlisted"

fresh n2
rm -rf "$work/scratch"/*
vd=$(bash "$SCRIPT" draft --repo "$R" --item 7 --kind validation)
cp "$work/body.md" "$vd"
BODY_FILE=$vd check "n2: PASS published from its draft" 0 pub validation PASS stop
check "n2: the gate goes while the draft is the published body" 0 bash "$SCRIPT" gate --repo "$R" --item 7
cp "$work/other.md" "$vd"
GH_MOCK_FAIL=artifact-edit BODY_FILE=$vd check "n2: the newer FAIL cannot be published" 5 pub validation FAIL stop
check "n2: the older PASS no longer passes the gate" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "n2: reason" "$work/out" "reason=unpublished-draft"
has "n2: names the draft" "$work/err" "$vd"
BODY_FILE=$vd check "n2: the FAIL publishes" 0 pub validation FAIL stop
check "n2: the gate stops on the FAIL itself" 4 bash "$SCRIPT" gate --repo "$R" --item 7
has "n2: status reason" "$work/out" "reason=status"
rm -rf "$work/scratch"/*

# --- a dropped index line is named with its exact remedy ------------------------
fresh dropped
pub spec draft stop > /dev/null
pub validation PASS stop > /dev/null
line=$(grep '^> \*\*Spec record:\*\* ' "$(D)/body.md")
grep -v '^> \*\*[A-Za-z]* record:\*\* ' "$(D)/body.md" > "$work/nb.md"; cp "$work/nb.md" "$(D)/body.md"
check "dropped: read stops" 5 rd spec
has "dropped: the cause" "$work/err" "index missing"
has "dropped: the exact line to restore" "$work/err" "CANDIDATE $line"
check "dropped: the gate stops" 5 bash "$SCRIPT" gate --repo "$R" --item 7
has "dropped: gate reason" "$work/out" "GATE result=stop reason=index-missing"
awk -v l="$line" '$0 == "<!-- samuel:plan -->" {print l; print ""} {print}' "$work/nb.md" > "$(D)/body.md"
check "dropped: the restored line reads" 0 rd spec
has "dropped: verified again" "$work/out" "surface=artifact ref=1"

# --- a legacy spec keeps the lines next to its header ---------------------------
fresh legacy-spec
printf '<!-- samuel:spec -->\n### Spec record · #7 — x\n- **Item**: #7  ·  **Base**: `main @ abc`  ·  **Reviewed SHA**: `%s`  ·  **Status**: draft\n- **Feature**: slug  ·  **Priority**: P1\n\n## User Scenarios\n' "$HEAD_SHA" > "$work/ls.md"
seed_comment owner OWNER "$work/ls.md"
check "legacy spec: --out" 0 rd spec --out "$work/ls.out"
has "legacy spec: header-adjacent data kept" "$work/ls.out" "- **Feature**: slug"
hasnt "legacy spec: header fields dropped" "$work/ls.out" "**Reviewed SHA**"

# --- the review digest reads the same sources -----------------------------------
fresh digest
pub validation "PASS WITH NOTES" stop > /dev/null
mkdir -p "$GH_MOCK_STATE/issues/8/comments"
printf '<!-- samuel:validation -->\n### Validation record · #8\n- **Item**: #8\n- **Reviewed SHA**: `%s`\n- **Status**: FAIL\n\n### Overall: FAIL\n- **B1** [🔴 Blocker] legacy finding\n' "$HEAD_SHA" > "$work/l8.md"
GH_MOCK_LOGIN=owner GH_MOCK_ASSOC=OWNER gh issue comment 8 -R "$R" --body-file "$work/l8.md" > /dev/null
mkdir -p "$work/consumer/.claude"; printf -- '---\nrepo: acme/widget\n---\n' > "$work/consumer/.claude/samuel.md"
( cd "$work/consumer" && git init -q )
( cd "$work/consumer" && bash "$DIGEST" --evidence ) > "$work/digest" 2> "$work/err" || bad "digest exited non-zero: $(head -3 "$work/err")"
sed -n '/## Process records/,/^## [^P]/p' "$work/digest" > "$work/section"
has "digest: indexed artifact verdict" "$work/section" "### Overall: PASS"
has "digest: legacy comment verdict" "$work/section" "- **B1** [🔴 Blocker] legacy finding"
# Issue 9: a trusted journal beside a validation a stranger edited after it was published.
printf '### Overall: FAIL\n- **B1** [🔴 Blocker] real finding\n' > "$work/v9.md"
bash "$SCRIPT" publish --repo "$R" --item 9 --kind validation --status FAIL "${RUN[@]}" --body-file "$work/v9.md" --on-fail stop \
  --tested "$(git rev-parse HEAD)" --tested-base "$(mbase)" --checks c --evidence e --limits l > /dev/null
printf '> **Status**: living\n\n### V-001 · trusted deviation\n' > "$work/j9.md"
bash "$SCRIPT" publish --repo "$R" --item 9 --kind journal --status living --phase implement --agent claude --model m --effort e \
  --body-file "$work/j9.md" --on-fail stop --expect none > /dev/null
sed 's/^### Overall: FAIL$/### Overall: PASS forged/; /real finding/d' "$GH_MOCK_STATE/issues/9/artifacts/1/v1.md" > "$work/forged.md"
GH_MOCK_LOGIN=stranger gh issue artifact edit 9 1 -R "$R" --body-file "$work/forged.md"
( cd "$work/consumer" && bash "$DIGEST" --evidence ) > "$work/digest" 2> "$work/err" || bad "digest exited non-zero: $(head -3 "$work/err")"
sed -n '/## Process records/,/^## [^P]/p' "$work/digest" > "$work/section"
hasnt "digest: an unverified validation is skipped" "$work/section" "PASS forged"
has "digest: trusted journal beside it is kept" "$work/section" "### V-001 · trusted deviation"
has "digest: older trusted history is kept" "$work/section" "### Overall: PASS"
has "digest: the skip is named" "$work/section" "#9 validation: unverified"
# Issue 10: a trusted legacy validation that names another item (L1).
mkdir -p "$GH_MOCK_STATE/issues/10/comments"
legacy validation 100 "$HEAD_SHA" FAIL > "$work/l10.md"
GH_MOCK_LOGIN=owner GH_MOCK_ASSOC=OWNER gh issue comment 10 -R "$R" --body-file "$work/l10.md" > /dev/null
( cd "$work/consumer" && bash "$DIGEST" --evidence ) > "$work/digest" 2> "$work/err" || bad "digest exited non-zero: $(head -3 "$work/err")"
sed -n '/## Process records/,/^## [^P]/p' "$work/digest" > "$work/section"
has "digest: a wrong-item record is named as such" "$work/section" "#10 validation: wrong item"
hasnt "digest: a wrong-item record is not called unverified" "$work/section" "#10 validation: unverified"
GH_MOCK_FAIL=issue-list bash -c 'cd "$1" && bash "$2" --evidence' _ "$work/consumer" "$DIGEST" > "$work/digest" 2> "$work/err" || true
sed -n '/## Process records/,/^## [^P]/p' "$work/digest" > "$work/section"
hasnt "digest: failed discovery claims no absence" "$work/section" "[none]"
has "digest: failed discovery is reported" "$work/section" "[unknown]"
GH_MOCK_FAIL=artifact-view bash -c 'cd "$1" && bash "$2" --evidence' _ "$work/consumer" "$DIGEST" > "$work/digest" 2> "$work/err" || true
sed -n '/## Process records/,/^## [^P]/p' "$work/digest" > "$work/section"
hasnt "digest: failed reads claim no absence" "$work/section" "[none]"
has "digest: a failed read is reported" "$work/section" "#7 validation: unreadable"

echo
[ "$fails" = 0 ] || { echo "test-record: $fails failure(s)"; exit 1; }
echo "test-record: all checks passed"
