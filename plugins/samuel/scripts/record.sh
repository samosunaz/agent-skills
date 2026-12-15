#!/usr/bin/env bash
# The one reader and writer of a work item's process records (spec, journal,
# validation, handoff). Contract: plugins/samuel/reference/process-records.md.
#
#   record.sh context
#   record.sh status   --repo O/R --item N
#   record.sh read     --repo O/R --item N --kind K [--current] [--out F]
#   record.sh publish  --repo O/R --item N --kind K --status S --body-file F
#                      --phase P --agent A --model M --effort E [--run-id ID] [--worker W]...
#                      [--checks C] [--evidence E] [--limits L] --on-fail comment|stop
#                      [--expect SOURCE] [validation: --tested SHA --tested-base SHA] [--take-over]
#   record.sh baseline --repo O/R --item N
#   record.sh gate     --repo O/R --item N
#   record.sh draft    --repo O/R --item N --kind spec|validation|handoff
#   record.sh scratch  --repo O/R --item N [--clean]
#   record.sh journal open|sync --repo O/R --item N [open: --rebased] [open: --take-over]
#                      [sync: run flags as publish, --on-fail, [--status S]]
#
# Runs only `gh version`, `gh auth status`, `gh issue view|edit|comment` and
# `gh issue artifact list|view|create|edit`; never `delete`, never `gh api`.
# Git is read-only. Content always travels in a file.
#
# Exit: 0 ok · 2 usage · 3 missing · 4 stale, unverified or wrong item ·
# 5 operation failed (stage on stderr) · 6 comment over 65,536 characters ·
# 7 gh too old for artifacts · 8 conflict: nothing was overwritten.
set -euo pipefail

MIN_GH=2.103.0
LIMIT=65536
TRUSTED='["OWNER","MEMBER","COLLABORATOR"]'
PLAN_MARKER='<!-- samuel:plan -->'
WHO='def who: if type == "object" then (.login // "") elif type == "string" then . else "" end;'

die() { echo "record: $2" >&2; exit "$1"; }

[ $# -ge 1 ] || die 2 "usage: record.sh context | record.sh status|read|publish|baseline|gate|draft|scratch|journal --repo O/R --item N ..."
mode=$1; shift
action=
case "$mode" in
  context) [ "$#" = 0 ] || die 2 "usage: record.sh context" ;;
  status|read|publish|baseline|gate|draft|scratch) ;;
  journal) action=${1-}; shift || true
    case "$action" in open|sync) ;; *) die 2 "journal open | sync" ;; esac ;;
  *) die 2 "unknown mode '$mode'" ;;
esac

set_kind() {
  case "$1" in
    spec) label=Spec; statuses='draft|clarified' ;;
    journal) label=Journal; statuses='living|sealed' ;;
    validation) label=Validation; statuses='PASS|PASS WITH NOTES|FAIL' ;;
    handoff) label=Handoff; statuses='setup|spec|plan|analyze|implement|validate|end' ;;
    *) return 1 ;;
  esac
  kind=$1 name="samuel $1" marker="<!-- samuel:$1 -->" prefix="> **$label record:** "
}
KINDS='spec journal validation handoff'

repo= item= kind= status= body_file= on_fail= out= expect= tested= tested_base=
phase= agent= model= effort= run_id= checks= evidence= limits=
current=0 clean=0 rebased=0 take_over=0 workers=()
while [ $# -gt 0 ]; do
  case "$1" in
    --repo|--item|--kind|--status|--body-file|--on-fail|--out|--expect|--tested|--tested-base|--phase|--agent|--model|--effort|--run-id|--worker|--checks|--evidence|--limits)
      [ $# -ge 2 ] || die 2 "$1 needs a value"
      case "$1" in
        --repo) repo=$2 ;; --item) item=$2 ;; --kind) kind=$2 ;; --status) status=$2 ;;
        --body-file) body_file=$2 ;; --on-fail) on_fail=$2 ;; --out) out=$2 ;; --expect) expect=$2 ;;
        --tested) tested=$2 ;; --tested-base) tested_base=$2 ;; --phase) phase=$2 ;; --agent) agent=$2 ;;
        --model) model=$2 ;; --effort) effort=$2 ;; --run-id) run_id=$2 ;; --worker) workers+=("$2") ;;
        --checks) checks=$2 ;; --evidence) evidence=$2 ;; --limits) limits=$2 ;;
      esac
      shift 2 ;;
    --current) current=1; shift ;;
    --clean) clean=1; shift ;;
    --rebased) rebased=1; shift ;;
    --take-over) take_over=1; shift ;;
    *) die 2 "unknown argument '$1'" ;;
  esac
done

if [ "$mode" = context ]; then
  branch=$(git branch --show-current 2>/dev/null) || die 2 "context requires a Git checkout"
  [[ "$branch" =~ ^[^/]+/([1-9][0-9]*)-([^/]+)$ ]] ||
    die 2 "no item on branch '${branch:-detached HEAD}': expected <prefix>/<N>-<slug>"
  item=${BASH_REMATCH[1]} slug=${BASH_REMATCH[2]}
  root=$(git rev-parse --show-toplevel)
  config="$root/.claude/samuel.md"
  # A linked worktree usually lacks the ignored repo config.
  if [ ! -f "$config" ]; then
    primary=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
    config="$primary/.claude/samuel.md"
  fi
  [ -r "$config" ] || die 2 "missing repo config: $config"
  repo=$(awk '/^repo:/{sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]*(#.*)?$/, ""); print; exit}' "$config")
  constitution=none
  [ ! -f "$root/CONSTITUTION.md" ] || constitution=CONSTITUTION.md
fi

printf '%s' "$repo" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' || die 2 "--repo must be owner/name"
printf '%s' "$item" | grep -Eq '^[1-9][0-9]*$' || die 2 "--item must be an Issue number"
[ "$take_over" = 0 ] || [ "$mode" = publish ] || [ "$mode$action" = journalopen ] || die 2 "--take-over applies to publish and journal open only"
case "$mode" in scratch|journal) kind=journal ;; baseline|gate) kind=validation ;; esac
[ "$mode" = context ] || [ "$mode" = status ] || set_kind "$kind" || die 2 "--kind must be one of: $KINDS"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/samuel-record.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# --- helpers -------------------------------------------------------------------
normalize() { printf '%s' "$(tr -d '\r' < "$1")"; }
same() { [ "$(normalize "$1")" = "$(normalize "$2")" ]; }
onenl() { printf '%s\n' "$(tr -d '\r' < "$1")" > "$1.t"; mv "$1.t" "$1"; }
gherr() { tr '\n' ' ' < "$tmp/err" | cut -c1-400; }
hex40() { printf '%s' "$1" | grep -Eq '^[0-9a-f]{40}$'; }
sha256() { { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi; } | awk '{print $1}'; }
digest() { normalize "$1" | sha256; }

gh_low=0 gh_ver=
preflight() {
  gh_ver=$(gh version 2>"$tmp/err" | awk 'NR==1{print $3}') || die 5 "gh version failed: $(gherr)"
  [ -n "$gh_ver" ] || die 5 "gh version printed no version: $(gherr)"
  gh_low=$(awk -v v="$gh_ver" -v m="$MIN_GH" 'BEGIN{split(v,a,".");split(m,b,".")
    for(i=1;i<=3;i++){if(a[i]+0>b[i]+0){print 0;exit} if(a[i]+0<b[i]+0){print 1;exit}} print 0}')
}
active_login() {
  login=$(gh auth status --active --hostname "${GH_HOST:-github.com}" --json hosts \
    --jq '[.hosts[][]? | .login] | first // empty' 2>"$tmp/err") || die 5 "gh auth status failed: $(gherr)"
}

# The record header is everything before the first blank line. Fields are
# `**Key**: value`, one per `- ` line, or joined by `  ·  ` in older records.
header() { awk '$0 == "" {exit} {sub(/\r$/, ""); print}' "$1"; }
field() { header "$2" | awk -v k="**$1**: " '{ n = split($0, p, "  ·  ")
  for (i = 1; i <= n; i++) { s = p[i]; sub(/^- /, "", s); if (index(s, k) == 1) { print substr(s, length(k) + 1); exit } } }'; }
fcount() { header "$2" | awk -v k="**$1**: " '{ n = split($0, p, "  ·  ")
  for (i = 1; i <= n; i++) { s = p[i]; sub(/^- /, "", s); if (index(s, k) == 1) c++ } } END {print c + 0}'; }
