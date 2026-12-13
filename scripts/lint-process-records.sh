#!/usr/bin/env bash
# Guards the process-records contract (plugins/samuel/reference/process-records.md):
#   1. No shipped file sends a process record back into the tree. The paths the
#      old contract committed (feature_dir, docs/features/, validation.md, spec.md,
#      handoff-*.md, unknowns.md, docs/research/) may appear only on a line that
#      cites § Recovery — the one place that reads them from Git history.
#   2. Every kind in the contract's Kinds table is named, by its marker, in each
#      skill the table lists as its writer or reader. A producer and a consumer
#      that disagree on the marker pass every other check and lose the record.
#   3. The § Read selector, extracted from the contract, picks the latest record
#      of a kind written by this account or an associated author, prints its
#      source, ignores a comment that only quotes one or comes from anyone else,
#      and prints nothing when there is none.
#   4. review-md.sh --evidence reads the latest validation and journal records
#      from closed Issues through a stub gh, and never from docs/features/.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

errors = []
contract = Path("plugins/samuel/reference/process-records.md")
text = contract.read_text(encoding="utf-8")

# --- 1. no tracked process documents -------------------------------------------
legacy = re.compile(r"feature_dir|docs/features/|validation\.md|(?<![\w/-])spec\.md|handoff-[*{\[]|unknowns\.md|docs/research/")
scanned = [Path("CLAUDE.md"), Path("README.md")]
for root in ("plugins", "template"):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d != "results"]
        scanned += [Path(dirpath) / f for f in filenames
                    if f.endswith((".md", ".sh", ".yml", ".yaml", ".json", ".txt"))]
for path in sorted(scanned):
    if path.is_symlink():
        continue
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if legacy.search(line) and "§ Recovery" not in line and path != contract:
            errors.append(f"{path}:{number}: rule 1 — process record path outside § Recovery: {line.strip()[:100]}")
# The contract itself may name the old paths only inside its Recovery section.
recovery = re.search(r"^## Recovery\n(.*?)(?=^## )", text, re.S | re.M)
outside = text.replace(recovery.group(0), "") if recovery else text
for number, line in enumerate(outside.splitlines(), 1):
    if legacy.search(line):
        errors.append(f"{contract}: rule 1 — old path outside § Recovery: {line.strip()[:100]}")

# --- 2. every writer and reader names the marker ------------------------------
rows = re.findall(r"^\| (\w+) \| `<!-- samuel:(\w+) -->` \| (.+?) \| (.+?) \|$", text, re.M)
if not rows:
    errors.append(f"{contract}: rule 2 — no Kinds table rows found")
for kind, marker, writers, readers in rows:
    if kind != marker:
        errors.append(f"{contract}: rule 2 — kind {kind} uses marker samuel:{marker}")
    for skill in sorted(set(re.findall(r"(?:/samuel:)?`?/?(?:samuel:)?([a-z][a-z-]+)`?", writers + " " + readers))):
        directory = Path("plugins/samuel/skills") / skill
        if not directory.is_dir():
            continue
        found = any(f"samuel:{marker}" in p.read_text(encoding="utf-8", errors="ignore")
                    for p in directory.rglob("*") if p.is_file())
        if not found:
            errors.append(f"{directory}: rule 2 — listed for {kind} records but never names samuel:{marker}")

# --- 3. the documented selector ------------------------------------------------
jq = shutil.which("jq")
selector = re.search(r"--jq '(\[\.comments\[\][^']*)'", text)
if not jq:
    errors.append("rule 3 — jq not found; the selector cannot be exercised")
elif not selector:
    errors.append(f"{contract}: rule 3 — § Read has no `--jq '[.comments[] …]'` selector")
