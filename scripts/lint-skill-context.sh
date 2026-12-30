#!/usr/bin/env bash
# Lints the injected context commands (!`...`) of every SKILL.md. Four rules
# (CLAUDE.md § Shell Commands for Runtime Context):
#   1. Statically analyzable — no $( ) / ${ } / ( ): the permission engine
#      rejects substitutions on machines without a matching allowlist, and it
#      never decomposes a subshell, so no allowlist rule can ever match one.
#      Either way the skill crashes before the fallback can run.
#   2. Never exit non-zero — an `|| echo "FALLBACK"` rescue or an
#      echo-terminated compound (the runner treats non-zero as an error).
#   3. Every binary declared in the skill's own allowed-tools.
#   4. Permit Claude's skill-directory substitution only in the canonical
#      context command, with a matching permission for that exact script.
# Also rejects Agy worker examples whose prompt flag would consume another flag.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re, glob, shlex, sys
from pathlib import Path

inj = re.compile(r'!`([^`]+)`')
# Shell builtins never reach the permission engine, so they need no declaration.
BUILTINS = {'echo', 'pwd', 'cd', 'true', 'false', ':'}
errors = []
RESOLVER = 'bash "${CLAUDE_SKILL_DIR}/../../scripts/record.sh" context'
INJECTION = RESOLVER + ' 2>/dev/null || echo "NO_ITEM"'
# template/SKILL.md is the file every new skill is copied from — the exemplar of
# these rules has to sit inside the gate that enforces them.
for path in sorted(glob.glob('plugins/**/SKILL.md', recursive=True) + glob.glob('template/SKILL.md')):
    text = open(path).read()
    # Rule 3 needs the whole file: the declarations live in the frontmatter, the
    # commands anywhere below it. A bare `Bash` token authorizes every command,
    # which leaves nothing to declare.
    at = re.search(r'^allowed-tools:.*$', text, re.M)
    declared = None
    if at and not re.search(r'(?:^|\s)Bash(?:\s|$)', at.group(0)):
        declared = re.findall(r'Bash\(([^)]*)\)', at.group(0))
    for i, line in enumerate(text.splitlines(), 1):
        for cmd in inj.findall(line):
            c = cmd.strip()
            if 'record.sh' in c or '${CLAUDE_SKILL_DIR}' in c:
                if c != INJECTION or RESOLVER not in (declared or []):
                    errors.append(f'{path}:{i}: rule 4 — use {INJECTION} with Bash({RESOLVER})')
                continue
            # Quoted strings are blanked once and reused by rules 1 and 3: an
            # awk program carries ( ) ; and | inside it, and reading those as
            # shell syntax would misjudge its own body.
            blanked = re.sub(r"'[^']*'|\"[^\"]*\"", "''", c)
            # `pwd`/`date` cannot fail, so rules 1-2 exempt them. Rule 3 still
            # applies: `date` is a binary and the permission engine checks it.
            if not (c in ('pwd', 'date') or c.startswith('date ')):
                if '$(' in c or '${' in c:
                    errors.append(f'{path}:{i}: not statically analyzable ($() or ${{}}): {c[:90]}')
                    continue
                if '(' in blanked:
                    errors.append(f'{path}:{i}: not statically analyzable (subshell ( ) — the permission engine cannot match one): {c[:90]}')
                    continue
                last = c.split(';')[-1].strip()
                if '||' not in c and not last.startswith('echo'):
                    errors.append(f'{path}:{i}: can exit non-zero (no || echo fallback): {c[:90]}')
            if declared is None:
                continue
            # One binary per pipeline segment.
            for seg in re.split(r'&&|\|\||\||;', blanked):
                seg = re.sub(r'^\d*>\S*\s*', '', seg.strip())
                m = re.match(r'[a-z][a-z0-9_.-]*', seg)
                if not m or m.group(0) in BUILTINS:
                    continue
                b = m.group(0)
                # Binary-level match, v1 limitation: a declared `Bash(git log *)`
                # satisfies any git command here, though the permission engine
                # can still deny the subcommand at runtime.
                if not any(d == b or d.startswith(b + ' ') for d in declared):
                    errors.append(f'{path}:{i}: `{b}` not in allowed-tools: {c[:70]}')

# Agy takes the token after a bare prompt flag as the prompt and errors if it is a flag.
for name in ('model-routing.md', 'antigravity-workers.md'):
    path = Path('plugins/samuel/reference') / name
    source = path.read_text()
    joined = re.sub(r'\\\r?\n', lambda m: ' ' * len(m[0]), source)
    for command in re.finditer(r'(?m)(?:^[ \t]*|`|&&[ \t]*)(agy[ \t]+[^`\r\n]+)', joined):
        line = source.count('\n', 0, command.start()) + 1
        try:
            argv = shlex.split(command[1], comments=True)
        except ValueError as exc:
            errors.append(f'{path}:{line}: {exc}')
            continue
        for i, arg in enumerate(argv):
            flag, eq, prompt = arg.partition('=')
            if flag not in ('-p', '--print', '--prompt'):
                continue
            if not eq and i + 1 < len(argv):
                prompt = argv[i + 1]
            if re.fullmatch(r'--?[a-zA-Z][\w-]*(?:=.*)?', prompt):
                errors.append(f'{path}:{line}: agy {flag} consumes {prompt} as the prompt')
            break

if errors:
    print('Invalid skill or worker commands:\n')
    print('\n'.join(errors))
    sys.exit(1)
print('Context commands OK')
PY