sha_field() { field "$1" "$2" | sed -nE 's/^`([0-9a-f]{40})`$/\1/p'; }
# Splits a body into its content and its trailing samuel:run blocks.
# `content` prints the lines before the trailing group; `blocks` the group.
run_split() { # content|blocks file
  awk -v want="$1" '{ sub(/\r$/, ""); l[++n] = $0 }
    END { g = n + 1; i = n
      while (1) { while (i > 0 && l[i] == "") i--
        if (i < 1 || l[i] != "-->") break
        j = i; while (j > 0 && l[j] != "<!-- samuel:run") j--
        if (j < 1) break
        g = j; i = j - 1 }
      if (want == "content") { e = g - 1; while (e > 0 && l[e] == "") e--; for (k = 1; k <= e; k++) print l[k] }
      else for (k = g; k <= n; k++) if (l[k] != "" || k < n) print l[k] }' "$2"
}
# The body a skill wrote: the record without its header and its run block.
# The header is the marker, the heading and the known `- **Key**:` lines; an older
# record's other lines before the first blank line are body, not header.
body_of() {
  awk 'f {print; next}
    { s = $0; sub(/\r$/, "", s) }
    NR == 1 && s ~ /^<!-- samuel:[a-z]+ -->$/ {next}
    s ~ /^### [A-Za-z]+ record/ {next}
    s ~ /^- \*\*(Item|Base|Reviewed SHA|Status|Checks|Evidence|Limits|Surface)\*\*: / {next}
    s == "" {f=1; next}
    {f=1; print}' "$1" > "$tmp/bo"
  run_split content "$tmp/bo"
}
# A trailing run block with every required field, stamped at the reviewed SHA.
run_ok() { # file revision
  run_split blocks "$1" | awk -v rev="$2" '
    $0 == "<!-- samuel:run" {inb=1; delete f; next}
    inb && $0 == "-->" { inb=0; if (f["phase"] != "" && f["agent"] != "" && f["model"] != "" && f["effort"] != "" \
      && f["sha"] ~ /^[0-9a-f]+$/ && length(f["sha"]) >= 7 && index(rev, f["sha"]) == 1) ok=1; next }
    inb { k = $0; sub(/:.*/, "", k); v = $0; sub(/^[^:]*:[ \t]*/, "", v); f[k] = v }
    END {exit !ok}'
}
merge_base() {
  local b m
  for b in origin/HEAD origin/main origin/master; do
    if m=$(git merge-base HEAD "$b" 2>/dev/null); then echo "$m"; return; fi
  done
  echo unknown
}
# Where a revision stands against this checkout: ok, missing-commit, behind,
# incomplete-history, diverged, inconsistent-base or unknown.
ancestry() { # revision base
  local shallow
  hex40 "$1" && git rev-parse -q --verify HEAD >/dev/null 2>&1 || { echo unknown; return; }
  git cat-file -e "$1^{commit}" 2>/dev/null || { echo missing-commit; return; }
  shallow=$(git rev-parse --is-shallow-repository 2>/dev/null || echo false)
  if ! git merge-base --is-ancestor "$1" HEAD 2>/dev/null; then
    if git merge-base --is-ancestor HEAD "$1" 2>/dev/null; then echo behind
    elif [ "$shallow" = true ]; then echo incomplete-history
    else echo diverged; fi
    return
  fi
  if hex40 "$2"; then
    git cat-file -e "$2^{commit}" 2>/dev/null || { echo incomplete-history; return; }
    git merge-base --is-ancestor "$2" "$1" 2>/dev/null \
      || { if [ "$shallow" = true ]; then echo incomplete-history; else echo inconsistent-base; fi; return; }
  fi
  echo ok
}
tree_n=
tree_state() {
  tree_n=
  git status --porcelain=v1 --untracked-files=all > "$tmp/status" 2>"$tmp/err" || return 1
  tree_n=$(awk 'END {print NR}' "$tmp/status")
}
TREE_ERR="STATUS_FAILED: git status failed, so the tree cannot be called clean"
tested_mismatch() { # head base
  local h
  h=$(git rev-parse -q --verify HEAD 2>/dev/null) || { echo "NO_COMMIT: not a Git checkout with a commit"; return; }
  tree_state || { echo "$TREE_ERR: $(gherr)"; return; }
  [ "$tree_n" = 0 ] || { echo "DIRTY: $tree_n uncommitted path(s)"; return; }
  [ "$h" = "$1" ] || { echo "HEAD_MOVED: HEAD is $h, the checks ran on $1"; return; }
  [ "$(merge_base)" = "$2" ] || echo "BASE_MOVED: the merge-base is $(merge_base), the checks ran on $2"
}

