#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re
import sys
from pathlib import Path

# Keep each quoted argument in one token, including --option="value".
tokens = re.compile(rb"""(?:[^\s`|&;()=]*=)?(?:"(?:\\.|[^"\\])*"|'[^']*')|[^\s`|&;()]+|[`|&;()]""")
separator = re.compile(rb"[`|&;()]")
endpoint = re.compile(rb"(?:^|/)(?:comments|reviews)(?:$|[/#?])")


def api_posts_body(args):
    patch = body = False
    endpoint_seen = False
    args = iter(args)
    for arg in args:
        flag, equals, value = arg.partition(b"=")
        if flag == b"-XPATCH":
            patch = True
        elif flag in (b"--method", b"-X", b"-f", b"-F", b"--field", b"--raw-field", b"--input",
                      b"--cache", b"--hostname", b"--header", b"-H", b"--jq", b"-q", b"--template", b"-t", b"--preview", b"-p"):
            if not equals:
                value = next(args, b"")
            value = value.strip(b"\"'")
            if flag in (b"-X", b"--method"):
                patch |= value == b"PATCH"
            elif flag in (b"-f", b"-F", b"--field", b"--raw-field"):
                body |= value.startswith(b"body=")
            elif flag == b"--input":
                body = True
        elif not arg.startswith(b"-") and not endpoint_seen:
            if endpoint.search(arg.strip(b"\"'").split(b"?", 1)[0]):
                return True
            endpoint_seen = True
    return patch and body


def posts_body(words):
    if not words:
        return False
    command, *args = words
    if command == b"api":
        return api_posts_body(args)
    if command not in (b"issue", b"pr") or not args:
        return False
    action, *options = args
    if action in (b"comment", b"create") or (command == b"pr" and action in (b"review", b"edit")):
        return True
    if action == b"edit":
        return any(opt.partition(b"=")[0] in (b"--body", b"--body-file")
                   or opt.startswith((b"-b", b"-F")) for opt in options)
    if action == b"close":
        return any(opt.partition(b"=")[0] == b"--comment" or opt.startswith(b"-c") for opt in options)
    return False


def posting_command(line):
    if b"gh" not in line:
        return False
    words = None
    for token in tokens.findall(line):
        if separator.fullmatch(token) or token == b"gh":
            if words is not None and posts_body(words):
                return True
            words = [] if token == b"gh" else None
        elif words is not None:
            words.append(token)
    return words is not None and posts_body(words)


skills = {
    str(path): path.parent
    for path in Path("plugins/samuel/skills").glob("*/SKILL.md")
    if path.is_file()
}
candidates = set()
covered = set()
for skill, directory in skills.items():
    for path in directory.rglob("*"):
        if not path.is_file() or path.is_symlink():
            continue
        content = path.read_bytes()
        joined_content = re.sub(rb"\\\r?\n", b"", content)
        if any(posting_command(line) for line in joined_content.splitlines()):
            candidates.add(skill)
        if b"samuel:run" in content:
            covered.add(skill)

exclusion_file = Path("plugins/samuel/reference/run-metadata-exclusions.txt")
lines = exclusion_file.read_text(encoding="utf-8").splitlines()
exclusions = set()
errors = []
for index, raw_line in enumerate(lines):
    skill = raw_line.strip()
    if not skill or skill.startswith("#"):
        continue
    location = f"{exclusion_file}:{index + 1}"
    reason = lines[index - 1].strip() if index else ""
    if not reason.startswith("#") or not reason[1:].strip():
        errors.append(f"{location}: missing reason for {skill}")
    if skill in exclusions:
        errors.append(f"{location}: duplicate exclusion for {skill}")
    if skill not in skills:
        errors.append(f"{location}: unknown skill path {skill}")
    exclusions.add(skill)

for skill in sorted(candidates - covered - exclusions):
    errors.append(f"{skill}: missing samuel:run reference or reasoned exclusion")

if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print("Run metadata coverage OK")
PY
