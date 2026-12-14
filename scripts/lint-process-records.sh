#!/usr/bin/env bash
# Check that every listed writer and reader names its record marker, then run
# the record script's behavioral test (fake gh, no network).
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re, sys
from pathlib import Path

errors = []
contract = Path("plugins/samuel/reference/process-records.md")
text = contract.read_text(encoding="utf-8")

# --- every writer and reader names the marker ------------------------------
rows = re.findall(r"^\| (\w+) \| `<!-- samuel:(\w+) -->` \| (.+?) \| (.+?) \|$", text, re.M)
if not rows:
    errors.append(f"{contract}: markers — no Kinds table rows found")
for kind, marker, writers, readers in rows:
    if kind != marker:
        errors.append(f"{contract}: markers — kind {kind} uses marker samuel:{marker}")
    for skill in sorted(set(re.findall(r"(?:/samuel:)?`?/?(?:samuel:)?([a-z][a-z-]+)`?", writers + " " + readers))):
        directory = Path("plugins/samuel/skills") / skill
        if not directory.is_dir():
            continue
        found = any(f"samuel:{marker}" in p.read_text(encoding="utf-8", errors="ignore")
                    for p in directory.rglob("*") if p.is_file())
        if not found:
            errors.append(f"{directory}: markers — listed for {kind} records but never names samuel:{marker}")

if errors:
    print("Process-record contract violations:\n", file=sys.stderr)
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print(f"Process records OK ({len(rows)} kinds)")
PY
bash scripts/test-record.sh > /dev/null || { bash scripts/test-record.sh | grep -v "^ok "; exit 1; }
echo "Record script OK"