# --- private scratch: outside Git, one directory per repo, item and workspace ---
# Sets sd to the scratch path without creating it; fails when it cannot exist.
scratch_path() {
  local root
  workspace=$(git rev-parse --absolute-git-dir 2>/dev/null) || { why_sd="not a Git checkout"; return 1; }
  root=${SAMUEL_SCRATCH_ROOT:-${HOME:+$HOME/.cache/samuel}}
  case "$root" in /*) ;; *) why_sd="the root '${root:-unset}' is not absolute; set SAMUEL_SCRATCH_ROOT to a private directory"; return 1 ;; esac
  sd="${root%/}/$(printf '%s\n%s\n%s\n' "$repo" "$item" "$workspace" | sha256)"
}
scratch_dir() {
  local phys inside
  scratch_path || die 5 "scratch unavailable: $why_sd"
  ( umask 077; mkdir -p "$sd" ) 2>/dev/null || die 5 "scratch unavailable: cannot create $sd; set SAMUEL_SCRATCH_ROOT"
  { [ ! -L "$sd" ] && [ -O "$sd" ] && chmod 700 "$sd" 2>/dev/null; } || die 5 "scratch unsafe: $sd is a symlink or not yours"
  phys=$(cd "$sd" && pwd -P)
  for inside in "$(git rev-parse --show-toplevel 2>/dev/null || true)" "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"; do
    [ -n "$inside" ] || continue
    case "$phys/" in "$(cd "$inside" && pwd -P)/"*) die 5 "scratch unsafe: $phys is inside the Git checkout; set SAMUEL_SCRATCH_ROOT outside it" ;; esac
  done
  ws=$workspace
}

if [ "$mode" = draft ]; then
  [ "$kind" != journal ] || die 2 "the journal draft is opened with: journal open"
  scratch_dir
  echo "$sd/$kind.md"
  exit 0
fi

# --- baseline: the tree a validation is about to test, before its first check --
if [ "$mode" = baseline ]; then
  h=$(git rev-parse -q --verify HEAD 2>/dev/null) || die 5 "baseline unavailable: not a Git checkout with a commit"
  tree_state || die 5 "baseline unavailable: $TREE_ERR: $(gherr)"
  b=$(merge_base) n=$tree_n
  echo "BASELINE item=#$item head=$h base=$b clean=$([ "$n" = 0 ] && echo yes || echo no)"
  sed -n '1,20s/^/DIRTY /p' "$tmp/status"
  [ "$n" = 0 ] || die 8 "CONFLICT: DIRTY: $n uncommitted path(s); a result on this tree describes no commit. Commit or set them aside, then take the baseline again"
  hex40 "$b" || die 8 "CONFLICT: BASE_UNKNOWN: no origin/HEAD, origin/main or origin/master; fetch the default branch, then take the baseline again"
  exit 0
fi

# --- resolution: the index line names the one source --------------------------
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
# Trusted logins: the active login, the authors of OWNER, MEMBER or COLLABORATOR
# comments on this Issue, and the repository owner. The owner comes from the
# canonical URL GitHub returns for this Issue, only when it names the requested
# repository (case-insensitive); an organization owner matches no actor login.
fetch_issue() {
  local fields=body,comments,url
  [ "$mode" != context ] || fields=$fields,labels,state
  gh issue view "$item" -R "$repo" --json "$fields" > "$tmp/issue.json" 2>"$tmp/err" \
    || idx_stop issue-unreadable "gh issue view failed; a failed lookup is not absence: $(gherr)"
  jq -r .body "$tmp/issue.json" > "$tmp/base.md"
  onenl "$tmp/base.md"
  { printf '%s\n' "${login-}"
    jq -r --argjson t "$TRUSTED" '.comments[] | select(.authorAssociation as $a | $t | index($a)) | .author.login' "$tmp/issue.json"
  } | grep -v '^$' | sort -u > "$tmp/trusted" || true
  canon=$(jq -r '.url // ""' "$tmp/issue.json" | sed -nE "s#^https://[^/]+/([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)/issues/$item\$#\1#p")
  owner=
  [ -z "$canon" ] || [ "$(lc "$canon")" != "$(lc "$repo")" ] || owner=${canon%%/*}
}
trusted() { [ -n "$1" ] && { grep -qxF -- "$1" "$tmp/trusted" || { [ -n "${owner-}" ] && [ "$(lc "$1")" = "$(lc "$owner")" ]; }; }; }
index_line() { awk -v p="$prefix" -v pm="$PLAN_MARKER" '$0 == pm {exit} index($0, p) == 1 {print; exit}' "$1"; }
index_count() { awk -v p="$prefix" -v pm="$PLAN_MARKER" '$0 == pm {exit} index($0, p) == 1 {n++} END {print n + 0}' "$1"; }
COMMENT_TRUST='(.viewerDidAuthor == true or (.authorAssociation as $a | $tr | index($a)))'

# A new-shape record: marker, every field once, both SHAs, a known status, and a
# run block stamped at its Reviewed SHA.
intact() {
  local k
  [ "$(head -1 "$1" | tr -d '\r')" = "$marker" ] || return 1
  for k in Item Base 'Reviewed SHA' Status Checks Evidence Limits; do [ "$(fcount "$k" "$1")" = 1 ] || return 1; done
  [ "$(field Item "$1")" = "#$item" ] && hex40 "$(sha_field Base "$1")" && hex40 "$(sha_field 'Reviewed SHA' "$1")" \
    && printf '%s' "$(field Status "$1")" | grep -Eqx "$statuses" && run_ok "$1" "$(sha_field 'Reviewed SHA' "$1")"
}
set_meta() {
  src_status=$(field Status "$tmp/src.md")
  src_rev=$(sha_field 'Reviewed SHA' "$tmp/src.md")
  src_base=$(sha_field Base "$tmp/src.md")
  src_item=$(field Item "$tmp/src.md")
}
resolve() {
  src_surface=none src_ref= src_url= src_time= src_author= src_editor= src_verified=no src_m=
  src_status= src_rev= src_base= src_item=
  local line word trust_ok=0
  [ "$(index_count "$tmp/base.md")" -le 1 ] || idx_stop index-ambiguous "index ambiguous: more than one '$prefix' line in the Brief of #$item; keep one by hand"
  line=$(index_line "$tmp/base.md")
  [ -n "$line" ] || return 0
  line=${line#"$prefix"}
  word=${line%% *}
  src_url=${line##* }
  case "$word" in
    artifact)
      src_m=$(printf '%s' "$line" | awk '{print $2}')
      printf '%s' "$src_m" | grep -Eq '^[1-9][0-9]*$' || idx_stop index-malformed "index line for $kind on #$item is malformed: $line"
      [ "$gh_low" = 0 ] || { [ "$mode" != gate ] || echo "GATE result=stop reason=gh-low item=#$item"; die 7 "gh $gh_ver is older than $MIN_GH and the $kind record of #$item is an artifact"; }
      gh issue artifact view "$item" "$src_m" -R "$repo" --json number,name,body,creator,updatedByActor,url,updatedAt \
        > "$tmp/src.json" 2>"$tmp/err" || idx_stop artifact-unreadable "reading indexed artifact $src_m on #$item failed: $(gherr)"
      jq -r .body "$tmp/src.json" > "$tmp/src.md"
      src_surface=artifact src_ref=$src_m
      src_time=$(jq -r '.updatedAt // ""' "$tmp/src.json")
      src_author=$(jq -r "$WHO .creator | who" "$tmp/src.json")
      src_editor=$(jq -r "$WHO .updatedByActor | who" "$tmp/src.json")
      trusted "$src_author" && trusted "$src_editor" && trust_ok=1
      ;;
    comment)
      jq --arg u "$src_url" '[.comments[] | select(.url == $u)] | first // empty' "$tmp/issue.json" > "$tmp/src.json"
      [ -s "$tmp/src.json" ] || die 5 "indexed comment $src_url is not on #$item"
      jq -r .body "$tmp/src.json" > "$tmp/src.md"
      src_surface=comment src_ref=${src_url##*#issuecomment-}
      src_time=$(jq -r '.createdAt // ""' "$tmp/src.json")
      src_author=$(jq -r '.author.login // ""' "$tmp/src.json") src_editor=$src_author
      jq -e --argjson tr "$TRUSTED" "$COMMENT_TRUST" "$tmp/src.json" >/dev/null && trust_ok=1
      ;;
    *) idx_stop index-malformed "index line for $kind on #$item is malformed: $line" ;;
  esac
  set_meta
  [ "$trust_ok" = 1 ] && intact "$tmp/src.md" && src_verified=yes
  return 0
}
# Marked comments the script wrote as a fallback (`Surface: fallback`) that no
# index line names and that are newer than the source: a write that stopped
# before its index edit. $1 is an extra jq filter on the author.
pending_fallbacks() {
  jq -c --arg m "$marker" --arg item "- **Item**: #$item" --arg u "${src_url-}" --arg t "${src_time-}" --argjson tr "$TRUSTED" "
    [.comments[] | (.body | gsub(\"\\r\"; \"\")) as \$b
      | select(\$b | startswith(\$m + \"\\n\"))
      | select(\$b | split(\"\\n\\n\")[0] | (contains(\"\\n\" + \$item + \"\\n\") and contains(\"\\n- **Surface**: fallback\")))
      | select($COMMENT_TRUST) | select($1) | select(.url != \$u and .createdAt > \$t)]" "$tmp/issue.json"
}
# Without an index: the newest trusted marked comment an earlier version posted.
# Readable history; it never satisfies the close gate.
legacy_resolve() {
  jq --arg m "$marker" --argjson tr "$TRUSTED" "
    [.comments[] | (.body | gsub(\"\\r\"; \"\")) as \$b
      | select(\$b == \$m or (\$b | startswith(\$m + \"\\n\")))
      | select(\$b | split(\"\\n\\n\")[0] | contains(\"\\n- **Surface**: fallback\") | not)
      | select($COMMENT_TRUST)] | last // empty" "$tmp/issue.json" > "$tmp/src.json"
  [ -s "$tmp/src.json" ] || return 0
  jq -r .body "$tmp/src.json" > "$tmp/src.md"
  src_url=$(jq -r .url "$tmp/src.json")
  src_surface=legacy src_ref=${src_url##*#issuecomment-}
  src_time=$(jq -r '.createdAt // ""' "$tmp/src.json")
  src_author=$(jq -r '.author.login // ""' "$tmp/src.json") src_editor=$src_author
  set_meta
  src_rev=$(field 'Reviewed SHA' "$tmp/src.md" | sed -nE 's/^`([0-9a-f]{40})`.*/\1/p')
  if [ "$src_item" = "#$item" ]; then src_verified=legacy; else src_verified=no; fi
}
identity() { if [ "$src_surface" = none ]; then echo none; else echo "$src_surface:$src_ref:$(digest "$tmp/src.md")"; fi; }
list_named() {
  # Only context resolves several kinds against the same read-only snapshot.
  if [ "$mode" != context ] || [ ! -f "$tmp/all.json" ]; then
    gh issue artifact list "$item" -R "$repo" --json number,name,body,creator,updatedByActor,url,updatedAt \
      > "$tmp/all.json" 2>"$tmp/err" || return 1
  fi
  jq -c --arg n "$name" '[.[] | select(.name == $n)]' "$tmp/all.json" > "$tmp/named.json"
}
# The full read: index, then pending writes, then unindexed artifacts, then
# the legacy comment. Every failed lookup stops; only an empty result is missing.
idx_stop() { [ "$mode" != gate ] || echo "GATE result=stop reason=$1 item=#$item"; die 5 "$2"; }
resolve_all() {
  local pend np cands nc
  resolve
  pend=$(pending_fallbacks true); np=$(jq length <<<"$pend")
  if [ "$src_surface" != none ]; then
    [ "$np" = 0 ] || idx_stop index-pending "index pending: $np fallback $kind comment(s) on #$item are newer than the indexed source $src_url: $(jq -r '[.[].url] | join(" ")' <<<"$pend"). Publish the same record again to index it, or put the right line in the Brief by hand ($prefix""comment · {url})"
    return 0
  fi
  echo '[]' > "$tmp/named.json"
  if [ "$gh_low" = 0 ]; then
    list_named || idx_stop artifacts-unlisted "listing the artifacts of #$item failed; a failed lookup is not absence: $(gherr)"
  elif [ "$np" = 0 ]; then
    echo "record: gh $gh_ver cannot list artifacts; reading the newest marked comment" >&2
  fi
  # No index line, yet this kind was written: a Brief rewrite dropped the line,
  # or a write stopped before its index edit. Name every candidate line.
  cands=$( { jq -r --arg p "$prefix" '.[] | "\($p)artifact \(.number) · \(.url)"' "$tmp/named.json"
             jq -r --arg p "$prefix" '.[] | "\($p)comment · \(.url)"' <<<"$pend"; } )
  nc=$(printf '%s' "$cands" | grep -c . || true)
  [ "$nc" != 0 ] || { legacy_resolve; return 0; }
  printf '%s\n' "$cands" | sed 's/^/CANDIDATE /' >&2
  [ "$nc" != 1 ] || idx_stop index-missing "index missing: the Brief of #$item has no '$prefix' line, yet one $kind record was written (above). If a Brief rewrite dropped it, restore that exact line at the end of the Brief, before $PLAN_MARKER (the Issue's edit history shows it); if a write stopped before indexing, publish the same record again"
  idx_stop index-missing "index missing: the Brief of #$item has no '$prefix' line, yet $nc $kind records were written (above). Restore the line that was indexed before, from the Issue's edit history, at the end of the Brief before $PLAN_MARKER; the script never picks one"
}

