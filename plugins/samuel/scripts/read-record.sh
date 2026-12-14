#!/usr/bin/env bash
# Print the latest trusted record, preserving its source. Missing is empty.
set -euo pipefail

repo=${1:?expected owner/repo}
item=${2:?expected issue number}
kind=${3:?expected record kind}
[[ $item =~ ^[1-9][0-9]*$ ]] || exit 2
case "$kind" in spec|journal|validation|handoff) ;; *) exit 2 ;; esac

comments=$(gh issue view "$item" -R "$repo" --json comments)
head=
if [ "$kind" = validation ]; then
  head=$(git rev-parse --verify HEAD)
fi

# Select first, then check identity. A newer invalid record supersedes an old PASS.
jq -r --arg kind "$kind" --arg item "#$item" --arg head "$head" '
  ("<!-- samuel:\($kind) -->") as $marker
  | [.comments[]
    | select(.viewerDidAuthor or (.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR")))
    | .body |= gsub("\r\n"; "\n")
    | select(.body == $marker or (.body | startswith($marker + "\n")))]
  | last // empty
  | (.body | split("\n\n")[0] | split("\n")) as $header
  | if [$header[] | select(startswith("- **Item**:")) | split("  ·  ")[0]] != ["- **Item**: \($item)"]
    then error("Missing or mismatched record item")
    elif $kind == "validation" and
      ([$header[] | select(startswith("- **Reviewed SHA**:"))] != ["- **Reviewed SHA**: `\($head)`"])
    then error("Missing or stale validation revision")
    else "\(.url)\t\(.author.login)\t\(.authorAssociation)\t\(.viewerDidAuthor)\n\(.body)"
    end
' <<<"$comments"