else:
    program = selector.group(1)
    def pick(comments):
        out = subprocess.run([jq, "-r", program], input=json.dumps({"comments": comments}),
                             capture_output=True, text=True)
        if out.returncode:
            errors.append(f"rule 3 — selector failed: {out.stderr.strip()}")
        return out.stdout
    def record(url, body, who="OWNER", mine=False, kind="validation"):
        return {"url": url, "author": {"login": "bot" if mine else "dev"}, "authorAssociation": who,
                "viewerDidAuthor": mine, "body": f"<!-- samuel:{kind} -->\n" + body}
    got = pick([record("u1", "old"), record("u2", "fake"),
                dict(record("u2b", "fake"), body="> quoted\n<!-- samuel:validation -->\nfake"),
                record("u3", "new", "COLLABORATOR"), record("u4", "forged", "NONE"),
                record("u5", "other kind", kind="journal")])
    if not got.startswith("u3\tdev\tCOLLABORATOR\tfalse\n") or "new" not in got:
        errors.append(f"rule 3 — selector must return the latest associated record with its source (u3), got {got[:50]!r}")
    got = pick([record("u7", "older"), record("u8", "own CI record", "NONE", mine=True)])
    if not got.startswith("u8\tbot\tNONE\ttrue\n"):
        errors.append(f"rule 3 — selector must keep a record this account wrote (u8), got {got[:50]!r}")
    if pick([{"url": "u6", "author": {"login": "dev"}, "authorAssociation": "OWNER", "viewerDidAuthor": False, "body": "no record"}]).strip():
        errors.append("rule 3 — selector must print nothing when no record exists")

# --- 4. review-md.sh reads records, not files ----------------------------------
script = Path("plugins/samuel/skills/create-review-md/scripts/review-md.sh").resolve()
if jq:
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        (tmp / "bin").mkdir()
        (tmp / "repo/.claude").mkdir(parents=True)
        (tmp / "repo/.claude/samuel.md").write_text("---\nrepo: acme/widget\n---\n")
        legacy_dir = tmp / "repo/docs/features/old"
        legacy_dir.mkdir(parents=True)
        (legacy_dir / "validation.md").write_text("### Overall: LEGACY-FILE\n")
        issues = [{"number": 7, "title": "feat: x", "comments": [
            {"url": "c1", "viewerDidAuthor": False, "authorAssociation": "OWNER", "body": "<!-- samuel:validation -->\n### Overall: FAIL\n- **B1** [🔴 Blocker] superseded"},
            {"url": "c2", "viewerDidAuthor": False, "authorAssociation": "OWNER", "body": "<!-- samuel:validation -->\n### Overall: PASS WITH NOTES\n- **I1** [🟡 Important] kept"},
            {"url": "c3", "viewerDidAuthor": False, "authorAssociation": "NONE", "body": "<!-- samuel:validation -->\n### Overall: FORGED"},
            {"url": "c4", "viewerDidAuthor": False, "authorAssociation": "MEMBER", "body": "<!-- samuel:journal -->\n### V-001 · deviated\n### D-001 · not a review signal"}]}]
        (tmp / "issues.json").write_text(json.dumps(issues))
        stub = tmp / "bin/gh"
        stub.write_text(f"""#!/usr/bin/env bash
# Answers `gh issue list … --jq` from a fixture through the real jq; anything else fails.
[ "$1 $2" = "issue list" ] || exit 1
while [ $# -gt 0 ]; do [ "$1" = "--jq" ] && {{ exec {jq} -r "$2" {tmp}/issues.json; }}; shift; done
exit 1
""")
        stub.chmod(0o755)
        subprocess.run(["git", "init", "-q"], cwd=tmp / "repo", check=True)
        env = dict(os.environ, PATH=f"{tmp}/bin:{os.environ['PATH']}")
        out = subprocess.run(["bash", str(script), "--evidence"], cwd=tmp / "repo", env=env,
                             capture_output=True, text=True)
        digest = out.stdout
        section = digest.split("## Process records", 1)[-1].split("\n## ", 1)[0]
        expected = ["### #7 — feat: x", "### Overall: PASS WITH NOTES", "- **I1** [🟡 Important] kept", "### V-001 · deviated"]
        if out.returncode:
            errors.append(f"rule 4 — review-md.sh --evidence exited {out.returncode}: {out.stderr.strip()[:200]}")
        for line in expected:
            if line not in section:
                errors.append(f"rule 4 — process-record digest is missing {line!r}")
        for line in ("superseded", "FORGED", "D-001", "LEGACY-FILE"):
            if line in digest:
                errors.append(f"rule 4 — digest must not carry {line!r}")

if errors:
    print("Process-record contract violations:\n", file=sys.stderr)
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print(f"Process records OK ({len(rows)} kinds, {len(scanned)} files scanned)")
PY