# --- context: routing hints only. The close gate still verifies the proof. ----
context_record() {
  set_kind "$1"
  resolve_all
  [ "$src_surface" = none ] || {
    [ "$src_item" = "#$item" ] && grep -Eqx "$statuses" <<<"$src_status"
  } || die 4 "invalid $kind record for #$item"
}

context_phase() {
  local labels journal
  preflight; active_login; fetch_issue
  jq -e '(.body | type) == "string" and (.labels | type) == "array"' "$tmp/issue.json" >/dev/null || return 1
  labels=$(jq -r '.state, .labels[].name' "$tmp/issue.json")
  if grep -Eqx 'CLOSED|pipeline:in-review' <<<"$labels"; then echo end; return; fi
  if grep -qx 'pipeline:blocked' <<<"$labels"; then echo unknown; return; fi

  context_record journal
  journal=$src_status
  context_record validation
  case "$journal:$src_status" in
    living:*|*:FAIL|sealed:) echo implement; return ;;
    *:PASS|*:'PASS WITH NOTES') echo validate; return ;;
  esac

  if grep -Eqx 'pipeline:(ready|planned)' <<<"$labels" ||
    run_split content "$tmp/base.md" | awk -v marker="$PLAN_MARKER" '
      $0 == marker {plan=1; next}
      !plan || /^[[:space:]]*$/ || /^## Executor Plan/ || /^> Self-contained/ || /^_Not planned yet/ || /^spec_required:/ {next}
      {filled=1} END {exit !filled}'; then
    echo plan; return
  fi
  context_record spec
  if [ -n "$src_status" ]; then echo spec; else echo setup; fi
}

if [ "$mode" = context ]; then
  phase=$(context_phase 2>/dev/null) || phase=unknown
  spec_required=false
  if [ -f "$tmp/base.md" ]; then
    spec_required=$(awk '/^[[:space:]]*spec_required:[[:space:]]*(true|false)[[:space:]]*$/ {
      sub(/.*:[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); value=$0
    } END {print value ? value : "false"}' "$tmp/base.md")
  fi
  printf '%s\n' "item=$item" "slug=$slug" "branch=$branch" "repo=$repo" \
    "phase=$phase" "spec_required=$spec_required" "constitution=$constitution"
  exit 0
fi

# --- status: discovery only, verifies nothing ---------------------------------
if [ "$mode" = status ]; then
  preflight; active_login; fetch_issue
  if [ "$gh_low" = 0 ]; then
    gh issue artifact list "$item" -R "$repo" --json number,name > "$tmp/list.json" 2>"$tmp/err" \
      || die 5 "listing the artifacts of #$item failed; a failed lookup is not absence: $(gherr)"
  else echo '[]' > "$tmp/list.json"; fi
  echo "STATUS #$item discovery only: read verifies a source before any use"
  for k in $KINDS; do
    set_kind "$k"
    named=$(jq -r --arg n "$name" '[.[] | select(.name == $n) | .number] | join(",")' "$tmp/list.json")
    line=$(index_line "$tmp/base.md"); line=${line#"$prefix"}
    src_url=${line##* } src_time= st= surface=none ref_= why= src_surface=none
    if [ "$(index_count "$tmp/base.md")" -gt 1 ]; then st=ambiguous why=index-lines
    elif [ -z "$line" ]; then
      st=missing
      [ -z "$named" ] || { st=ambiguous why=unindexed-artifacts; }
      if [ "$st" = missing ]; then
        legacy_resolve
        [ "$src_surface" = none ] || { st=legacy surface=legacy ref_=$src_ref src_url=$src_url; }
        src_time=
      fi
    else
      case "${line%% *}" in
        artifact) ref_=$(printf '%s' "$line" | awk '{print $2}') surface=artifact st=indexed
          [ "$gh_low" = 1 ] || printf ',%s,' "$named" | grep -qF ",$ref_," || st=ambiguous why=indexed-artifact-not-listed ;;
        comment) ref_=${src_url##*#issuecomment-} surface=comment st=fallback
          src_time=$(jq -r --arg u "$src_url" '[.comments[] | select(.url == $u)][0].createdAt // ""' "$tmp/issue.json")
          [ -n "$src_time" ] || st=ambiguous why=indexed-comment-missing ;;
        *) st=ambiguous why=malformed-index ;;
      esac
    fi
    [ "$st" = ambiguous ] || [ "$(jq length <<<"$(pending_fallbacks true)")" = 0 ] || { st=ambiguous why=pending-fallback; }
    echo "SOURCE kind=$k state=$st surface=$surface ref=${ref_:-none} url=${src_url:-none} named=${named:-none}${why:+ reason=$why}"
  done
  exit 0
fi

# --- gate and read -------------------------------------------------------------
gate_stop() { echo "GATE result=stop reason=$1 item=#$item${2:+ $2}"; die "${4:-4}" "$3"; }
gate_tree() { # meta message
  tree_state || gate_stop status-failed "$1" "$TREE_ERR: $(gherr)" 5
  [ "$tree_n" = 0 ] || gate_stop dirty "paths=$tree_n${1:+ $1}" "$tree_n uncommitted path(s): $2"
  [ "$(git rev-parse -q --verify HEAD 2>/dev/null)" = "$head_sha" ] || gate_stop stale-head "$1" "HEAD moved during the gate; run it again"
}
if [ "$mode" = gate ]; then
  head_sha=$(git rev-parse -q --verify HEAD 2>/dev/null) || gate_stop no-commit "" "not a Git checkout with a commit"
  gate_tree "" "a validation describes a commit, not this tree"
fi

if [ "$mode" = read ] || [ "$mode" = gate ]; then
  preflight; active_login; fetch_issue
  if [ "$mode" = gate ] && [ "$gh_low" = 1 ]; then
    resolve
    [ "$src_surface" = comment ] || gate_stop gh-low "" "gh $gh_ver is older than $MIN_GH; the gate cannot rule out an unindexed artifact" 7
  fi
  resolve_all
  if [ "$src_surface" = none ]; then
    [ "$mode" != gate ] || echo "GATE result=stop reason=missing item=#$item"
    die 3 "MISSING: no $kind record on #$item (source=none)"
  fi
  meta="revision=${src_rev:-unknown} base=${src_base:-unknown} status=${src_status:-unknown} source=$(identity) url=$src_url"
  if [ "$src_item" != "#$item" ]; then
    [ "$mode" != gate ] || echo "GATE result=stop reason=wrong-item item=#$item $meta"
    die 4 "WRONG_ITEM: the $kind record names '${src_item:-nothing}', not #$item; it is not this item's record"
  fi
  if [ "$mode" = gate ]; then
    [ "$src_verified" != legacy ] || gate_stop legacy "$meta" "the validation of #$item predates indexed records; run /samuel:validate to publish one"
    [ "$src_verified" = yes ] || gate_stop unverified "$meta" "the validation of #$item has no trusted author and editor, or no valid shape. Validate again and publish with --take-over: a new record replaces it in the index, nothing is inherited"
    # A validation draft in this workspace's scratch that is not the published
    # body is a newer result that never landed (a FAIL whose publish failed).
    if scratch_path && [ -f "$sd/validation.md" ]; then
      body_of "$tmp/src.md" > "$tmp/pub.v"
      same "$tmp/pub.v" "$sd/validation.md" || gate_stop unpublished-draft "$meta" "the validation draft $sd/validation.md is not the published record: a newer result was never published. Publish it, or delete the draft if it was abandoned, then run the gate again"
    fi
    [ "$src_status" = PASS ] || gate_stop status "$meta" "the validation of #$item is $src_status; an autonomous close needs exactly PASS"
    [ "$src_rev" = "$head_sha" ] || gate_stop stale-head "$meta" "STALE: the validation describes $src_rev, HEAD is $head_sha; validate again"
    cur_base=$(merge_base)
    [ "$src_base" = "$cur_base" ] || gate_stop stale-base "$meta" "STALE: the validation has base $src_base, the merge-base is $cur_base; validate again"
    gate_tree "$meta" "the checkout changed during the gate; run it again"
    echo "GATE result=go item=#$item $meta"
    exit 0
  fi
  if [ "$current" = 1 ]; then
    [ "$src_verified" != no ] || die 4 "UNVERIFIED: the $kind record of #$item has no trusted author or no valid shape"
    head_sha=$(git rev-parse HEAD 2>/dev/null) || die 4 "--current needs a Git checkout"
    [ "$src_rev" = "$head_sha" ] || die 4 "STALE: the $kind record describes ${src_rev:-no revision}, HEAD is $head_sha"
    if [ "$kind" = validation ] && [ "$src_verified" = yes ]; then
      cur_base=$(merge_base)
      [ "$src_base" = "$cur_base" ] || die 4 "STALE: the $kind record has base $src_base, the merge-base is $cur_base"
    fi
  fi
  echo "RECORD kind=$kind surface=$src_surface ref=$src_ref url=$src_url revision=${src_rev:-unknown} base=${src_base:-unknown} digest=$(digest "$tmp/src.md") source=$(identity) ancestry=$(ancestry "$src_rev" "$src_base") author=$src_author editor=$src_editor verified=$src_verified status=$src_status"
  if [ -n "$out" ]; then body_of "$tmp/src.md" > "$out"; else echo; cat "$tmp/src.md"; fi
  exit 0
fi

# --- journal scratch -----------------------------------------------------------
if [ "$mode" = scratch ] || [ "$mode" = journal ]; then
  scratch_dir
  head_sha=$(git rev-parse -q --verify HEAD 2>/dev/null) || die 5 "scratch unavailable: the checkout has no commit"
  jf="$sd/journal.md" sf="$sd/synced.md" stf="$sd/state"
  st_head= st_source= st_key=
  key=$(printf '%s %s %s' "$repo" "$item" "$ws")
  load_state() {
    st_head= st_source= st_key= st_take=
    [ -f "$stf" ] || return 0
    st_head=$(awk -F= '$1 == "head" {print $2}' "$stf"); st_source=$(awk -F= '$1 == "source" {print $2}' "$stf")
    st_key=$(awk '/^key=/ {sub(/^key=/, ""); print}' "$stf")
    st_take=$(awk -F= '$1 == "takeover" {print $2}' "$stf")
  }
  load_state
  same_key() { [ "$st_key" = "$key" ]; }
  unsynced() { [ -f "$jf" ] && ! { [ -f "$sf" ] && same "$jf" "$sf"; }; }
  preserved() { find "$sd" -maxdepth 1 -name 'unsynced-*.md' 2>/dev/null | sort; }
  # takeover=1: the working copy was loaded from an untrusted source by
  # journal open --take-over; its next sync publishes with --take-over.
  save_state() { { printf 'key=%s\nhead=%s\nsource=%s\n' "$key" "$1" "$2"; [ -z "${3:-}" ] || printf 'takeover=%s\n' "$3"; } > "$stf.tmp" && mv "$stf.tmp" "$stf"; }
  # The published journal, verified or legacy: sets pub_id and $tmp/pub.md.
  published() {
    preflight; active_login; fetch_issue
    resolve_all
    : > "$tmp/pub.md"; pub_rev= pub_base=
    if [ "$src_surface" != none ]; then
      [ "$src_item" = "#$item" ] || [ "$take_over" = 1 ] || die 4 "WRONG_ITEM: the journal source names '${src_item:-nothing}', not #$item; scratch untouched. Run journal open --take-over to start this item's journal anew; the old record stays as history"
      [ "$src_verified" != no ] || [ "$take_over" = 1 ] || die 4 "UNVERIFIED: the journal of #$item has no trusted author or no valid shape; scratch untouched. Run journal open --take-over: the next sync publishes a new journal record and the old one stays as history"
      # Another item's journal is never loaded: a take-over of it starts empty.
      if [ "$src_item" = "#$item" ]; then body_of "$tmp/src.md" > "$tmp/pub.md"; pub_rev=$src_rev pub_base=$src_base; fi
    fi
    pub_id=$(identity)
  }

  if [ "$mode" = scratch ]; then
    n=$(preserved | grep -c . || true)
    sync=no; [ -f "$stf" ] && ! unsynced && sync=yes
    if [ "$clean" = 0 ]; then
      echo "SCRATCH path=$sd journal=$jf synced=$sync preserved=$n"
      preserved | sed 's/^/PRESERVED /'
      find "$sd" -maxdepth 1 -name '*.md' ! -name journal.md ! -name synced.md ! -name 'unsynced-*' | sort | sed 's/^/DRAFT /'
      exit 0
    fi
    # Each draft goes only when its kind's published body is exactly the draft.
    drafts=()
    for d in spec validation handoff; do
      [ -f "$sd/$d.md" ] || continue
      set +e; "$BASH" "${BASH_SOURCE[0]}" read --repo "$repo" --item "$item" --kind "$d" --out "$tmp/pub.$d" > /dev/null 2>"$tmp/err"; rc=$?; set -e
      [ "$rc" = 0 ] && same "$tmp/pub.$d" "$sd/$d.md" || die 8 "CONFLICT: the $d draft in $sd is not the published $d record (read exit $rc); nothing was removed"
      drafts+=("$sd/$d.md")
    done
    if [ -f "$stf" ] || [ -f "$jf" ]; then
      same_key || die 8 "CONFLICT: $sd holds no journal state of #$item in this workspace; nothing was removed"
      set_kind journal
      published; load_state
      { [ "$pub_id" != none ] && same_key && [ "$st_source" = "$pub_id" ] && ! unsynced; } \
        || die 8 "CONFLICT: the journal in $sd is not synced with the published source (published=$pub_id stored=${st_source:-none}); nothing was removed"
    fi
    other=$(find "$sd" -mindepth 1 -maxdepth 1 ! -name journal.md ! -name synced.md ! -name state ! -name spec.md ! -name validation.md ! -name handoff.md | sed "s|^$sd/||" | tr '\n' ' ')
    [ -z "$other" ] || die 8 "CONFLICT: $sd also holds: $other; nothing was removed"
    rm -f "$jf" "$sf" "$stf" "${drafts[@]+"${drafts[@]}"}"
    rmdir "$sd"
    echo "SCRATCH removed path=$sd"; exit 0
  fi

  if [ "$action" = sync ]; then
    [ -f "$stf" ] || [ -f "$jf" ] || die 3 "NO_JOURNAL: no open journal for #$item in this workspace"
    [ -f "$stf" ] && same_key || die 8 "CONFLICT: the scratch state is missing or names another repo, item or workspace; run journal open"
    if [ ! -s "$jf" ]; then
      [ "$st_source" = none ] || die 8 "CONFLICT: the working copy of the published journal is missing or empty; run journal open. Nothing was written"
      [ -z "$(preserved)" ] || die 8 "CONFLICT: the working copy is empty and unsynced notes are preserved: $(preserved | tr '\n' ' ')reconcile them into $jf, then sync"
      die 3 "NO_JOURNAL: nothing was written or published for #$item in this workspace"
    fi
    # Own commits since open move HEAD forward; anything else is a rewrite.
    git merge-base --is-ancestor "$st_head" "$head_sha" 2>/dev/null \
      || die 8 "CONFLICT: HEAD_MOVED: HEAD $head_sha does not descend from $st_head, where the journal was opened; run journal open. Nothing was written"
    [ "$st_take" != 1 ] || take_over=1
    if [ -z "$status" ]; then
      if [ "$st_source" = none ]; then status=living
      else
        published
        [ "$pub_id" = "$st_source" ] || die 8 "CONFLICT: REMOTE_CHANGED: the journal source of #$item is $pub_id, the working copy was opened on $st_source; run journal open and reconcile. Nothing was written"
        [ "$take_over" = 1 ] || unsynced || { echo "JOURNAL state=unchanged path=$jf head=$head_sha source=$st_source"; exit 0; }
        status=${src_status:-living}
        # A taken-over journal never inherits a seal.
        [ "$take_over" = 0 ] || status=living
        printf '%s' "$status" | grep -Eqx 'living|sealed' || status=living
      fi
    fi
    cp "$jf" "$tmp/snap.md"
    wargs=(); for w in "${workers[@]+"${workers[@]}"}"; do wargs+=(--worker "$w"); done
    set +e
    "$BASH" "${BASH_SOURCE[0]}" publish --repo "$repo" --item "$item" --kind journal --status "$status" \
      --phase "$phase" --agent "$agent" --model "$model" --effort "$effort" ${run_id:+--run-id "$run_id"} "${wargs[@]+"${wargs[@]}"}" \
      ${checks:+--checks "$checks"} ${evidence:+--evidence "$evidence"} ${limits:+--limits "$limits"} \
      --body-file "$tmp/snap.md" --on-fail "$on_fail" --expect "${st_source:-none}" ${st_take:+--take-over} > "$tmp/pub.out"
    rc=$?
    set -e
    cat "$tmp/pub.out"
    [ "$rc" = 0 ] || { echo "record: journal not synced; the working copy stays in $jf" >&2; exit "$rc"; }
    new=$(sed -nE 's/^RECORD .* source=([^ ]+).*/\1/p' "$tmp/pub.out" | tail -1)
    [ -n "$new" ] || die 5 "uncertain write: publish printed no source; run journal open before writing again"
    cp "$tmp/snap.md" "$sf.tmp" && mv "$sf.tmp" "$sf"
    save_state "$head_sha" "$new"
    echo "JOURNAL state=synced path=$jf head=$head_sha source=$new"; exit 0
  fi

  # open: resume on the exact key, else load the published journal after
  # setting aside any unsynced working copy.
  published
  if [ "$take_over" = 1 ]; then
    [ "$src_surface" != none ] && [ "$src_verified" = no ] \
      || die 2 "TAKE_OVER refused: the journal source of #$item is $pub_id (verified=$src_verified), not one this login cannot trust; there is nothing to recover. Run journal open without --take-over"
    if [ "$src_item" = "#$item" ]; then loaded="its body is loaded as the working copy"; else loaded="it names ${src_item:-no item}, so nothing is loaded and the working copy starts empty"; fi
    echo "record: TAKE_OVER kind=journal old=$src_surface:$src_ref author=${src_author:-unknown} editor=${src_editor:-unknown}: $loaded; the next sync publishes it as $login's new record with status living, the old record stays as history, and no seal is inherited" >&2
    rm -f "$stf"
  fi
  anc=$(ancestry "$pub_rev" "$pub_base")
  [ "$pub_id" = none ] || case "$anc" in
    missing-commit) die 8 "CONFLICT: MISSING_COMMIT: the published journal describes $pub_rev, which this checkout lacks; check out the Issue's branch, fetch or pull it, then journal open again. Scratch untouched" ;;
    behind) die 8 "CONFLICT: BEHIND: the published journal describes $pub_rev, ahead of HEAD; bring the branch up to date, then journal open again. Scratch untouched" ;;
    incomplete-history) die 8 "CONFLICT: INCOMPLETE_HISTORY: fetch more history, then journal open again. Scratch untouched" ;;
    diverged|inconsistent-base) [ "$rebased" = 1 ] || die 8 "CONFLICT: the published journal describes $pub_rev, ancestry=$anc: a rebase or commits made elsewhere. Read it, then journal open --rebased once this branch holds its work. Scratch untouched" ;;
  esac
  why=
  [ -f "$stf" ] || why=no-state
  [ -n "$why" ] || same_key || why=key
  [ -n "$why" ] || [ "$st_source" = "$pub_id" ] || why=source
  [ -n "$why" ] || [ -s "$jf" ] || [ "$pub_id" = none ] || why=missing
  [ -n "$why" ] || git merge-base --is-ancestor "$st_head" "$head_sha" 2>/dev/null || why=head
  st=resumed kept=
  [ -n "$why" ] || [ "$pub_id" != none ] || [ -s "$jf" ] || st=new
  if [ -n "$why" ]; then
    if [ -f "$jf" ] && [ "$pub_id" != none ] && same "$jf" "$tmp/pub.md"; then
      if unsynced; then st=reconciled; else st=reloaded; fi
    else
      if unsynced && [ -s "$jf" ]; then
        kept="$sd/unsynced-$(date -u +%Y%m%dT%H%M%SZ)-$$.md"
        mv "$jf" "$kept"
      fi
      st=loaded; [ "$why" = no-state ] || st=reloaded
      rm -f "$jf"
    fi
    if [ "$pub_id" = none ]; then : > "$sf"; else cp "$tmp/pub.md" "$sf"; [ -f "$jf" ] || cp "$tmp/pub.md" "$jf"; fi
    [ -s "$jf" ] || st=new
    save_state "$head_sha" "$pub_id" "${take_over#0}"
  fi
  echo "JOURNAL state=$st path=$jf head=$head_sha source=$pub_id surface=$src_surface status=${src_status:-none} ancestry=$anc${why:+ reason=$why}"
  preserved | sed 's/^/PRESERVED /'
  [ -z "$kept" ] || die 8 "CONFLICT: unsynced notes did not match the published journal ($why); they are preserved in $kept and the published journal is loaded. Reconcile them into $jf, then sync"
  exit 0
fi

# --- publish -------------------------------------------------------------------
[ -n "$status" ] || die 2 "--status is required"
printf '%s' "$status" | grep -Eqx "$statuses" || die 2 "--status for $kind is one of: ${statuses//|/, }"
for v in phase agent model effort; do [ -n "${!v}" ] || die 2 "--$v is required (write 'unknown' for a value the session cannot see)"; done
case "$on_fail" in comment|stop) ;; *) die 2 "--on-fail comment|stop is required: the calling skill decides it" ;; esac
for v in "$phase" "$agent" "$model" "$effort" "$run_id" "$checks" "$evidence" "$limits" "${workers[@]+"${workers[@]}"}"; do
  case "$v" in *$'\n'*|*'-->'*) die 2 "metadata values are one line without '-->'" ;; esac
done
if [ "$kind" = validation ]; then
  [ -n "$checks" ] && [ -n "$evidence" ] && [ -n "$limits" ] || die 2 "--checks, --evidence and --limits are required for validation"
fi
[ -n "$body_file" ] && [ -s "$body_file" ] || die 2 "--body-file must name a non-empty file"
[ -z "$(run_split blocks "$body_file")" ] || die 2 "the body ends with a samuel:run block; the script writes it, remove it from $body_file"
case "$kind" in journal|handoff) [ -n "$expect" ] || die 2 "--expect is required for $kind: the source= of your last read, or none after a MISSING read" ;; esac
[ -z "$expect" ] || [ "$expect" = none ] || printf '%s' "$expect" | grep -Eqx '(artifact|comment|legacy):[0-9]+:[0-9a-f]{64}' \
  || die 2 "--expect is none or surface:ref:digest, as read prints it"
if [ "$kind" = validation ]; then
  hex40 "$tested" && hex40 "$tested_base" || die 2 "--tested and --tested-base are required for validation: head= and base= of its baseline"
else
  [ -z "$tested$tested_base" ] || die 2 "--tested and --tested-base apply to validation only"
fi
still_tested() {
  [ "$kind" = validation ] || return 0
  local why; why=$(tested_mismatch "$tested" "$tested_base")
  case "$why" in STATUS_FAILED*) die 5 "$why; nothing was published, the report stays in $body_file" ;; esac
  [ -z "$why" ] || die 8 "CONFLICT: $why; the result describes another tree and is not published. The report stays in $body_file; validate again"
}
still_tested
rev=$(git rev-parse -q --verify HEAD 2>/dev/null) || die 8 "CONFLICT: NO_COMMIT: no HEAD to stamp as the Reviewed SHA. Nothing was published; the draft stays in $body_file"
base_sha=$(merge_base)
hex40 "$base_sha" || die 8 "CONFLICT: BASE_UNKNOWN: no origin/HEAD, origin/main or origin/master to take the merge-base from. Nothing was published; the draft stays in $body_file"

{ printf '<!-- samuel:run\nphase: %s\nagent: %s\nmodel: %s\neffort: %s\nsha: %s\n' "$phase" "$agent" "$model" "$effort" "${rev:0:8}"
  [ -z "$run_id" ] || printf 'run: %s\n' "$run_id"
  for w in "${workers[@]+"${workers[@]}"}"; do printf 'worker: %s\n' "$w"; done
  printf -- '-->\n'; } > "$tmp/run.md"
build() { # surface-line
  printf '%s\n### %s record · #%s\n' "$marker" "$label" "$item"
  printf -- '- **Item**: #%s\n- **Base**: `%s`\n- **Reviewed SHA**: `%s`\n- **Status**: %s\n- **Checks**: %s\n- **Evidence**: %s\n- **Limits**: %s\n' \
    "$item" "$base_sha" "$rev" "$status" "${checks:-not run}" "${evidence:-none}" "${limits:-none stated}"
  [ -z "$1" ] || printf -- '- **Surface**: %s\n' "$1"
  printf '\n%s\n\n' "$(normalize "$body_file")"
  cat "$tmp/run.md"
}
build "" > "$tmp/record.md"
build fallback > "$tmp/fallback.md"

done_record() { echo "RECORD kind=$kind surface=$1 ref=$2 url=$3 source=$1:$2:$(digest "$4")"; exit 0; }

# The index line goes at the end of the Brief (before the plan marker, else
# before the trailing run blocks). The body's run block of this phase is
# replaced in place, or appended; every other block stays byte-identical.
splice() { # in out line
  awk -v p="$prefix" -v new="$3" -v pm="$PLAN_MARKER" -v ph="phase: $phase" -v rf="$tmp/run.md" '
    { sub(/\r$/, ""); l[++n] = $0 }
    END {
      while ((getline r < rf) > 0) run[++rn] = r
      g = n + 1; i = n
      while (1) { while (i > 0 && l[i] == "") i--
        if (i < 1 || l[i] != "-->") break
        j = i; while (j > 0 && l[j] != "<!-- samuel:run") j--
        if (j < 1) break
        g = j; i = j - 1 }
      mk = g; for (i = 1; i < g; i++) if (l[i] == pm) { mk = i; break }
      k = 0; for (i = 1; i < mk; i++) if (index(l[i], p) != 1) keep[++k] = l[i]
      while (k > 0 && keep[k] == "") k--
      for (i = 1; i <= k; i++) print keep[i]
      if (k > 0 && keep[k] !~ /^> \*\*[A-Za-z]+ record:\*\* (artifact|comment) /) print ""
      print new
      e = g - 1; while (e >= mk && l[e] == "") e--
      if (mk <= e) { print ""; for (i = mk; i <= e; i++) print l[i] }
      print ""
      done = 0
      for (i = g; i <= n; i++) {
        if (l[i] == "<!-- samuel:run" && !done) {
          for (j = i; j <= n && l[j] != "-->"; j++) if (l[j] == ph) hit = 1
          if (hit) { for (q = 1; q <= rn; q++) print run[q]; i = j; done = 1; hit = 0; continue }
        }
        print l[i]
      }
      if (!done) { if (g <= n) print ""; for (q = 1; q <= rn; q++) print run[q] }
    }' "$1" > "$2"
}
write_index() { # line
  [ "$(index_line "$tmp/base.md")" != "$1" ] || [ "$(index_count "$tmp/base.md")" != 1 ] || return 0
  for _ in 1 2 3; do
    splice "$tmp/base.md" "$tmp/new.md" "$1"
    gh issue view "$item" -R "$repo" --json body -q .body > "$tmp/now.md" 2>"$tmp/err" || return 1
    onenl "$tmp/now.md"
    if cmp -s "$tmp/base.md" "$tmp/now.md"; then
      gh issue edit "$item" -R "$repo" --body-file "$tmp/new.md" > /dev/null 2>"$tmp/err" || return 1
      gh issue view "$item" -R "$repo" --json body -q .body > "$tmp/now.md" 2>"$tmp/err" || return 1
      onenl "$tmp/now.md"
      [ "$(index_line "$tmp/now.md")" = "$1" ] && [ "$(index_count "$tmp/now.md")" = 1 ] && return 0
      echo "the Issue body read back after the edit does not hold exactly this index line (another edit replaced the Brief)" > "$tmp/err"
      return 1
    fi
    cp "$tmp/now.md" "$tmp/base.md"
  done
  echo "the body kept changing during three tries" > "$tmp/err"
  return 1
}

# The comment surface: post, classify a failure by reading back, index.
publish_comment() {
  local size before url why
  size=$(wc -c < "$tmp/fallback.md" | tr -d ' ')
  [ "$size" -le "$LIMIT" ] || die 6 "record is $size bytes, over GitHub's $LIMIT-character comment limit; condense the body"
  before=$(jq '.comments | length' "$tmp/issue.json")
  still_tested
  if url=$(gh issue comment "$item" -R "$repo" --body-file "$tmp/fallback.md" 2>"$tmp/err"); then
    url=$(printf '%s\n' "$url" | grep -E "^https://[^ ]+/issues/$item#issuecomment-[0-9]+$" | tail -1 || true)
    [ -n "$url" ] || die 5 "uncertain write: gh did not print the comment URL; run status before publishing again"
  else
    why=$(gherr)
    gh issue view "$item" -R "$repo" --json comments > "$tmp/after.json" 2>"$tmp/err" \
      || die 5 "uncertain write: posting failed ($why) and the comments of #$item cannot be read; run status before publishing again"
    url=$(jq -r --argjson n "$before" --rawfile s "$tmp/fallback.md" \
      '[.comments[$n:][] | select(.viewerDidAuthor == true and ((.body | gsub("\r"; "") | sub("\n+$"; "")) == ($s | sub("\n+$"; ""))))] | last // empty | .url' "$tmp/after.json")
    [ -n "$url" ] || die 5 "pre-write failure: the comment was not posted ($why); the draft stays in $body_file, nothing is published"
  fi
  gh issue view "$item" -R "$repo" --json comments > "$tmp/after.json" 2>"$tmp/err" \
    || die 5 "uncertain write: readback of $url failed; run status before publishing again"
  jq -r --arg u "$url" '[.comments[] | select(.url == $u)][0].body // empty' "$tmp/after.json" > "$tmp/back.md"
  same "$tmp/fallback.md" "$tmp/back.md" || die 5 "uncertain write: readback of $url differs from what was sent"
  write_index "${prefix}comment · $url" || die 5 "comment published at $url, index pending: $(gherr); publish the same record again to index it"
  done_record comment "${url##*#issuecomment-}" "$url" "$tmp/fallback.md"
}
prewrite_failed() { # message
  if [ "$on_fail" = comment ]; then
    echo "record: $1; falling back to a comment" >&2
    publish_comment
  fi
  die 5 "pre-write failure: $1; nothing was written, the draft stays in $body_file"
}

preflight
[ "$gh_low" = 0 ] || [ "$on_fail" = comment ] || die 7 "gh $gh_ver is older than $MIN_GH, which issue artifacts need"
active_login
[ -n "$login" ] || die 5 "gh auth status reported no active login; nothing was written"
fetch_issue
resolve
[ "$src_surface" != none ] || legacy_resolve

# Take-over recovers only an indexed artifact this login cannot trust.
art_trusted() { trusted "$src_author" && trusted "$src_editor" \
  && [ "$(head -1 "$tmp/src.md" | tr -d '\r')" = "$marker" ] && [ "$src_item" = "#$item" ]; }
# An untrusted indexed comment is replaced by a new comment on the sticky path below.
if [ "$take_over" = 1 ] && ! { [ "$src_surface" = artifact ] && ! art_trusted; } \
    && ! { [ "$src_surface" = comment ] && [ "$src_verified" = no ]; }; then
  die 2 "TAKE_OVER refused: the $kind source of #$item is $(identity) (author=${src_author:-none} verified=$src_verified), not an indexed artifact this login cannot trust; there is nothing to recover. Nothing was written; publish without --take-over"
fi

# Optimistic conflict check against the source the writer last read.
if [ -n "$expect" ]; then
  [ "$src_surface" = none ] || [ "$src_verified" != no ] || { [ "$take_over" = 1 ] && [ "$src_surface" != legacy ]; } \
    || die 8 "CONFLICT: UNVERIFIED: the $kind source of #$item ($(identity), author=${src_author:-unknown} editor=${src_editor:-unknown}) has an author or last editor this login cannot trust, or is not this item's record; nothing was written, the index is unchanged and the draft stays in $body_file. Publish the same record with the same --expect and --take-over to start a new $kind record and move the index there; the old one stays as history and no verdict is inherited"
  if [ "$(identity)" != "$expect" ]; then
    if [ "$src_verified" = yes ]; then
      [ "$src_surface" != artifact ] || ! same "$tmp/src.md" "$tmp/record.md" || done_record artifact "$src_ref" "$src_url" "$tmp/src.md"
      [ "$src_surface" != comment ] || ! same "$tmp/src.md" "$tmp/fallback.md" || done_record comment "$src_ref" "$src_url" "$tmp/src.md"
    fi
    die 8 "CONFLICT: the $kind source of #$item is $(identity), the writer expected $expect; nothing was written, the draft stays in $body_file. Read the current source and reconcile"
  fi
fi

# A fallback comment of this login that stopped before its index edit: index it.
[ "$src_surface" != legacy ] || src_url= src_time=
pend=$(pending_fallbacks '.viewerDidAuthor == true')
if [ "$(jq length <<<"$pend")" != 0 ]; then
  jq -r 'last | .body' <<<"$pend" > "$tmp/cand.md"
  cand_url=$(jq -r 'last | .url' <<<"$pend")
  if [ "$(jq length <<<"$pend")" = 1 ] && same "$tmp/cand.md" "$tmp/fallback.md"; then
    write_index "${prefix}comment · $cand_url" || die 5 "comment published at $cand_url, index pending: $(gherr); publish the same record again to index it"
    done_record comment "${cand_url##*#issuecomment-}" "$cand_url" "$tmp/cand.md"
  fi
  die 5 "ambiguous pending fallback: $cand_url is an unindexed $kind comment that is not this exact record; index the right one by hand ($prefix""comment · {url})"
fi

# An identical record already indexed is a retry: no second version.
if [ "$src_verified" = yes ]; then
  [ "$src_surface" != artifact ] || ! same "$tmp/src.md" "$tmp/record.md" || done_record artifact "$src_ref" "$src_url" "$tmp/src.md"
  [ "$src_surface" != comment ] || ! same "$tmp/src.md" "$tmp/fallback.md" || done_record comment "$src_ref" "$src_url" "$tmp/src.md"
fi

# Sticky fallback: an indexed comment keeps the record in comments; so does a gh
# without artifacts.
[ "$gh_low" = 0 ] || publish_comment
[ "$src_surface" != comment ] || publish_comment

# An indexed artifact keeps every version: it is edited or nothing is written.
# It never moves to a comment. Only --take-over replaces it, and only when this
# login cannot trust it: a new artifact from this record alone, the index moved
# to it, the old one left untouched as history.
target= act=
if [ "$src_surface" = artifact ] && art_trusted; then
  target=$src_m act=edit
elif [ "$src_surface" = artifact ]; then
  [ "$take_over" = 1 ] || die 8 "CONFLICT: UNVERIFIED: indexed artifact $src_m on #$item (author=${src_author:-unknown} editor=${src_editor:-unknown}) has an author or last editor this login cannot trust, or is not this item's record; nothing was written, the index is unchanged and the draft stays in $body_file. Editing it cannot change its creator. Publish the same record with --take-over to start a new $kind artifact from it and move the index there; artifact $src_m stays as history and no verdict is inherited"
  list_named || die 5 "pre-write failure: listing the artifacts of #$item failed, which --take-over needs ($(gherr)); nothing was written, the draft stays in $body_file"
  # The rerun of a take-over whose index edit failed adopts its own artifact
  # (created and last edited by this login, marked, for this item): reused when
  # it is exactly this record, else edited to it as a new version.
  jq -c --argjson m "$src_m" --arg me "$login" --arg mk "$marker" --arg it "- **Item**: #$item" "$WHO"'
    [.[] | select(.number != $m and ((.creator | who) == $me) and ((.updatedByActor | who) == $me)
      and ((.body | gsub("\r"; "")) as $b | ($b | startswith($mk + "\n")) and ($b | split("\n\n")[0] | split("\n") | index($it))))] | last // empty' \
    "$tmp/named.json" > "$tmp/own.json"
  act=create
  if [ -s "$tmp/own.json" ]; then
    target=$(jq -r .number "$tmp/own.json"); jq -r .body "$tmp/own.json" > "$tmp/o.md"
    if same "$tmp/o.md" "$tmp/record.md"; then act=reuse; else act=edit; cp "$tmp/o.md" "$tmp/src.md"; fi
  fi
  echo "record: TAKE_OVER kind=$kind old=artifact:$src_m author=${src_author:-unknown} editor=${src_editor:-unknown}: the old $kind record stays as history, the index moves to $login's new artifact, and no verdict is inherited" >&2
else
  # First publication: artifacts that cannot be listed are unsupported here.
  list_named || prewrite_failed "listing the artifacts of #$item failed ($(gherr))"
  others=$(jq -c '.' "$tmp/named.json")
  # An unindexed artifact is adopted only when it is this login's own earlier
  # write for this item (an index edit that failed): reused when it is exactly
  # this record, else edited to it as a new version. Then the index is written.
  case "$(jq length <<<"$others")" in
    0) act=create ;;
    1) jq -r '.[0].body' <<<"$others" > "$tmp/o.md"
       o_m=$(jq -r '.[0].number' <<<"$others") o_url=$(jq -r '.[0].url' <<<"$others")
       [ "$(jq -r "$WHO .[0].creator | who" <<<"$others")" = "$login" ] && [ "$(jq -r "$WHO .[0].updatedByActor | who" <<<"$others")" = "$login" ] \
         && [ "$(head -1 "$tmp/o.md" | tr -d '\r')" = "$marker" ] && [ "$(field Item "$tmp/o.md")" = "#$item" ] \
         || die 5 "unindexed write: artifact $o_m named '$name' on #$item is not indexed and is not this login's own record of this item; nothing was written. Index it by hand ($prefix""artifact $o_m · $o_url) and publish again"
       target=$o_m
       if same "$tmp/o.md" "$tmp/record.md"; then act=reuse
       else act=edit; cp "$tmp/o.md" "$tmp/src.md"; echo "record: adopting this login's unindexed artifact $o_m (an earlier index edit failed): a new version, then the index" >&2; fi ;;
    *) die 5 "ambiguous write: artifacts $(jq -r '[.[].number] | join(", ")' <<<"$others") named '$name' on #$item are not indexed; nothing was written. Index the right one by hand and publish again" ;;
  esac
fi

still_tested
if [ "$act" = create ]; then
  jq -r '[.[].number] | join(" ")' "$tmp/all.json" > "$tmp/before"
  if gh issue artifact create "$item" -R "$repo" --name "$name" --type generic --body-file "$tmp/record.md" > /dev/null 2>"$tmp/err"; then ok=1; else ok=0; why=$(gherr); fi
  gh issue artifact list "$item" -R "$repo" --json number,name,body,creator,url > "$tmp/after.json" 2>"$tmp/err" \
    || die 5 "uncertain write: the artifacts of #$item cannot be listed after create; run status before publishing again: $(gherr)"
  target=$(jq -r --arg n "$name" --arg me "$login" --rawfile s "$tmp/record.md" --arg before " $(cat "$tmp/before") " "$WHO"'
    [.[] | .number as $num | select(.name == $n and ((.creator | who) == $me) and ($before | contains(" \($num) ") | not)
      and ((.body | gsub("\r"; "") | sub("\n+$"; "")) == ($s | sub("\n+$"; ""))))] | last // empty | .number' "$tmp/after.json")
  if [ -z "$target" ]; then
    [ "$ok" = 0 ] || die 5 "uncertain write: create succeeded but no new '$name' artifact with this content is listed on #$item"
    # A refusal of the login is persistent, and nothing landed: say so, never ask
    # for a retry. A rate limit (GitHub answers some with 403) is transient.
    if ! printf '%s' "$why" | grep -Eiq 'rate limit|abuse' \
      && printf '%s' "$why" | grep -Eiq 'HTTP 40[13]|forbidden|not accessible|permission|must have [a-z ]*access|unauthori[sz]ed'; then
      die 5 "rejected: GitHub refused to create artifact '$name' on #$item for $login ($why); nothing was written and no comment was posted. A retry with this login fails the same way: stop retrying. The draft stays in $body_file; publish it from a login that may write artifacts on $repo, or after this one is granted that access"
    fi
    # Artifacts were listable, so the failure may be transient or the artifact not
    # listed yet: no comment fallback. The exact retry reuses it if it landed.
    die 5 "uncertain write: creating artifact '$name' on #$item failed ($why) and no such artifact is listed yet; nothing is reported as published and no comment was posted. The draft stays in $body_file; publish the same record again"
  fi
elif [ "$act" = edit ]; then
  # One attempt. After a failure, one readback classifies it; nothing is retried
  # here, because a version that landed meanwhile would be overwritten. The
  # caller's rerun re-reads the source and keeps its --expect check.
  if ! gh issue artifact edit "$item" "$target" -R "$repo" --body-file "$tmp/record.md" > /dev/null 2>"$tmp/err"; then
    why=$(gherr)
    gh issue artifact view "$item" "$target" -R "$repo" --json body --jq .body > "$tmp/back.md" 2>"$tmp/err" \
      || die 5 "uncertain write: editing artifact $target on #$item failed ($why) and it cannot be read back; nothing is reported as published, the index is unchanged and the draft stays in $body_file. Run status, then read and publish again"
    if ! same "$tmp/record.md" "$tmp/back.md"; then
      same "$tmp/src.md" "$tmp/back.md" \
        || die 8 "CONFLICT: artifact $target on #$item changed during this edit, which failed ($why); nothing was overwritten, the index is unchanged and the draft stays in $body_file. Read the current source and reconcile"
      die 5 "edit failed: editing artifact $target on #$item failed ($why); it still holds its earlier version, the index is unchanged and the draft stays in $body_file. Publish the same record again: the rerun reads the source first"
    fi
  fi
fi

gh issue artifact view "$item" "$target" -R "$repo" --json body,url > "$tmp/back.json" 2>"$tmp/err" \
  || die 5 "uncertain write: readback of artifact $target on #$item failed; nothing is reported as published: $(gherr)"
jq -r .body "$tmp/back.json" > "$tmp/back.md"
same "$tmp/record.md" "$tmp/back.md" || die 5 "uncertain write: readback of artifact $target differs from what was sent"
aurl=$(jq -r .url "$tmp/back.json")
write_index "${prefix}artifact $target · $aurl" \
  || die 5 "artifact $target published, index pending: $(gherr); publish again (this record or a newer one) to index it"
done_record artifact "$target" "$aurl" "$tmp/record.md"
