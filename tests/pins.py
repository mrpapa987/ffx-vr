#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Pins for the move to Fahrenheit 1.0.0 (docs/fahrenheit-1.0.md). Run from the repository root:

    python3 tests/pins.py
    FFXVR_RELEASE=1 python3 tests/pins.py      (the release step: a placeholder NAME_TBD left in a doc is a FAIL)

Prints one line per check, PASS or FAIL, and exits 1 if any fails. (The od-sword logic has a compiled test of its own:
tests/odsword/run.sh, g++ on the pure headers.) Phase 1: the build. Phase 2: the player's tools
(install, launch, prerequisites, crash logs) and the docs. Reads files only: no PowerShell, no compiler, no network.
What it cannot do is run the scripts: the PowerShell checks are static (quotes and brackets pair up, no PowerShell 7
only syntax, plain ASCII), and the version policy and the Visual C++ comparison are checked through Python copies of the
two functions against the case tables written next to them in tools/paths.ps1.
"""
import os
import re
import sys

ROOT = os.getcwd()
fails = 0


def read(rel):
    with open(os.path.join(ROOT, rel), encoding='utf-8-sig', errors='replace') as f:
        return f.read()


def line(state, name, detail=''):
    global fails
    if state == 'FAIL':
        fails += 1
    print(f'{state:4}  {name}' + (f': {detail}' if detail else ''))


def check(name, ok, detail=''):
    line('PASS' if ok else 'FAIL', name, detail)


def ps_string(text, var):
    """The value of `$var = '...'` (or a bare number) in a PowerShell file, or None."""
    m = re.search(r'^\s*\$' + re.escape(var) + r"\s*=\s*(?:'([^']*)'|(\d+))", text, re.M)
    return None if m is None else (m.group(1) if m.group(1) is not None else m.group(2))


def hits(rel, patterns):
    """(line number, pattern) for every line of rel that matches one of the patterns."""
    out = []
    for i, ln in enumerate(read(rel).splitlines(), 1):
        for p in patterns:
            if re.search(p, ln):
                out.append((i, p))
    return out


if not os.path.isfile(os.path.join(ROOT, 'tools', 'paths.ps1')):
    sys.exit('Run from the repository root (tools/paths.ps1 not found).')

paths = read('tools/paths.ps1')
csproj = read('src/managed/ffxvr.csproj')
fh_ver = ps_string(paths, 'FfxvrFhVersion')
fh_commit = ps_string(paths, 'FfxvrFhCommit')
fh_sdk = ps_string(paths, 'FfxvrFhSdkVersion')
# Every Fahrenheit release FFX VR was tested on: $FfxvrFhTested = @(@('<version>', '<commit>'), ...) (0.3.0-alpha.1)
m = re.search(r'^\$FfxvrFhTested\s*=\s*@\((.*?)\)\s*$\n(?!\s+@)', paths, re.M | re.S)
fh_tested = re.findall(r"@\('(\d+\.\d+\.\d+)', '([0-9a-f]{40})'\)", m.group(1)) if m else []
net_major = ps_string(paths, 'FfxvrDotnetMajor')
tfm = ps_string(paths, 'FfxvrTfm')

print('Phase 1: the build')

m = re.search(r'<Project\s+Sdk="Fahrenheit\.Sdk/([^"]+)"', csproj)
sdk = m.group(1) if m else None
check('csproj Fahrenheit.Sdk version equals $FfxvrFhSdkVersion (the SDK built against; 1.0.0 while 1.0.x players are supported)',
      sdk is not None and sdk == fh_sdk == '1.0.0', f'csproj {sdk}, paths.ps1 {fh_sdk}')
check('$FfxvrFhTested lists v1.0.0 (4892fc6) and the recommended $FfxvrFhVersion with $FfxvrFhCommit',
      ('1.0.0', '4892fc6cb28402ca23b23b4f81d9cb02cdcc544b') in fh_tested and (fh_ver, fh_commit) in fh_tested and len(fh_tested) == 2,
      f'{fh_tested}; recommended {fh_ver} {fh_commit}')

check('$FfxvrFhCommit is 40 hex characters', bool(fh_commit and re.fullmatch(r'[0-9a-f]{40}', fh_commit)), str(fh_commit))

check('$FfxvrTfm is net<$FfxvrDotnetMajor>.0', bool(net_major and tfm == f'net{net_major}.0'),
      f'{tfm}, major {net_major}')

m = re.search(r'<Version>([^<]+)</Version>', csproj)
ver = m.group(1).strip() if m else None
check('csproj <Version> is SemVer', bool(ver and re.fullmatch(r'\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?', ver)), str(ver))

m1 = re.search(r'constexpr\s+int\s+FFXVR_ABI\s*=\s*(\d+)', read('src/native/ffxvr_native.cpp'))
m2 = re.search(r'const\s+int\s+k_abi\s*=\s*(\d+)', read('src/managed/module.cs'))
a1 = m1.group(1) if m1 else None
a2 = m2.group(1) if m2 else None
check('native FFXVR_ABI equals managed k_abi', a1 is not None and a1 == a2, f'native {a1}, managed {a2}')

build_tooling = ['tools/build-mod.ps1', 'tools/package-release.ps1', 'tools/check-prereqs.ps1', 'tools/paths.ps1',
                 'tools/build-fahrenheit-full.ps1', 'src/managed/ffxvr.csproj']
old = []
for rel in build_tooling:
    old += [f'{rel}:{n}' for n, _ in hits(rel, [r'net10\.0', r'SDK\.10\b'])]
check('build tooling names no net10.0 / SDK.10', not old, ', '.join(old) or 'none')

bm = read('tools/build-mod.ps1')
check('build-mod requires the .NET SDK of $FfxvrDotnetMajor (dotnet --list-sdks)',
      '--list-sdks' in bm and 'Microsoft.DotNet.SDK.$FfxvrDotnetMajor' in bm)
pr = read('tools/package-release.ps1')
check('build-mod and package-release pick the managed output with Get-FfxvrManagedBuilds ($FfxvrTfm)',
      'Get-FfxvrManagedBuilds' in bm and 'Get-FfxvrManagedBuilds' in pr and
      re.search(r"function Get-FfxvrManagedBuilds[\s\S]{0,400}\$FfxvrTfm", paths) is not None)

cast = []
for dp, _, fs in os.walk(os.path.join(ROOT, 'src', 'managed')):
    for fn in fs:
        if not fn.endswith('.cs'):
            continue
        rel = os.path.relpath(os.path.join(dp, fn), ROOT).replace(os.sep, '/')
        for n, ln in enumerate(read(rel).splitlines(), 1):
            code = ln.split('//')[0]
            if 'chr_name' in code and re.search(r'\bchar\s*\*', code):
                cast.append(f'{rel}:{n}')
            if re.search(r'\bactor_name\s*\(\s*\(\s*char\s*\*\s*\)|\*\s*\(\s*char\s*\*\*\s*\)', code):
                cast.append(f'{rel}:{n}')
cast = sorted(set(cast))
check('no chr_name (or actor name pointer) used as char*', not cast, ', '.join(cast) or 'none')
check('actor_name takes byte*', re.search(r'string\s+actor_name\s*\(\s*byte\s*\*', read('src/managed/module.cs')) is not None)

m = re.search(r'\$mgdFiles\s*=\s*@\(([^)]*)\)', pr)
allow = m.group(1) if m else ''
check('package allowlist ships no .nupkg / .snupkg', bool(m) and 'nupkg' not in allow, allow.strip() or 'allowlist not found')
check('package guard fails on a .nupkg / .snupkg in the zip', re.search(r"'\.nupkg',\s*'\.snupkg'\)\s*-contains", pr) is not None)
check('build-mod deploy skips .nupkg / .snupkg', re.search(r"'\.nupkg',\s*'\.snupkg'\)\s*-notcontains", bm) is not None)

hg = read('src/managed/hook_guard.cs') if os.path.isfile(os.path.join(ROOT, 'src/managed/hook_guard.cs')) else ''
check('hook guard: init queue helpers check prologues (diag7, load_diag) and stickrep shares the test',
      'hook_prologue_ok(' in read('src/managed/diag7.cs') and 'hook_prologue_ok(' in read('src/managed/load_diag.cs')
      and 'prologue_matches(' in read('src/managed/stickrep.cs') and 'hook_guard_init_done' in read('src/managed/module.cs')
      and '_hg_missing' in read('src/managed/menu.cs'))
check('hook guard: the after-commit check runs on a timer, not from the overlay',
      re.search(r'new\s+System\.Threading\.Timer\(\s*_\s*=>\s*hook_guard_tick\(\)', hg) is not None
      and 'hook_guard_tick' not in read('src/managed/module.cs'))

# The pinned prologues (hook_guard.cs k_pro_*, each with the target's VA in its comment) against the hook table in
# docs/exe-analysis.md section 26 (its rows: | 0x<VA> name | ... | <hex bytes, "xx" for a relocated address> | ...).
sec = re.search(r'^## 26\..*?(?=^## 27\.)', read('docs/exe-analysis.md'), re.S | re.M)
doc = {}
for row in (sec.group(0).splitlines() if sec else []):
    cells = [c.strip() for c in row.strip().strip('|').split('|')]
    if len(cells) >= 4 and re.match(r'0x[0-9A-F]{6}\b', cells[0]):
        toks = []
        for t in cells[3].split():
            if not re.fullmatch(r'[0-9A-F]{2}', t):
                break
            toks.append(t)
        doc[cells[0].split()[0].upper().replace('0X', '0x')] = ' '.join(toks)
pins = {}
for m in re.finditer(r'byte\[\]\s+(k_pro_\w+)\s*=\s*\{([^}]*)\};\s*//\s*(0x[0-9A-Fa-f]{6})', hg):
    pins[m.group(1)] = (m.group(3).upper().replace('0X', '0x'), ' '.join(f'{int(x, 16):02X}' for x in re.findall(r'0x([0-9A-Fa-f]{2})', m.group(2))))
bad = [f'{k} {va}: {b} vs section 26 {doc.get(va)}' for k, (va, b) in sorted(pins.items()) if doc.get(va) != b]
check('hook guard: the pinned prologues equal docs/exe-analysis.md section 26', len(pins) == 4 and not bad,
      '; '.join(bad) or ', '.join(f'{k} {va} {b}' for k, (va, b) in sorted(pins.items())))

m = re.search(r'return\s*!\(([^;]*)\);\s*//\s*no pin:', hg)
refused = sorted(set(re.findall(r'0x([0-9A-F]{2})', m.group(1)))) if m else None
check('hook guard: a target with no pinned prologue (load_diag) is refused only for a ret (C3 / C2)',
      refused == ['C2', 'C3'] and 'hook_prologue_ok("load diagnostics", name, addr, null)' in read('src/managed/load_diag.cs'),
      f'refused first bytes {refused}')
check('name_is (unused) is gone', re.search(r'\bbool\s+name_is\s*\(', read('src/managed/module.cs')) is None)

# ---------------------------------------------------------------------------------------------------------------------
# Phase 2: install, launch, prerequisites, crash logs, the docs
# ---------------------------------------------------------------------------------------------------------------------
print()
print('Phase 2: the player\'s tools and the docs')

vc_min = ps_string(paths, 'FfxvrVcMin')
zip_name = f'fahrenheit_release_windows_v{fh_ver}.zip'


def glob_rel(folder, suffix):
    return sorted(f'{folder}/{fn}' for fn in os.listdir(os.path.join(ROOT, folder)) if fn.endswith(suffix))


ps_files = glob_rel('tools', '.ps1') + glob_rel('packaging', '.ps1')
cmd_files = glob_rel('packaging', '.cmd') + glob_rel('tools', '.cmd')
# The player's docs and the templates: what a player or tester reads for this release. History is elsewhere and is not
# scanned: CHANGELOG.md's older entries, docs/design-notes.md, docs/exe-analysis.md, docs/fahrenheit-1.0.md (the move's own
# checklist), the research and review folders.
player_docs = ['README.md', 'INSTALL-ALPHA.md', 'packaging/README-zip.md', 'docs/setup.md', 'docs/tester-checklist.md',
               'docs/release.md', 'THIRD-PARTY-NOTICES', '.github/release-template.md'] + glob_rel('.github/ISSUE_TEMPLATE', '.yml')
# tools/build-fahrenheit-full.ps1 (the optional source build of Fahrenheit) is left out of the old-name scan: two of its
# comments say which Fahrenheit its file list was written against.
old_scan = [f for f in ps_files if f != 'tools/build-fahrenheit-full.ps1'] + cmd_files + player_docs

# ---- the PowerShell lexer (static checks only; no PowerShell runs here)
PS_OPEN = {'(': ')', '{': '}', '[': ']'}
PS_CLOSE = {')': '(', '}': '{', ']': '['}


class PsError(Exception):
    pass


def ps_segments(text):
    """PowerShell source as (kind, start, end) spans: 'code', 'comment', 'sq' (single-quoted strings and here-strings)
    and 'dq' (the literal parts of double-quoted strings; a $( ... ) inside one is lexed as code again). Raises PsError
    for a string or comment that is not closed, a string that runs over more than 3 lines (a missing quote), or
    brackets that do not pair up."""
    segs = []
    n = len(text)
    stack = []

    def line_of(pos):
        return text.count('\n', 0, pos) + 1

    def code(i, in_sub):
        depth0 = len(stack)
        start = i
        while i < n:
            c = text[i]
            if c == '`' and i + 1 < n:
                i += 2
                continue
            if c == '<' and text.startswith('<#', i):
                segs.append(('code', start, i))
                j = text.find('#>', i + 2)
                if j < 0:
                    raise PsError(f'line {line_of(i)}: block comment not closed')
                segs.append(('comment', i, j + 2))
                i = start = j + 2
                continue
            if c == '#' and (i == 0 or text[i - 1] in ' \t\r\n;({'):
                segs.append(('code', start, i))
                j = text.find('\n', i)
                j = n if j < 0 else j
                segs.append(('comment', i, j))
                i = start = j
                continue
            if c == '@' and i + 1 < n and text[i + 1] in '\'"' and re.match(r'[ \t]*\r?\n', text[i + 2:i + 200] + '\n'):
                q = text[i + 1]
                m = re.compile(r'\n' + q + '@').search(text, i + 2)
                if not m:
                    raise PsError(f'line {line_of(i)}: here-string not closed')
                segs.append(('code', start, i))
                segs.append(('sq', i, m.end()))
                i = start = m.end()
                continue
            if c == "'":
                segs.append(('code', start, i))
                j = i + 1
                while True:
                    k = text.find("'", j)
                    if k < 0:
                        raise PsError(f'line {line_of(i)}: single-quoted string not closed')
                    if text.startswith("''", k):
                        j = k + 2
                        continue
                    break
                if text.count('\n', i, k) > 3:
                    raise PsError(f'line {line_of(i)}: single-quoted string runs over {text.count(chr(10), i, k)} lines')
                segs.append(('sq', i, k + 1))
                i = start = k + 1
                continue
            if c == '"':
                segs.append(('code', start, i))
                i = start = dq(i)
                continue
            if c in PS_OPEN:
                stack.append((c, i))
            elif c in PS_CLOSE:
                if in_sub and c == ')' and len(stack) == depth0:
                    segs.append(('code', start, i))
                    return i
                if not stack or stack[-1][0] != PS_CLOSE[c]:
                    raise PsError(f"line {line_of(i)}: '{c}' does not close " +
                                  (f"'{stack[-1][0]}' of line {line_of(stack[-1][1])}" if stack else 'anything'))
                stack.pop()
            i += 1
        if in_sub:
            raise PsError(f'line {line_of(start)}: $( inside a string not closed')
        segs.append(('code', start, n))
        return n

    def dq(i):
        open_at = i
        i += 1
        start = open_at
        while i < n:
            c = text[i]
            if c == '`' and i + 1 < n:
                i += 2
                continue
            if c == '"':
                if text.startswith('""', i):
                    i += 2
                    continue
                segs.append(('dq', start, i + 1))
                if text.count('\n', open_at, i) > 3:
                    raise PsError(f'line {line_of(open_at)}: double-quoted string runs over {text.count(chr(10), open_at, i)} lines')
                return i + 1
            if c == '$' and text.startswith('$(', i):
                segs.append(('dq', start, i))
                j = code(i + 2, True)
                i = start = j + 1
                continue
            i += 1
        raise PsError(f'line {line_of(open_at)}: double-quoted string not closed')

    code(0, False)
    if stack:
        c, pos = stack[-1]
        raise PsError(f"line {line_of(pos)}: '{c}' is never closed")
    return [s for s in segs if s[2] > s[1]]


def ps_code(text, kinds=('code',)):
    """text with every span that is not of one of kinds blanked out (line numbers kept)."""
    out = [' ' if ch != '\n' else '\n' for ch in text]
    for kind, a, b in ps_segments(text):
        if kind in kinds:
            out[a:b] = text[a:b]
    return ''.join(out)


# Windows PowerShell 5.1 has none of these: pipeline chains, null-coalescing, null-conditional, ForEach-Object -Parallel,
# ConvertFrom-Json -AsHashtable, Join-String, and $IsWindows / $IsLinux / $IsMacOS (PowerShell 6+).
PS7_ONLY = [(r'&&', '&&'), (r'\|\|', '||'), (r'\?\?=', '??='), (r'\?\?', '??'), (r'[\w\)\]\}]\?\.', '?.'), (r'[\w\)\]\}]\?\[', '?['),
            (r'(?i)-Parallel\b', '-Parallel'), (r'(?i)-AsHashtable\b', '-AsHashtable'), (r'(?i)\bJoin-String\b', 'Join-String'),
            (r'(?i)\$Is(Windows|Linux|MacOS|CoreCLR)\b', '$IsWindows')]
# "$name: text" in a double-quoted string (or in code) is read as a drive- or scope-qualified variable and is a parse
# error or an empty value. These qualifiers are real ones; "$x::Member" (a static member) is fine too.
PS_QUALIFIERS = {'env', 'script', 'global', 'local', 'private', 'using', 'function', 'variable', 'alias'}

syntax, tokens, colons, nonascii = [], [], [], []
for rel in ps_files:
    t = read(rel)
    for n, ln in enumerate(t.splitlines(), 1):
        if re.search(r'[^\x09\x20-\x7E]', ln):
            nonascii.append(f'{rel}:{n}')
    try:
        code_only = ps_code(t)
        live = ps_code(t, ('code', 'dq'))
    except PsError as e:
        syntax.append(f'{rel}: {e}')
        continue
    for n, ln in enumerate(code_only.splitlines(), 1):
        for pat, name in PS7_ONLY:
            if re.search(pat, ln):
                tokens.append(f'{rel}:{n} {name}')
    for n, ln in enumerate(live.splitlines(), 1):
        for m in re.finditer(r'\$([A-Za-z_]\w*):(?!:)', ln):
            if m.group(1).lower() not in PS_QUALIFIERS:
                colons.append(f'{rel}:{n} ${m.group(1)}:')
check(f'every .ps1 ({len(ps_files)}): quotes, comments and brackets pair up', not syntax, '; '.join(syntax) or 'ok')
check('no .ps1 uses a PowerShell 7 only token outside strings and comments (&&, ||, ??, ?., -Parallel, ...)', not tokens,
      ', '.join(tokens) or 'none')
check('no .ps1 has "$name:" that is not a scope or drive (use ${name}:)', not colons, ', '.join(colons) or 'none')
check('every .ps1 is plain ASCII (Windows PowerShell 5.1 reads a file without BOM as ANSI)', not nonascii,
      ', '.join(nonascii[:8]) or 'none')

bad = []
for rel in cmd_files:
    t = read(rel)
    if re.search(r'[^\x09\x0A\x0D\x20-\x7E]', t):
        bad.append(f'{rel}: not ASCII')
    for m in re.finditer(r'-File\s+(\S+)', t):
        arg = m.group(1)
        mm = re.fullmatch(r'"%~dp0(?:tools\\)?([\w.-]+\.ps1)"', arg)
        if not mm:
            bad.append(f'{rel}: -File {arg} is not a quoted "%~dp0...ps1" path')
        elif not any(os.path.isfile(os.path.join(ROOT, d, mm.group(1))) for d in ('tools', 'packaging')):
            bad.append(f'{rel}: {mm.group(1)} does not exist')
check('the .cmd launchers are ASCII and start an existing script by a quoted "%~dp0" path', not bad, '; '.join(bad) or 'ok')

# packaging/Install.cmd: no pause with -NonInteractive, and the installer's exit code is the .cmd's. (cmd.exe cannot run
# here: the checks are on the text. The traps: a set resets ERRORLEVEL in a .cmd file, so the code is saved on the very
# next command line; an argument is only ever expanded inside double quotes, so a space or an ampersand in a path does
# no harm; shift /1 keeps %0, which %~dp0 comes from.)
with open(os.path.join(ROOT, 'packaging', 'Install.cmd'), 'rb') as f:
    ic_raw = f.read()
ic = [ln for ln in ic_raw.decode('ascii', 'replace').split('\r\n')]
ic_cmds = [ln for ln in ic if ln.strip() and not ln.lower().startswith('rem ')]
i_ps = next((i for i, ln in enumerate(ic_cmds) if 'install-mod.ps1" %*' in ln), -1)
tail = ic_cmds[i_ps + 1:] if i_ps >= 0 else []
check('Install.cmd: the installer\'s exit code is kept (saved on the next command line) and returned; no pause when an argument starts with -NonI',
      tail == ['set "FFXVR_RC=%ERRORLEVEL%"', 'set "FFXVR_NOPAUSE="', ':ffxvr_next_arg', 'if "%~1"=="" goto ffxvr_args_done',
               'set "FFXVR_ARG=%~1"', 'if /i "%FFXVR_ARG:~0,5%"=="-NonI" set "FFXVR_NOPAUSE=1"', 'shift /1', 'goto ffxvr_next_arg',
               ':ffxvr_args_done', 'echo.', 'if not defined FFXVR_NOPAUSE pause', 'exit /b %FFXVR_RC%'],
      'the lines after the PowerShell call differ' if i_ps >= 0 else 'the PowerShell call was not found')
check('install-mod.ps1 ends with an explicit exit 0 (installed); every stop before the copy is exit 1',
      read('packaging/install-mod.ps1').rstrip().endswith('exit 0')
      and set(re.findall(r'(?m)^\s*exit (\d+)\s*$', read('packaging/install-mod.ps1'))) == {'0', '1'})
check('Install.cmd: CRLF line ends only, and no ampersand, pipe, caret or redirection after the PowerShell call (comments included)',
      ic_raw.count(b'\n') == ic_raw.count(b'\r\n') and b'\r\r' not in ic_raw
      and not re.search(r'[&|^<>]', '\n'.join(ic[ic.index(ic_cmds[i_ps]) + 1:])) if i_ps >= 0 else False)
# ---- no old Fahrenheit / .NET names left in the player's tools and docs
# The patterns: the .NET before (10), the Fahrenheit alphas (1.0.0-alphaNN, alpha11 / alpha12 / alpha13: no dot, unlike our
# own 0.1.0-alpha.2), their commit and zip name, and the old detection's filter.
OLD_NET = [r'\.NET 10\b', r'Runtime\.10\b', r'SDK\.10\b', r'dotnet/10\b', r'\bnet10\.0\b', r"-Filter '10\.\*'", r'\| 10\.0\.\d+ \|']
OLD_FH = [r'1\.0\.0-alpha\d+', r'\balpha1\d\b', r'7e85839', r'fahrenheit_release_v']
# The only places that may still name them:
#  (1) Markdown under a heading whose title starts with "History" (to the next heading of the same or a higher level);
#  (2) for the Fahrenheit alphas only: a line that also names 0.1.0-alpha.2, our last release for them (the sentences about
#      what that release ran on, and about updating from it);
#  (3) for the Fahrenheit alphas only: a row of the version-policy case table that says "old": in the comment in
#      tools/paths.ps1, and the same case in tools/selftest-paths.ps1.
CASE_ROW_OLD = re.compile(r"^#\s+.*'1\.0\.0-alpha\d+[^']*'\s+old\b")
SELFTEST_ROW_OLD = re.compile(r"^\s*@\('1\.0\.0-alpha\d+[^']*', 'old'\),?\s*$")


def history_lines(text):
    """Line numbers under a Markdown heading that starts with 'History'."""
    out = set()
    level = 0
    for n, ln in enumerate(text.splitlines(), 1):
        m = re.match(r'(#{1,6})\s+(.*)', ln)
        if m:
            if level and len(m.group(1)) <= level:
                level = 0
            if m.group(2).strip().startswith('History'):
                level = len(m.group(1))
        if level:
            out.add(n)
    return out


def old_names(rel, text=None, first_line=1):
    out = []
    text = read(rel) if text is None else text
    hist = history_lines(text) if not rel.endswith(('.ps1', '.cmd')) else set()
    for n, ln in enumerate(text.splitlines(), 1):
        if n in hist:
            continue
        for p in OLD_NET:
            if re.search(p, ln):
                out.append(f'{rel}:{n + first_line - 1} {p}')
        for p in OLD_FH:
            if re.search(p, ln):
                if '0.1.0-alpha.2' in ln:
                    continue
                if rel == 'tools/paths.ps1' and CASE_ROW_OLD.search(ln):
                    continue
                if rel == 'tools/selftest-paths.ps1' and SELFTEST_ROW_OLD.search(ln):
                    continue
                out.append(f'{rel}:{n + first_line - 1} {p}')
    return out


old = []
for rel in old_scan:
    old += old_names(rel)
check(f'no old Fahrenheit / .NET name in the player\'s tools and docs ({len(old_scan)} files)', not old, ', '.join(old[:10]) or 'none')

cl = read('CHANGELOG.md')
m = re.search(r'^## ' + re.escape(ver or '') + r' - [^\n]*\n(.*?)(?=^## )', cl, re.S | re.M)
entry = m.group(1) if m else ''
old = old_names('CHANGELOG.md', entry, cl.count('\n', 0, m.start(1)) + 1) if m else ['no entry']
check(f'CHANGELOG has an entry for {ver} with no old Fahrenheit / .NET name', bool(m) and not old, ', '.join(old[:10]) or 'ok')
check('CHANGELOG: the unreleased 0.1.0-alpha.3 entry is merged (no heading of its own)', re.search(r'^## 0\.1\.0-alpha\.3\b', cl, re.M) is None)
cl_heads = re.findall(r'^## .*$', cl, re.M)
cl_bad = [h for h in cl_heads if not re.fullmatch(r'## \d+\.\d+\.\d+(-(alpha|beta|rc)\.\d+)? - (unreleased|\d{1,2} [A-Z][a-z]+ \d{4})[ \t]*\r?', h)]
check('CHANGELOG: every "## " heading is "<version> - unreleased" or "<version> - <d Month yyyy>" (what publish-release.ps1 reads and dates)',
      bool(cl_heads) and not cl_bad, ', '.join(cl_bad) or f'{len(cl_heads)} headings')
check(f'CHANGELOG {ver}: a **Requires** paragraph and the update steps', '\n**Requires** ' in entry and '**Updating from 0.1.0-alpha.2' in entry
      and 'fahrenheit\\bin' in entry)
# The version where a player sees it besides the build (0.3.0-alpha.1 review): the newest CHANGELOG entry and README's status
# line name the csproj <Version> (the native string, the manifest and the zip's name come from the csproj by themselves).
status = re.search(r'^> \*\*Status: [^(\n]*\(([^,)\n]+)', read('README.md'), re.M)
check(f'the csproj version {ver} heads the CHANGELOG and is in README\'s status line',
      bool(ver) and bool(cl_heads) and cl_heads[0].startswith(f'## {ver} - ') and bool(status) and status.group(1).strip() == ver,
      f'CHANGELOG {cl_heads[0] if cl_heads else "none"}; README status {status.group(1) if status else "not found"}')

nums = []
for rel in old_scan:
    t = read(rel)
    hist = history_lines(t) if not rel.endswith(('.ps1', '.cmd')) else set()
    for n, ln in enumerate(t.splitlines(), 1):
        if n in hist:
            continue
        for m in re.finditer(r'\.NET (\d+)\b|Microsoft\.DotNet\.(?:Runtime|SDK)\.(\d+)\b|download/dotnet/(\d+)\.0', ln):
            got = next(g for g in m.groups() if g)
            if got != net_major:
                nums.append(f'{rel}:{n} {m.group(0)}')
check(f'every ".NET <n>", winget id and download link in them says {net_major} ($FfxvrDotnetMajor)', not nums, ', '.join(nums[:10]) or 'ok')

# ---- the Visual C++ minimum: one constant, and the docs say the same number
check('$FfxvrVcMin is a version major.minor.build', bool(vc_min and re.fullmatch(r'\d+\.\d+\.\d+', vc_min)), str(vc_min))
vc_docs = ['README.md', 'INSTALL-ALPHA.md', 'packaging/README-zip.md', 'docs/setup.md', '.github/release-template.md']
miss = [rel for rel in vc_docs if (vc_min or 'x') not in read(rel)] + ([] if (vc_min or 'x') in entry else ['CHANGELOG entry'])
check('the docs that list the requirements name $FfxvrVcMin', not miss, ', '.join(miss) or f'{vc_min} in {len(vc_docs) + 1} places')
other = []
for rel in player_docs + ['packaging/install-mod.ps1', 'tools/check-setup.ps1', 'tools/run-ffx.ps1']:
    for n, ln in enumerate(read(rel).splitlines(), 1):
        for m in re.finditer(r'(?<![\d.])14\.\d{2}\.\d{4,5}(?![\d])', ln):
            if m.group(0) != vc_min:
                other.append(f'{rel}:{n} {m.group(0)}')
check('no other Visual C++ version number in the docs or the installer', not other, ', '.join(other) or 'none')

# ---- the Fahrenheit zip's name
check('$FfxvrFhZip is fahrenheit_release_windows_v$FfxvrFhVersion.zip',
      re.search(r'^\$FfxvrFhZip\s*=\s*"fahrenheit_release_windows_v\$FfxvrFhVersion\.zip"', paths, re.M) is not None)
rz = read('packaging/README-zip.md')
check('README-zip names the zip as fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip, and {FAHRENHEIT_RELEASE} is v$FfxvrFhVersion',
      rz.count('fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip') >= 2
      and re.search(r'^\$fhRelease\s*=\s*"v\$FfxvrFhVersion"', pr, re.M) is not None
      and "Replace('{FAHRENHEIT_RELEASE}', $fhRelease)" in pr)
named = ['README.md', 'INSTALL-ALPHA.md', 'docs/setup.md', 'docs/tester-checklist.md', 'docs/release.md', '.github/release-template.md']
miss = [rel for rel in named if zip_name not in read(rel)] + ([] if zip_name in entry else ['CHANGELOG entry'])
check(f'the other docs name {zip_name}', not miss, ', '.join(miss) or 'ok')
wrong = []
for rel in old_scan + ['CHANGELOG.md']:
    t = entry if rel == 'CHANGELOG.md' else read(rel)
    for m in re.finditer(r'fahrenheit_release_[A-Za-z0-9_.{}$<>-]*', t):
        tok = m.group(0).rstrip('.')
        ok = tok in (zip_name, zip_name[:-4], 'fahrenheit_release_', 'fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip',
                     'fahrenheit_release_windows_{FAHRENHEIT_RELEASE}', 'fahrenheit_release_windows_v$FfxvrFhVersion.zip',
                     'fahrenheit_release_windows_v<version>.zip')
        if not ok:
            wrong.append(f'{rel}: {tok}')
check('no other spelling of the zip\'s name', not wrong, ', '.join(sorted(set(wrong))) or 'none')
vers = []
for rel in player_docs:
    for m in re.finditer(r'fahrenheit/releases/tag/(v[0-9A-Za-z.{}_-]+)', read(rel)):
        if m.group(1).rstrip('.') not in (f'v{fh_ver}', '{FAHRENHEIT_RELEASE}'):
            vers.append(f'{rel}: {m.group(1)}')
check('links to Fahrenheit\'s release page are for v$FfxvrFhVersion', not vers, ', '.join(vers) or 'ok')

# ---- tools/paths.ps1: the finder, the detection, the policy
check('paths.ps1 defines the Fahrenheit finder (FFXVR_FH_DIR, $FfxvrFhOverride, then <game>\\fahrenheit) and an override is not a fallback',
      all(s in paths for s in ('function Find-FfxvrFh(', 'function Get-FfxvrFh(', 'function Test-FfxvrFh(', '$env:FFXVR_FH_DIR',
                               "$FfxvrFhOverride   = $null", "[IO.Path]::Combine($Game, 'fahrenheit')"))
      and re.search(r"function Get-FfxvrFh\([^)]*\)\s*\{[^}]*?if \(\$f\.Error\) \{[\s\S]{0,700}?exit 1", paths) is not None)
# An override must be a full path: drive letter, colon, slash; or a share. The two patterns are read from the PowerShell
# source and run over these cases (the same cases are in tools/selftest-paths.ps1).
FULLPATH_CASES = [('D:\\Games\\Fahrenheit', True), ('d:/Games/Fahrenheit', True), ('\\\\server\\share\\fh', True), ('C:\\', True),
                  ('\\foo', False), ('C:foo', False), ('foo', False), ('..\\fahrenheit', False), ('', False), ('C:', False)]
m = re.search(r"function Test-FfxvrFullPath\(\[string\]\$p\) \{\s*return \[bool\]\(\"\$p\" -match '([^']+)' -or \"\$p\" -match '([^']+)'\)\s*\}", paths)
bad = [f'{c!r}' for c, want in FULLPATH_CASES if bool(re.search(m.group(1), c) or re.search(m.group(2), c)) != want] if m else ['Test-FfxvrFullPath not found']
check(f'an override must be a full path (drive:\\ or \\\\share), over {len(FULLPATH_CASES)} cases; Find-FfxvrFh uses that test',
      not bad and 'if (Test-FfxvrFullPath $dir) { try { $full = [IO.Path]::GetFullPath($dir) } catch { $full = $null } }' in paths
      and 'IsPathRooted' not in paths, ', '.join(bad) or 'ok')
check('.gitignore keeps tools/paths.local.ps1 out of git', re.search(r'^tools/paths\.local\.ps1$', read('.gitignore'), re.M) is not None)
check('paths.ps1 reads the registry keys Fahrenheit\'s mod manager reads (.NET InstallLocation, VC Runtimes)',
      r'SOFTWARE\dotnet\Setup\InstalledVersions\$Arch' in paths and r'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\$Arch' in paths
      and all(f"GetValue('{v}')" in paths for v in ('Installed', 'Major', 'Minor', 'Bld', 'InstallLocation'))
      and 'RegistryView]::Registry64' in paths and 'RegistryView]::Registry32' in paths)
check('paths.ps1 looks for the .NET runtime of $FfxvrDotnetMajor in x86 and x64, and the old x86-only functions are gone',
      '-Filter "$FfxvrDotnetMajor.*"' in paths and 'function Get-FfxvrDotnet(' in paths and '0x8664' in paths
      and not any('Get-FfxvrDotnet86' in read(rel) for rel in ps_files))
check('the winget ids: Microsoft.DotNet.Runtime.<major> with --architecture, Microsoft.VCRedist.2015+.<arch>',
      "'install', '--id', \"Microsoft.DotNet.Runtime.$FfxvrDotnetMajor\", '--architecture', $arch, '-e', '--source', 'winget'" in paths
      and "'install', '--id', \"Microsoft.VCRedist.2015+.$arch\", '-e', '--source', 'winget'" in paths)

# The version policy and the Visual C++ comparison: Python copies of the two PowerShell functions, run over the case
# tables. The same tables are in comments next to the functions in tools/paths.ps1 (parsed below and compared), so a
# reviewer can read the PowerShell against them.
VERDICT_CASES = [
    ('1.1.0+c649d2906c51db5f647f0d63c33a7e1bafea777c', 'tested'), ('1.0.0-alpha12+7e85839aaaaaaaa', 'old'),
    ('1.1.0+c649d29', 'tested'), ('1.0.0-alpha3', 'old'),
    ('1.0.0+4892fc6cb28402ca23b23b4f81d9cb02cdcc544b', 'tested'), ('1.0.0-rc1+4892fc6', 'old'),
    ('1.0.0+4892fc6', 'tested'), ('0.9.5+abcdef0', 'old'),
    (' 1.0.0 + 4892fc6 ', 'tested'), ('1.2.0', 'untested'),
    ('1.0.0', 'supported'), ('2.0.0', 'untested'),
    ('1.0.0+0123456789abcdef', 'supported'), ('1.0.1-beta1', 'untested'),
    ('1.0.1+0123456', 'supported'), ('1.1.0-rc1', 'untested'),
    ('1.0.12', 'supported'), ('1.1.0-rc1+c649d29', 'untested'),
    ('1.1.0', 'supported'), ('', 'unknown'),
    ('1.1.0+0123456', 'supported'), ('1.0', 'unknown'),
    ('1.1.3+abcdef0', 'supported'), ('banana', 'unknown'),
    ('1.0.0+c649d29', 'supported'), ('1.0.0.0', 'unknown'),
    ('1.1.0+4892fc6', 'supported'), ('1.0.1+4892fc6', 'supported'),
]
VC_CASES = [   # (Installed, 'major.minor.build' or None for a missing number; None, None: no registry key), with $Min 14.52.37029
    ((None, None), 'missing'), ((1, '14.52.37029'), 'ok'),
    ((0, '14.52.37029'), 'missing'), ((1, '14.52.37030'), 'ok'),
    ((1, None), 'missing'), ((1, '14.60.100'), 'ok'),
    ((1, '14.52.37028'), 'old'), ((1, '15.0.0'), 'ok'),
    ((1, '14.51.99999'), 'old'), ((1, '14.44.35211'), 'old'),
    ((1, '13.99.99999'), 'old'), ((1, '14.100.0'), 'ok'),
]
m = re.search(r"function Get-FfxvrFhVerdict\([^)]*\)\s*\{(.*?)\n\}", paths, re.S)
verdict_src = m.group(1) if m else ''
m = re.search(r"\[regex\]::Match\(\$v, '([^']+)'\)", verdict_src)
verdict_rx = m.group(1) if m else None


def fh_verdict(product_version, tested):
    """tools/paths.ps1 Get-FfxvrFhVerdict, line for line (its regex is taken from the PowerShell source; tested is
    $FfxvrFhTested's (version, commit) pairs)."""
    v, _, c = product_version.partition('+')            # -split '\+', 2
    v, c = v.strip(), c.strip()
    mm = re.match(verdict_rx, v)
    if not mm:
        return 'unknown'
    maj, mnr, pat = int(mm.group(1)), int(mm.group(2)), int(mm.group(3))
    pre = mm.group(4) is not None
    if maj < 1:
        return 'old'
    if maj == 1 and mnr == 0 and pat == 0 and pre:
        return 'old'
    if maj > 1 or mnr > 1 or pre:
        return 'untested'
    for tv, tc in tested:
        if f'{maj}.{mnr}.{pat}' == tv and c and c.lower().startswith(tc[:7].lower()):
            return 'tested'
    return 'supported'


def vc_state(installed, version, minimum):
    """tools/paths.ps1 Get-FfxvrVcState: missing (no key, Installed not 1, a number absent), old (below minimum), ok."""
    if installed is None or version is None:
        return 'missing'
    if installed != 1:
        return 'missing'
    have = tuple(int(x) for x in version.split('.'))
    return 'old' if have < tuple(int(x) for x in minimum.split('.')) else 'ok'


bad = [f'{pv!r}: {fh_verdict(pv, fh_tested)}, expected {want}' for pv, want in VERDICT_CASES if fh_verdict(pv, fh_tested) != want] \
    if verdict_rx and fh_tested else ['Get-FfxvrFhVerdict, its regex or $FfxvrFhTested not found in paths.ps1']
check(f'the Fahrenheit version policy over {len(VERDICT_CASES)} cases (1.0.x and 1.1.x pass, the releases in $FfxvrFhTested are tested, alphas are old, 1.2+ and other pre-releases untested)',
      not bad, '; '.join(bad) or 'ok')
doc_cases = set()
for ln in paths.splitlines():
    if ln.startswith('#'):
        doc_cases.update(re.findall(r"'([^']*)'\s+(tested|supported|old|untested|unknown)\b", ln))
check('the same cases are in the comment above Get-FfxvrFhVerdict', doc_cases == set(VERDICT_CASES),
      f'only in pins.py: {sorted(set(VERDICT_CASES) - doc_cases)}; only in paths.ps1: {sorted(doc_cases - set(VERDICT_CASES))}')
check('Get-FfxvrFhVerdict has the policy\'s five answers and compares the version and the commit\'s first 7 characters of each release in $FfxvrFhTested',
      all(f"return '{s}'" in verdict_src for s in ('tested', 'supported', 'old', 'untested', 'unknown'))
      and 'foreach ($t in $FfxvrFhTested) {' in verdict_src and "if ($ver -eq $t[0] -and $c -and $c.StartsWith($t[1].Substring(0, 7), [StringComparison]::OrdinalIgnoreCase)) { return 'tested' }" in verdict_src
      and "if ($maj -eq 1 -and $min -eq 0 -and $pat -eq 0 -and $pre) { return 'old' }" in verdict_src
      and "if ($maj -gt 1 -or $min -gt 1 -or $pre) { return 'untested' }" in verdict_src and "Verdict = $verdict" in paths and "($verdict -eq 'tested')" in paths)

bad = [f'{c}: {vc_state(c[0], c[1], vc_min)}, expected {want}' for c, want in VC_CASES if vc_state(c[0], c[1], vc_min) != want] \
    if vc_min == '14.52.37029' else [f'the cases are written for 14.52.37029, $FfxvrVcMin is {vc_min}: update both tables']
check(f'the Visual C++ version comparison over {len(VC_CASES)} cases (as one version, not number by number)', not bad, '; '.join(bad) or 'ok')
doc_cases = set()
for ln in paths.splitlines():
    if ln.startswith('#'):
        for a, inst, vers_, want in re.findall(r'(no key|Installed (\d), (no Bld|\d+\.\d+\.\d+))\s+(missing|old|ok)\b', ln):
            doc_cases.add(((None, None) if a == 'no key' else (int(inst), None if vers_ == 'no Bld' else vers_), want))
check('the same cases are in the comment above Get-FfxvrVcState', doc_cases == set(VC_CASES),
      f'only in pins.py: {sorted(map(str, set(VC_CASES) - doc_cases))}; only in paths.ps1: {sorted(map(str, doc_cases - set(VC_CASES)))}')
m = re.search(r"function Get-FfxvrVcState\([^)]*\)\s*\{(.*?)\n\}", paths, re.S)
vc_src = m.group(1) if m else ''
check('Get-FfxvrVcState compares [version] objects against $Min (default $FfxvrVcMin)',
      "[version]('{0}.{1}.{2}' -f [int]$Raw.Major, [int]$Raw.Minor, [int]$Raw.Bld)" in vc_src and '-lt ([version]$Min)' in vc_src
      and '[int]$Raw.Installed -ne 1' in vc_src and '[string]$Min = $FfxvrVcMin' in paths)

# ---- every script takes Fahrenheit's folder from the finder
direct = []
for rel in ps_files:
    if rel == 'tools/paths.ps1':
        continue
    for n, ln in enumerate(ps_code(read(rel), ('code', 'sq', 'dq')).splitlines(), 1):
        if re.search(r"\$(?:game|gdir|g|GameDir)\b[^\n]*?'fahrenheit\b", ln):
            direct.append(f'{rel}:{n}')
check('no script joins \'fahrenheit\' onto the game folder itself (they use Get-FfxvrFh / Find-FfxvrFh)', not direct, ', '.join(direct) or 'none')

# ---- packaging/install-mod.ps1 (Install.cmd)
im = read('packaging/install-mod.ps1')
at_checks = im.find('# ---------------------------------------------------------------- checks')
check('install-mod: Fahrenheit from the finder; refuses while FFX, fhstage0 or fhmodmgr runs',
      '$fh    = Get-FfxvrFh $game' in im and "Assert-FfxvrGameClosed 'the mod''s DLLs' $FfxvrModExes" in im
      and re.search(r"^\$FfxvrModExes = @\('FFX', 'fhstage0', 'fhmodmgr'\)", paths, re.M) is not None
      and im.find('Assert-FfxvrGameClosed') < im.find('if ($Uninstall)'))
check('install-mod: deletes nothing from the checks on (the only Remove-Item lines are the uninstall\'s and -DeleteLogs\')',
      at_checks > 0 and 'Remove-Item' not in im[at_checks:] and not re.search(r'(?i)\b(rmdir|del|rd|erase|ri)\b\s', ps_code(im[at_checks:])))
check('install-mod: an old Fahrenheit (Verdict old) or a missing one stops the install, with the zip\'s name and the update steps',
      "$i.Verdict -eq 'old'" in im and 'Get-FfxvrFhUpdateSteps $fh' in im and im.count('$FfxvrFhZip') >= 2
      and 'if ($fhOld -or ((-not $fhOk -or $blockers.Count -gt 0) -and -not $Force)) {' in im)
m = re.search(r"\nif \(\$fhOld -or \(\(-not \$fhOk -or \$blockers\.Count -gt 0\) -and -not \$Force\)\) \{(.*?)\n\}", im, re.S)
stop = m.group(1) if m else ''
check('install-mod: an older Fahrenheit always stops the install (-Force does not override it), and the -Force hint is not printed then',
      bool(stop) and re.search(r"if \(\$fhOld\) \{\s*if \(\$Force\) \{ Write-Host '-Force does not change that[^\n]*\}\s*\} else \{[^}]*Install\.cmd -Force'\s*\}", stop) is not None
      and stop.count('Install.cmd -Force') == 1 and stop.rstrip().endswith('exit 1'))
check('install-mod: the NOT FOUND message also says how to name a Fahrenheit kept in another folder',
      "Fahrenheit kept in another folder? Name it with FFXVR_FH_DIR or in tools\\paths.local.ps1" in im)
check('install-mod: the x86 prerequisites block, the x64 ones only warn',
      "$blockers = @($pre | Where-Object { $_.Required -and $_.State -ne 'ok' })" in im
      and "Required = ($arch -eq 'x86')" in paths and paths.count("Required = ($arch -eq 'x86')") == 2)
m = re.search(r'function Request-PrereqInstall\(\$Missing\) \{(.*?)\n\}', im, re.S)
rq = m.group(1) if m else ''
check('install-mod: one prompt for everything missing; winget only after a yes; never without a console to ask in',
      rq.count('Read-Host') == 1 and rq.count('& winget') == 1 and '& winget @wa | Out-Host' in rq
      and 0 < rq.find('if ($InstallPrereqs)') < rq.find('elseif (-not (Test-InstallConsole))') < rq.find('Read-Host') < rq.find('& winget')
      and re.search(r"elseif \(-not \(Test-InstallConsole\)\) \{[^}]*return \$false", rq) is not None
      and re.search(r"-notmatch '\^\(\?i\)\(y\|yes\)\$'\) \{[^}]*return \$false", rq) is not None
      and "'^[-/]noni'" in im and im.count('winget @') == 1)
check('install-mod: winget runs in a try (a winget that cannot start does not end the script), its output read as UTF-8 and the console\'s encoding put back',
      re.search(r'try \{\s*& winget @wa \| Out-Host\s*\$wrc = \$LASTEXITCODE\s*\} catch \{[^\n]*\} finally \{[^\n]*\[Console\]::OutputEncoding = \$enc\b', rq) is not None
      and 'try { $enc = [Console]::OutputEncoding; [Console]::OutputEncoding = $FfxvrUtf8 } catch { $enc = $null }' in rq
      and '$script:WingetErr[$q.Key] = $werr' in rq and 'Write-Host "  winget stopped with an error: $werr"' in rq
      and "$why = 'winget stopped with an error'" in im and 'could not be started' not in ps_code(im, ('sq', 'dq'))
      and re.search(r'(?m)(^|[;{])\s*(exit|throw)\b', ps_code(rq)) is None)
check('install-mod: a part whose state is unknown is not offered; each part winget did not bring gets one line with its own download page',
      "$missing = @($pre | Where-Object { $_.State -eq 'missing' -or $_.State -eq 'old' })" in im
      and "foreach ($q in @($pre | Where-Object { $_.State -eq 'unknown' }))" in im
      and '$manual = "$($q.Url)  : $($q.Pick)"' in im
      and 'Write-Host "  $($q.Short): NOT installed: $why. Download it yourself and run it: $manual"' in im
      and "elseif ($err -or ($null -ne $rc -and $rc -ne 0))" in im)
check('install-mod: a -NonInteractive switch of its own (never ask), beside the command-line detection',
      "[Alias('InstallDotNet')][switch]$InstallPrereqs, [switch]$NonInteractive)" in im
      and 'if ($NonInteractive) { return $false }' in im and "'^[-/]noni'" in im)
check('install-mod: -InstallDotNet still works (an alias of -InstallPrereqs)', "[Alias('InstallDotNet')][switch]$InstallPrereqs" in im)
check('install-mod: still writes ffxvr into mods\\loadorder (and makes the file), read and written as UTF-8 without BOM',
      "$lo    = Join-Path $mods 'loadorder'" in im and '$loPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($lo)' in im
      and '$loNew = Get-FfxvrLoadOrder $loNow $modId' in im and 'Get-FfxvrLoadOrder ([IO.File]::ReadAllLines($loPath, $FfxvrUtf8)) $modId -Remove' in im
      and im.count('if ($loNew.Changed) { [IO.File]::WriteAllLines($loPath, [string[]]$loNew.Lines, $FfxvrUtf8) }') == 2
      and '$loNow = [IO.File]::ReadAllLines($loPath, $FfxvrUtf8)' in im
      and not re.search(r'(Get|Set|Add)-Content[^\n]*\$lo\b', im)
      and re.search(r'^\$FfxvrUtf8\s*=\s*New-Object Text\.UTF8Encoding \$false', paths, re.M) is not None)

# The load order's lines (tools/paths.ps1 Get-FfxvrLoadOrder), as a Python copy over the case table in the comment above
# the function (the same table is in tools/selftest-paths.ps1, which the owner runs on Windows). _ is a space, | a line.
LOADORDER_CASES = [
    ('add', '', 'ffxvr', False, True), ('add', 'ffxvr', 'ffxvr', True, False),
    ('add', 'other|ffxvr', 'other|ffxvr', True, False), ('add', 'other', 'other|ffxvr', False, True),
    ('add', 'ffxvr_|other', 'ffxvr|other', True, True), ('add', '_FFXVR|other|ffxvr', 'ffxvr|other', True, True),
    ('add', 'other||ffxvr', 'other|ffxvr', True, True), ('add', '_other_|ffxvr', '_other_|ffxvr', True, False),
    ('remove', 'other|ffxvr_', 'other', True, True), ('remove', 'other', 'other', False, False),
    ('remove', 'ffxvr', '', True, True), ('remove', 'ffxvr|other|FFXVR', 'other', True, True),
    # "before": the id 'pack' added with -Before 'ffxvr' (install-texture-pack); the rows above are the id 'ffxvr'
    ('before', 'other|ffxvr', 'other|pack|ffxvr', False, True), ('before', 'ffxvr', 'pack|ffxvr', False, True),
    ('before', 'other', 'pack|other', False, True), ('before', '', 'pack', False, True),
    ('before', 'ffxvr|pack', 'ffxvr|pack', True, False), ('before', 'other|_FFXVR|pack_', 'other|_FFXVR|pack', True, True),
    ('before', 'other|_FFXVR', 'other|pack|_FFXVR', False, True),
]


def lo_lines(cell):
    return [] if cell in ('', '(no lines)') else [x.replace('_', ' ') for x in cell.split('|')]


def load_order(lines, mod_id, remove=False, before=''):
    """tools/paths.ps1 Get-FfxvrLoadOrder, line for line: (lines, had, changed, blank, untidy). OrdinalIgnoreCase is
    written as an upper-case comparison here (the cases are ASCII)."""
    out, had, changed, blank, untidy = [], False, False, False, False
    for ln in lines:
        t = ln.strip()
        if len(t) == 0:
            blank = changed = True
            continue
        if t.upper() != mod_id.upper():
            out.append(ln)
            continue
        if had:
            untidy = changed = True
            continue
        had = True
        if remove:
            changed = True
            continue
        if ln != mod_id:
            untidy = changed = True
        out.append(mod_id)
    if not remove and not had:
        at = len(out)
        if before:
            at = 0
            for i, x in enumerate(out):
                if x.strip().upper() == before.upper():
                    at = i
                    break
        out.insert(at, mod_id)
        changed = True
    return out, had, changed, blank, untidy


def lo_case(c):
    """One case through the copy: (lines, had, changed)."""
    r = load_order(lo_lines(c[1]), 'pack', before='ffxvr') if c[0] == 'before' else load_order(lo_lines(c[1]), 'ffxvr', remove=c[0] == 'remove')
    return r[0], r[1], r[2]


bad = [f'{c}: {lo_case(c)}' for c in LOADORDER_CASES if lo_case(c) != (lo_lines(c[2]), c[3], c[4])]
check(f'the load order over {len(LOADORDER_CASES)} cases (a padded or upper-case line of ours is ours and rewritten, no duplicate, blank lines dropped, other lines kept, -Before)',
      not bad, '; '.join(bad) or 'ok')
doc_cases = set()
for ln in paths.splitlines():
    mm = re.match(r'#\s+(add|remove|before)\s+(\(no lines\)|\S+)\s+->\s+(\(no lines\)|\S+)\s+Had (yes|no)\s+Changed (yes|no)\s*$', ln)
    if mm:
        doc_cases.add((mm.group(1), '' if mm.group(2) == '(no lines)' else mm.group(2), '' if mm.group(3) == '(no lines)' else mm.group(3),
                       mm.group(4) == 'yes', mm.group(5) == 'yes'))
check('the same cases are in the comment above Get-FfxvrLoadOrder', doc_cases == set(LOADORDER_CASES),
      f'only in pins.py: {sorted(set(LOADORDER_CASES) - doc_cases)}; only in paths.ps1: {sorted(doc_cases - set(LOADORDER_CASES))}')
m = re.search(r"function Get-FfxvrLoadOrder\([^)]*\)\s*\{(.*?)\n\}", paths, re.S)
lo_src = m.group(1) if m else ''
check('Get-FfxvrLoadOrder compares trimmed and ordinal, writes back exactly the id, and keeps other lines as they are',
      all(x in lo_src for x in ('$t = "$l".Trim()', 'if ($t.Length -eq 0) { $blank = $true; $changed = $true; continue }',
                                'if (-not [string]::Equals($t, $Id, [StringComparison]::OrdinalIgnoreCase)) { $out.Add("$l"); continue }',
                                'if (-not [string]::Equals("$l", $Id, [StringComparison]::Ordinal)) { $untidy = $true; $changed = $true }',
                                '[string]::Equals($out[$i].Trim(), $Before, [StringComparison]::OrdinalIgnoreCase)', '$out.Add($Id)',
                                '$out.Insert($at, $Id)', 'foreach ($l in $Lines)'))
      and not re.search(r'\$(t|l)"?\s+-c?(eq|ne)\s', lo_src))

# FFX-60fps's CFG-MENU and PERF-002 lines in fps60.ini (tools/paths.ps1 Get-FfxvrFps60Row / Set-FfxvrFps60RowOff, and
# their CFG-MENU and PERF-002 wrappers), as a Python copy over the two case tables in the comment above them (the same
# tables are in tools/selftest-paths.ps1). In a cell, | is CRLF, ~ LF, _ a space, > a tab, ^ a UTF-8 BOM (as
# ISO-8859-1), (empty) an empty file; = is "unchanged".
CFGMENU_CASES = [
    ('[rows]|CFG-MENU=0|', 'off', '='),
    ('[rows]|CFG-MENU=1|', 'on', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=2|', 'on', '[rows]|CFG-MENU=0|'),
    ('[rows]|SMOOTH=1|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|'),
    ('[fps60]|fps=90|', 'unset', '[fps60]|fps=90|[rows]|CFG-MENU=0|'),
    ('[fps60]~fps=90', 'unset', '[fps60]~fps=90~[rows]~CFG-MENU=0~'),
    ('[ROWS]~__cfg-menu_=_0__;off~', 'off', '='),
    ('>[rows]>|CFG-MENU>=>1|', 'on', '>[rows]>|CFG-MENU=0|'),
    ('[_rows_]|CFG-MENU=0|', 'unset', '[_rows_]|CFG-MENU=0|[rows]|CFG-MENU=0|'),
    ('[rows]_;_x|CFG-MENU=0|', 'off', '='),
    ('[rows|CFG-MENU=0|', 'unset', '[rows|CFG-MENU=0|[rows]|CFG-MENU=0|'),
    ('[rows]|[x|CFG-MENU=0|', 'off', '='),
    ('[rows]|;CFG-MENU=0|#CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|;CFG-MENU=0|#CFG-MENU=0|'),
    ('[rows]|CFG-MENU-SCROLL=0|CFG-MENU=1', 'on', '[rows]|CFG-MENU-SCROLL=0|CFG-MENU=0'),
    ('[fps60]|CFG-MENU=0|[rows]|SMOOTH=1|', 'unset', '[fps60]|CFG-MENU=0|[rows]|CFG-MENU=0|SMOOTH=1|'),
    ('[rows]|SMOOTH=1|[fps60]|fps=90|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|[fps60]|fps=90|'),
    ('[rows]|SMOOTH=1|[rows]|CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=0|[rows]|CFG-MENU=1|', 'off', '='),
    ('[rows]|CFG-MENU=off|', 'unset', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=|', 'unset', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU|CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=0x0|', 'off', '='),
    ('[rows]|CFG-MENU=08|', 'off', '='),
    ('[rows]|CFG-MENU=0x10|', 'on', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=0x|', 'unset', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU="0"|', 'off', '='),
    ('[rows]|CFG-MENU="_0"|', 'off', '='),
    ('[rows]|CFG-MENU="0|', 'unset', '[rows]|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=1|CFG-MENU=0|', 'on', '[rows]|CFG-MENU=0|CFG-MENU=0|'),
    ('[rows]~CFG-MENU=1|x=1~', 'on', '[rows]~CFG-MENU=0|x=1~'),
    ('(empty)', 'unset', '[rows]|CFG-MENU=0|'),
    ('[rows]', 'unset', '[rows]|CFG-MENU=0'),
    ('^[rows]|CFG-MENU=0|', 'unset', '^[rows]|CFG-MENU=0|[rows]|CFG-MENU=0|'),
    ('^;x|[rows]|CFG-MENU=0|', 'off', '='),
]
PERF002_CASES = [
    ('[rows]|PERF-002=0|', 'off', '='),
    ('[rows]|PERF-002=1|', 'on', '[rows]|PERF-002=0|'),
    ('[rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=1|', 'on', '[rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=0|'),
    ('[rows]|PERF-002-FPS=55|PERF-002=1|', 'on', '[rows]|PERF-002-FPS=55|PERF-002=0|'),
    ('[rows]|PERF-002-FPS=0|', 'unset', '[rows]|PERF-002=0|PERF-002-FPS=0|'),
    ('[rows]|CFG-MENU=0|', 'unset', '[rows]|PERF-002=0|CFG-MENU=0|'),
    ('[rows]|CFG-MENU=0|PERF-002=1|', 'on', '[rows]|CFG-MENU=0|PERF-002=0|'),
    ('[rows]~perf-002_=_0_;_VR~', 'off', '='),
    ('[fps60]|PERF-002=0|[rows]|PERF-002=1|', 'on', '[fps60]|PERF-002=0|[rows]|PERF-002=0|'),
    ('[fps60]|fps=90|', 'unset', '[fps60]|fps=90|[rows]|PERF-002=0|'),
    ('(empty)', 'unset', '[rows]|PERF-002=0|'),
]


def cfg_text(cell):
    if cell == '(empty)':
        return ''
    return (cell.replace('|', '\r\n').replace('~', '\n').replace('_', ' ').replace('>', '\t')
            .replace('^', '\u00ef\u00bb\u00bf'))


def cfgmenu_get(text, row='CFG-MENU'):
    """tools/paths.ps1 Get-FfxvrFps60Row, line for line: (state, found, value, rows, key_at, rows_at, bodies, eols)."""
    bodies, eols = [], []
    for m in re.finditer(r'[^\r\n]*(?:\r\n|\n|\r)|[^\r\n]+', text):
        body = m.group(0).rstrip('\r\n')
        bodies.append(body)
        eols.append(m.group(0)[len(body):])
    rows_at, key_at, value, in_rows = -1, -1, '', False
    for i, b in enumerate(bodies):
        t = b.strip(' \t')
        close = t.rfind(']')
        if len(t) > 0 and t[0] == '[' and close > 0:
            in_rows = False
            if rows_at < 0 and t[1:close].lower() == 'rows':
                in_rows, rows_at = True, i
            continue
        if not in_rows or key_at >= 0:
            continue
        eq = t.find('=')
        key = t[:eq] if eq >= 0 else t
        if key.strip(' \t').lower() == row.lower():
            key_at = i
            if eq >= 0:
                value = t[eq + 1:].strip(' \t')
    state = 'unset'
    if key_at >= 0:
        v = value
        if len(v) >= 2 and v[0] in '"\'' and v[-1] == v[0]:
            v = v[1:-1]
        n = re.match(r'[ \t]*[+-]?(0[xX][0-9A-Fa-f]+|0[xX]|0[0-7]*|[1-9])', v)
        if n and not re.fullmatch(r'0[xX]', n.group(1)):
            state = 'off' if re.fullmatch(r'0[xX]?0*', n.group(1)) else 'on'
    return state, key_at >= 0, value, rows_at >= 0, key_at, rows_at, bodies, eols


def cfgmenu_set_off(text, row='CFG-MENU'):
    """tools/paths.ps1 Set-FfxvrFps60RowOff, line for line: (text, changed, how)."""
    state, found, _, rows, key_at, rows_at, b, e = cfgmenu_get(text, row)
    line = f'{row}=0'
    if state == 'off':
        return text, False, 'already'
    b, e = list(b), list(e)
    m = re.search(r'\r\n|\n|\r', text)
    eol = m.group(0) if m else '\r\n'
    if found:
        b[key_at] = line
        how = 'changed'
    elif rows:
        if e[rows_at] == '':
            e[rows_at] = eol
            b.insert(rows_at + 1, line)
            e.insert(rows_at + 1, '')
        else:
            b.insert(rows_at + 1, line)
            e.insert(rows_at + 1, e[rows_at])
        how = 'added'
    else:
        if e and e[-1] == '':
            e[-1] = eol
        b += ['[rows]', line]
        e += [eol, eol]
        how = 'section'
    new = ''.join(x + y for x, y in zip(b, e))
    return new, new != text, how


for row, cases in (('CFG-MENU', CFGMENU_CASES), ('PERF-002', PERF002_CASES)):
    bad = []
    for cell, want_state, want_out in cases:
        t = cfg_text(cell)
        st_ = cfgmenu_get(t, row)[0]
        out, changed, how = cfgmenu_set_off(t, row)
        want = t if want_out == '=' else cfg_text(want_out)
        if st_ != want_state or out != want or changed != (want_out != '=') or (how == 'already') != (want_state == 'off'):
            bad.append(f'{cell}: {st_} {out!r} {how}')
        # a second pass changes nothing, and the bytes outside the one line stay (ISO-8859-1 round trip)
        if cfgmenu_set_off(out, row)[1] or cfgmenu_get(out, row)[0] != 'off' or out.encode('latin-1').decode('latin-1') != out:
            bad.append(f'{cell}: not off after one pass')
    check(f'fps60.ini {row} over {len(cases)} cases (read as FFX-60fps reads it; set off by changing or adding one line, the rest kept byte for byte)',
          not bad, '; '.join(bad) or 'ok')
# Both rows set off one after the other (Install.cmd, game-settings -Fps): FFX-60fps 0.13's shipped fps60.ini (its [rows]
# lines, here: CFG-MENU absent, PERF-002=1) and a file with neither, in either order, give both off and change nothing else.
both_bad = []
for cell in ('[fps60]|fps=60|[rows]|SMOOTH=1|PERF-002=1|QOL-AP=0|', '[fps60]|fps=90|', '(empty)', '[rows]~PERF-002=1~CFG-MENU=1~'):
    for order in (('CFG-MENU', 'PERF-002'), ('PERF-002', 'CFG-MENU')):
        t = cfg_text(cell)
        for row in order:
            t = cfgmenu_set_off(t, row)[0]
        if cfgmenu_get(t, 'CFG-MENU')[0] != 'off' or cfgmenu_get(t, 'PERF-002')[0] != 'off' or t.count('[rows]') > max(1, cfg_text(cell).count('[rows]')):
            both_bad.append(f'{cell} {order}: {t!r}')
check('fps60.ini: CFG-MENU=0 and PERF-002=0 set one after the other give both off, one [rows] section, in either order', not both_bad,
      '; '.join(both_bad) or 'ok')
doc_cfg = set()
doc_p2 = set()
for ln in paths.splitlines():
    mm = re.match(r'#\s+(cfgmenu|perf002)\s+(\S+)\s+(off|on|unset)\s+(\S+)\s*$', ln)
    if mm:
        (doc_cfg if mm.group(1) == 'cfgmenu' else doc_p2).add((mm.group(2), mm.group(3), mm.group(4)))
check('the same CFG-MENU and PERF-002 cases are in the comment above Get-FfxvrFps60Row', doc_cfg == set(CFGMENU_CASES) and doc_p2 == set(PERF002_CASES),
      f'only in pins.py: {sorted((set(CFGMENU_CASES) - doc_cfg) | (set(PERF002_CASES) - doc_p2))}; '
      f'only in paths.ps1: {sorted((doc_cfg - set(CFGMENU_CASES)) | (doc_p2 - set(PERF002_CASES)))}')
m = re.search(r"function Get-FfxvrFps60Row\([^)]*\)\s*\{(.*?)\n\}", paths, re.S)
cg_src = m.group(1) if m else ''
m = re.search(r"function Set-FfxvrFps60RowOff\([^)]*\)\s*\{(.*?)\n\}", paths, re.S)
cs_src = m.group(1) if m else ''
wrappers = all(w in paths for w in ("function Get-FfxvrFps60CfgMenu([string]$Text) { return (Get-FfxvrFps60Row $Text 'CFG-MENU') }",
                                    "function Set-FfxvrFps60CfgMenuOff([string]$Text) { return (Set-FfxvrFps60RowOff $Text 'CFG-MENU') }",
                                    "function Get-FfxvrFps60Perf002([string]$Text) { return (Get-FfxvrFps60Row $Text 'PERF-002') }",
                                    "function Set-FfxvrFps60Perf002Off([string]$Text) { return (Set-FfxvrFps60RowOff $Text 'PERF-002') }"))
# PowerShell's variable names ignore letter case: no local in the two may be called $row (it would be the parameter $Row).
row_local = re.search(r'(?im)(^|[;{]|\bforeach \()\s*\$row\s*(=|\bin\b)', cg_src + cs_src) is not None
check('Get-FfxvrFps60Row / Set-FfxvrFps60RowOff are the functions the Python copy follows; the CFG-MENU and PERF-002 functions call them',
      wrappers and not row_local and 'function Get-FfxvrFps60Row([string]$Text, [string]$Row) {' in paths
      and 'function Set-FfxvrFps60RowOff([string]$Text, [string]$Row) {' in paths and '$r = Get-FfxvrFps60Row $Text $Row' in cs_src and
      all(x in cg_src for x in ("[regex]::Matches($Text, '[^\\r\\n]*(?:\\r\\n|\\n|\\r)|[^\\r\\n]+')", '$ws = [char[]]" `t"', "$close = $t.LastIndexOf([char]']')", "$eq = $t.IndexOf([char]'=')",
                                "if ($t.Length -gt 0 -and $t[0] -eq '[' -and $close -gt 0) {", "$name = $t.Substring(1, $close - 1)",
                                "if ($rowsAt -lt 0 -and [string]::Equals($name, 'rows', [StringComparison]::OrdinalIgnoreCase)) { $inRows = $true; $rowsAt = $i }",
                                "if (-not $inRows -or $keyAt -ge 0) { continue }", "if ($eq -ge 0) { $key = $t.Substring(0, $eq) }",
                                "[string]::Equals($key.Trim($ws), $Row, [StringComparison]::OrdinalIgnoreCase)",
                                "[regex]::Match($v, '^[ \\t]*[+-]?(0[xX][0-9A-Fa-f]+|0[xX]|0[0-7]*|[1-9])')",
                                "if ($n.Success -and -not [regex]::IsMatch($n.Groups[1].Value, '^0[xX]$')) {",
                                "[regex]::IsMatch($n.Groups[1].Value, '^0[xX]?0*$')"))
      and not any(x in cg_src for x in ('0xEF', '0xFEFF', "-eq ';'"))   # no BOM skipped, no comment rule: Windows has neither
      and all(x in cs_src for x in ("if ($r.State -eq 'off') { return [pscustomobject]@{ Text = $Text; Changed = $false; How = 'already' } }",
                                    '$line = "$Row=0"', '$b[$r.KeyAt] = $line', '$b.Insert($at + 1, $line); $e.Insert($at + 1, $e[$at])',
                                    "$b.Add('[rows]'); $e.Add($eol); $b.Add($line); $e.Add($eol)", 'Changed = ($new -cne $Text)'))
      and "Text = [Text.Encoding]::GetEncoding(28591).GetString($bytes); Utf16 = $false" in paths)

check('install-fahrenheit (it empties bin\\): both of its "is it closed" checks include Fahrenheit\'s mod manager and its launcher fhstart',
      read('tools/install-fahrenheit.ps1').count("Assert-FfxvrGameClosed 'Fahrenheit''s files' $closed") == 2
      and "$closed = @($FfxvrModExes) + 'fhstart'" in read('tools/install-fahrenheit.ps1')
      and len(re.findall(r'Assert-FfxvrGameClosed', read('tools/install-fahrenheit.ps1'))) == 2
      and "$own = @('fhmodmgr', 'fhstart')" in paths and '$g = @($n | Where-Object { $own -notcontains $_ })' in paths)

tp = read('tools/install-texture-pack.ps1')
check('install-texture-pack and build-mod write the load order the same way ([IO.File], $FfxvrUtf8, Get-FfxvrLoadOrder; the pack before ffxvr)',
      "$loNew = Get-FfxvrLoadOrder $loNow $Id -Before 'ffxvr'" in tp and 'Get-FfxvrLoadOrder ([IO.File]::ReadAllLines($orderPath, $FfxvrUtf8)) $Id -Remove' in tp
      and tp.count('[IO.File]::WriteAllLines($orderPath, [string[]]$loNew.Lines, $FfxvrUtf8)') == 2
      and '$loNew = Get-FfxvrLoadOrder $loNow $modId' in bm and 'if ($loNew.Changed) { [IO.File]::WriteAllLines($loPath, [string[]]$loNew.Lines, $FfxvrUtf8) }' in bm
      and not re.search(r'(Get|Set|Add)-Content[^\n]*\$(order|loadorder)\b', tp + bm) and '-Encoding ascii' not in tp + bm)
loaders = [rel for rel in ps_files if re.search(r"(?i)'loadorder'", read(rel)) and 'Get-FfxvrLoadOrder' not in read(rel)]
check('every script that names mods\\loadorder goes through Get-FfxvrLoadOrder', loaders == ['tools/install-fahrenheit.ps1'],
      f'{loaders} (install-fahrenheit only makes an empty file when there is none)')
# ---- tools/selftest-paths.ps1: the owner's one-time run of the same tables on Windows PowerShell 5.1
st = read('tools/selftest-paths.ps1')
st_verdict = set(re.findall(r"@\('([^']*)', '(tested|supported|old|untested|unknown)'\)", st))
st_vc = set()
for inst, vers_, want in re.findall(r"@\((\$null|\d), (\$null|'[\d.]+'), '(missing|old|ok)'\)", st):
    st_vc.add(((None, None) if inst == '$null' else (int(inst), None if vers_ == '$null' else vers_.strip("'")), want))
st_lo = {(a, b, c, d == 'yes', e == 'yes') for a, b, c, d, e in
         re.findall(r"@\('(add|remove|before)', '([^']*)', '([^']*)', '(yes|no)', '(yes|no)'\)", st)}
st_path = {(a, b == 'yes') for a, b in re.findall(r"@\('([^']*)', '(yes|no)'\)", st)}
st_cfg = set(re.findall(r"@\('([^']*)', '(off|on|unset)', '([^']*)'\)", st))
st_p2 = set(re.findall(r"@\('perf002', '([^']*)', '(off|on|unset)', '([^']*)'\)", st))
diff = []
for name, got, want in (('the version policy', st_verdict, set(VERDICT_CASES)), ('Visual C++', st_vc, set(VC_CASES)),
                        ('the load order', st_lo, set(LOADORDER_CASES)), ('full path', st_path, set(FULLPATH_CASES)),
                        ('CFG-MENU', st_cfg, set(CFGMENU_CASES)), ('PERF-002', st_p2, set(PERF002_CASES))):
    if got != want:
        diff.append(f'{name}: only in selftest {sorted(map(str, got - want))}, only in pins.py {sorted(map(str, want - got))}')
check('tools/selftest-paths.ps1 runs the same six case tables as pins.py', not diff, '; '.join(diff) or
      f'{len(st_verdict)} + {len(st_vc)} + {len(st_lo)} + {len(st_path)} + {len(st_cfg)} + {len(st_p2)} cases')
st_code = ps_code(st)
check('selftest-paths.ps1 is read-only: it writes, deletes, installs and downloads nothing, and puts FFXVR_FH_DIR back',
      re.search(r'(?i)\b(Set-Content|Add-Content|Out-File|New-Item|Remove-Item|Copy-Item|Move-Item|Rename-Item|Set-ItemProperty|New-ItemProperty|'
                r'Start-Process|Invoke-WebRequest|Invoke-RestMethod|Expand-Archive|winget|WriteAll\w+|AppendAll\w+)\b', st_code) is None
      and '} finally { $env:FFXVR_FH_DIR = $envBefore }' in st and '$envBefore = $env:FFXVR_FH_DIR' in st
      and "Get-FfxvrVcState $raw '14.52.37029'" in st and 'exit $script:StFail' in st
      and 'selftest-paths.ps1' not in pr.split('# ---------------------------------------------------------------- stage')[1])

# ---- tools/run-ffx.ps1 (Play.cmd)
rf = read('tools/run-ffx.ps1')
rf_code = ps_code(rf, ('code', 'sq', 'dq'))
m = re.search(r'^\$ext\s*=\s*([^\n]*)', rf, re.M)
check('run-ffx: the game\'s full path as stage 0\'s argument, from the found Fahrenheit folder',
      "$fh     = Get-FfxvrFh $game" in rf and "$bin    = Join-Path $fh 'bin'" in rf and "$exe    = Join-Path $game 'FFX.exe'" in rf
      and '& .\\fhstage0.exe $exe *>&1 | ForEach-Object' in rf and '..\\..\\FFX.exe' not in rf_code)
check('run-ffx: copies this run\'s crash\\*.log and never a .dmp',
      "$crashDir = Join-Path $fh 'crash'" in rf and "-Filter '*.log'" in rf and '$_.LastWriteTime -ge $startTime' in rf
      and bool(m) and 'dmp' not in m.group(1) and "'*.dmp'" not in rf and "'.dmp'" not in rf)

# ---- tools/check-setup.ps1 (Check setup.cmd)
cs = read('tools/check-setup.ps1')
check('check-setup: Fahrenheit from the finder; a wrong override, an alpha and a missing load-order line are FAILs',
      '$fhAt = Find-FfxvrFh $game' in cs and "Add-CsResult FAIL 'Fahrenheit folder' $fhAt.Error" in cs
      and re.search(r"elseif \(\$i\.Verdict -eq 'old'\) \{\s*\$fhOk = \$false\s*Add-CsResult FAIL 'Version'", cs) is not None
      and "Add-CsResult FAIL 'Load order'" in cs and '-lt 12' not in cs)
check('check-setup: the load order by the installer\'s rule (PASS only for an exact, single ffxvr line and no blank line), read with [IO.File]',
      "$loR = Get-FfxvrLoadOrder ([IO.File]::ReadAllLines($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($lo), $FfxvrUtf8)) 'ffxvr'" in cs
      and re.search(r"if \(\$null -eq \$loR -or -not \$loR\.Had\) \{ Add-CsResult FAIL 'Load order'[^\n]*\n\s*elseif \(\$loR\.Blank\) \{ Add-CsResult FAIL 'Load order'[^\n]*\n"
                    r"\s*elseif \(\$loR\.Untidy\) \{ Add-CsResult FAIL 'Load order'[^\n]*\n\s*else \{ Add-CsResult PASS 'Load order'", cs) is not None
      and not re.search(r'Get-Content[^\n]*\$lo\b', cs))
check('check-setup: the last run\'s FFX-60fps crash says it is the last run\'s (with its time), and is a WARN when the installer runs it',
      "$ran = \"the last run ($($last[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm')), $name)\"" in cs
      and "$rl = 'FAIL'; if ($FromInstaller) { $rl = 'WARN' }" in cs
      and "Add-CsResult $rl 'Run log' \"$ran ended with $code (an access violation) in FFX-60fps" in cs
      and cs.count("'Run log' \"$ran ended") == 6 and "'Run log' \"$name" not in cs
      and len(re.findall(r"Add-CsResult FAIL 'Run log'", cs)) == 0)
check('check-setup: .NET and Visual C++ x86 FAIL, x64 WARN (Get-FfxvrPrereqs)',
      'Get-FfxvrPrereqs (Get-CsProgramFilesX86) (Get-CsProgramFiles64)' in cs
      and re.search(r"elseif \(\$q\.Required\) \{ Add-CsResult FAIL \$q\.Short", cs) is not None
      and re.search(r"else \{ Add-CsResult WARN \$q\.Short", cs) is not None)
check('check-setup: WARN while fhmodmgr runs; INFO for RTSS, Special K and the newest crash log',
      "if ($procs -contains 'fhmodmgr') { Add-CsResult WARN 'Mod manager'" in cs and "Add-CsResult INFO 'RivaTuner (RTSS)'" in cs
      and "Add-CsResult INFO 'Special K'" in cs and "Add-CsResult INFO 'Crash logs'" in cs
      and cs.lower().count('if you have problems') == 2 and 'your user name' in cs
      and cs.count('under another name, such as dxgi.dll or d3d11.dll, is not detected by this check') == 2
      and "Join-Path $game 'SpecialK32.dll'" in cs and re.search(r'^exit \$c\.FAIL\s*$', cs, re.M) is not None)
# The log lines it looks for are the ones our hook guard writes (src/managed/hook_guard.cs) and Fahrenheit 1.0.0 writes
# (its src/core/handles.cs: "MH_CreateHook() failed for", "MH_EnableHook() failed for", "MH_RemoveHook() failed while
# inserting", "Late insertion rejected.").
check('check-setup: hook failures in the last run\'s logs are FAILs (WARN when the installer runs it: they do not count against an install), and its patterns are hook_guard.cs\'s lines',
      r"'(MH_(?:Create|Enable|Remove)Hook\(\) failed[^\r\n]*|Late insertion rejected[^\r\n]*)'" in cs
      and r"'hook ([^\r\n]*?) NOT queued: its first bytes are ([^\r\n,]*)'" in cs
      and r"'do not start with a jump \(the hook is not in\): ([^\r\n]*?)\. Fahrenheit stops'" in cs
      and r"'hook guard: all (\d+) hook targets'" in cs and cs.count("Add-CsResult $hl 'Hooks'") == 3
      and "$hl = 'FAIL'; if ($FromInstaller) { $hl = 'WARN' }" in cs and cs.count("in the last run's log ($run") == 5
      and 'hook {name} NOT queued: its first bytes are {got}, ' in hg
      and 'do not start with a jump (the hook is not in): {list}. Fahrenheit stops' in hg
      and 'hook guard: all {_hg_queued.Count} hook targets' in hg
      and "'core.log'" in cs and "-Filter 'FFXVR*.log'" in cs and 'class FFXVRModule : FhModule' in read('src/managed/module.cs')
      and re.search(r'^namespace FFXVR;', read('src/managed/module.cs'), re.M) is not None)

# ---- the docs say the things a player must know about Fahrenheit 1.0
tc = read('docs/tester-checklist.md')
rm = read('README.md')
need = {
    'packaging/README-zip.md': ['### Updating from an older Fahrenheit', "### Fahrenheit's mod manager", '**F7 and F8.**',
                                "**Fahrenheit's crash logs.**", 'They contain your Windows user name', 'only privately',
                                'Microsoft.VCRedist.2015+.x86', '--architecture x86', 'ffxvr.manifest.json', '$FfxvrFhOverride',
                                'It must be a full path: a drive letter first'],
    'README.md': ['**Updating from FFX VR 0.1.0-alpha.2 or older', '**F7 and F8.**', "**Fahrenheit's mod manager**", '**Crash logs.**',
                  'your Windows user name', 'only\nprivately', 'x86 (32-bit) is required', 'Microsoft.VCRedist.2015+.x86'],
    'docs/tester-checklist.md': ['## Fahrenheit: 1.1.0 recommended, 1.0.x still works', "**Fahrenheit's crash logs.**", 'One can appear without a crash',
                                 'They contain your Windows user name', 'Do not attach a `.dmp` to a public issue', '**F7**'],
    'docs/setup.md': ['## Fahrenheit 1.0.0: what the tools expect', '### History', 'FFXVR_FH_DIR', 'Late insertion', '0xC0000409',
                      '`SpecialK32.dll`', '`Get-FfxvrLoadOrder`'],
    'INSTALL-ALPHA.md': ['Microsoft.DotNet.SDK.11', 'Microsoft.VCRedist.2015+.x86', 'FFXVR_FH_DIR', '**F7**', 'your Windows user name'],
    '.github/ISSUE_TEMPLATE/bug_report.yml': ['your Windows user name', 'Do not attach a `.dmp` file to a public issue'],
    'docs/fahrenheit-1.0.md': ['## Deferred (0.2.x or later)', '## Questions for upstream', '#457', '`fh_dpi_fix`', '`__try`', 'Linux'],
}
miss = [f'{rel}: {s!r}' for rel, items in need.items() for s in items if s not in read(rel)]
check('the docs have the update steps, F7 / F8, the mod manager note and the crash-log privacy note', not miss, '; '.join(miss) or 'ok')
# The update steps from the old Fahrenheit, wherever they are given: each block (from its anchor, about 1100 characters)
# says to delete only fahrenheit\bin, names the new zip, then Install.cmd, Check setup.cmd, Play.cmd, and that the
# player's saves and settings are kept.
blocks = {'packaging/README-zip.md': '### Updating from an older Fahrenheit', 'README.md': '**Updating from FFX VR 0.1.0-alpha.2 or older',
          'docs/tester-checklist.md': '## Fahrenheit: 1.1.0 recommended, 1.0.x still works', 'CHANGELOG.md': '**Updating from 0.1.0-alpha.2 or older:**'}
bad = []
for rel, anchor in blocks.items():
    t = read(rel)
    i = t.find(anchor)
    blk = t[i:i + 1100] if i >= 0 else ''
    for want in ('fahrenheit\\bin', 'nly `bin`', 'Install.cmd', 'Check setup.cmd', 'Play.cmd', 'kept'):
        if want not in blk:
            bad.append(f'{rel}: {want!r}')
    if zip_name not in blk and 'fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip' not in blk:
        bad.append(f'{rel}: the zip\'s name')
check('the update steps (4 places): delete only fahrenheit\\bin, the new zip, Install.cmd, Check setup.cmd, Play.cmd; saves and settings kept',
      not bad, '; '.join(bad) or 'ok')

# ---- docs/exe-analysis.md section 26: the first bytes measured at launch (recorded, not pinned)
rows = {}
for row in (sec.group(0).splitlines() if sec else []):
    cells = [c.strip() for c in row.strip().strip('|').split('|')]
    if len(cells) == 5 and re.fullmatch(r'0x[0-9A-F]{6}', cells[1]) and re.fullmatch(r'0x[0-9A-F]{6}', cells[2]):
        rows[cells[0]] = (int(cells[1], 16), int(cells[2], 16), cells[3])
bad = [f'{k}: {va:#X} - 0x400000 is not {off:#X}' for k, (va, off, b) in rows.items() if va - 0x400000 != off]
bad += [f'{k}: {b!r} is not 8 bytes' for k, (va, off, b) in rows.items() if not re.fullmatch(r'([0-9A-F]{2} ){7}[0-9A-F]{2}', b)]
by_va = {va: b for va, off, b in rows.values()}
bad += [f'{k} {va}: measured {by_va.get(int(va, 16))!r} does not start with the pin {b}' for k, (va, b) in sorted(pins.items())
        if not (by_va.get(int(va, 16)) or '').startswith(b)]
named = {}
for rel in ('src/managed/load_diag.cs', 'src/managed/diag7.cs'):
    for m in re.finditer(r'one\("([^"]+?) (0x[0-9A-F]+)",', read(rel)):
        named[m.group(1)] = int(m.group(2), 16)
bad += [f'{k}: the code names it {named[k]:#X}, the table {va:#X} / {off:#X}' for k, (va, off, b) in rows.items()
        if k in named and named[k] not in (va, off)]
bad += [f'{k}: not a hook name in load_diag.cs / diag7.cs' for k in rows if k not in named]
check('exe-analysis section 26: 16 targets\' first bytes on record; addresses, hook names and the 4 pins agree; the other 12 stay unpinned',
      len(rows) == 16 and not bad and len(pins) == 4, '; '.join(bad) or f'{len(rows)} rows')

# ---- od-sword2 (19 Dec 2026): the overdrive sword keeps its grip; the hits are measured on it as drawn.
# The logic's own test is tests/odsword/run.sh (g++ on the pure headers; this script runs no compiler).
ods_h, wpnh_h, wh_cs, native = read('src/native/ffxvr_odsword.h'), read('src/native/ffxvr_wpnh.h'), read('src/managed/weapon_hands.cs'), read('src/native/ffxvr_native.cpp')
gone = [w for w in ('ods::force', 'ods::Turn', 'line_tidus', 'line_auron', 'g_wpnh_turn', 'sword_src', 'blade_src')
        if any(re.search(r'\b' + re.escape(w) + r'\b', re.sub(r'//[^\n]*', '', read(rel)))
               for rel in ('src/native/ffxvr_native.cpp', 'src/native/ffxvr_odgest.h', 'src/native/ffxvr_odtarget.h', 'src/native/ffxvr_odvis.h'))]
gone += [w for w in ('inline bool force(', 'struct Turn') if w in ods_h]
check('od-sword2: nothing turns the sword in an overdrive window (force, Turn and the two old lines are gone from the code)', not gone, ', '.join(gone) or 'ok')


def seed_rows(text, start, pat):
    i = text.find(start)
    return [[float(x.rstrip('f').rstrip('.')) for x in re.findall(r'-?\d+(?:\.\d*)?f?', m)] for m in re.findall(pat, text[i:i + 1400])] if i >= 0 else []


nat = seed_rows(wpnh_h, 'constexpr float k_seed[k_chr_n][7]', r'\{([^{}]+)\},')
man = seed_rows(wh_cs, 'float[][] k_wh_seed', r'new\[\] \{([^{}]+)\},')
check('od-sword2: the grip seeds agree in ffxvr_wpnh.h and weapon_hands.cs (7 characters, 7 numbers), Tidus c -94',
      len(nat) == 7 and nat == man and all(len(r) == 7 for r in nat) and nat[0][5] == -94.0, f'native {nat[:1]} managed {man[:1]}')
flags_n = dict(re.findall(r'\b(F_[A-Z]+) = (\d+)', wpnh_h))
flags_m = dict(re.findall(r'\bk_whf_([a-z]+) = (\d+)', wh_cs))
check('od-sword2: the push flags agree (F_SWORD 8, F_LINE 64) and the ABI numbers are equal in both DLLs',
      flags_n.get('F_SWORD') == '8' and flags_n.get('F_LINE') == '64' and all(flags_n.get('F_' + k.upper()) == v for k, v in flags_m.items()) and len(flags_m) == 7
      and re.search(r'FFXVR_ABI = (\d+)', native) and any(re.search(r'k_abi\s*=\s*' + re.search(r'FFXVR_ABI = (\d+)', native).group(1) + r'\b', read(os.path.join('src/managed', f)))
                                                           for f in os.listdir(os.path.join(ROOT, 'src', 'managed')) if f.endswith('.cs')),
      f'native {flags_n} managed {flags_m}')
check('od-sword2: the unit test and its runner are there (tests/odsword/run.sh: g++ on the pure headers)',
      os.path.isfile(os.path.join(ROOT, 'tests', 'odsword', 'odsword_test.cpp')) and 'g++' in read('tests/odsword/run.sh'))

# ---- od-sword2 round 5 (19 Dec 2026): the still of Auron's Bushido window gets the live scene (ffxvr_odstill.h).
# The rule's own tests are in tests/odsword (the census frames replayed). Here: the setting is the same on both sides.
od_cs, odst_h = read('src/managed/od_gest.cs'), read('src/native/ffxvr_odstill.h')
check("od-sword2 round 5: od_bushido_live is on by default in both DLLs and travels as ffxvr_odg_set's flag 64 = off (no ABI change); it is in setup.md",
      'static bool g_odst_setting = true;' in native and 'g_odst_setting = (flags & 64) == 0;' in native
      and 'private bool _od_bushido_live = true;' in od_cs and '(_od_bushido_live ? 0 : 64)' in od_cs and 'case "od_bushido_live"' in od_cs
      and 'od_bushido_live={(_od_bushido_live ? 1 : 0)}' in od_cs and 'ui_check("od_bushido_live"' in od_cs and '| `od_bushido_live` | 1 |' in read('docs/setup.md'))
check("od-sword2 round 5: the draw hook calls odst_draw only under the gate, and round 4's limit-plates rule for Auron is gone",
      'if (g_odst_on) odst_draw(idx);' in native and 'inline int judge(const Pass& p, const Track& t, const Input& in)' in odst_h
      and 'plates_hide_auron' not in native + read('src/native/ffxvr_odbar.h') and 'g_odt_bg_hidden' not in native)

# ---------------------------------------------------------------------------------------------------------------------
# fh-compliance (0.2.0-alpha.1): Fahrenheit 1.0's rules for mod authors (its docs/guides/guide-error-reporting.md,
# guide-distribution.md, guide-compat.md; docs/design/install-structure.md, mod-structure.md). docs/fahrenheit-1.0.md,
# "Fahrenheit's rules for mod authors", says what was done.
# ---------------------------------------------------------------------------------------------------------------------
print()
print("fh-compliance: Fahrenheit's rules for mod authors")

# ---- A. ffxvr.pdb ships, with no personal path in it
im = read('packaging/install-mod.ps1')
vcx = read('src/native/ffxvr_native.vcxproj')
m = re.search(r'\$mgdFiles\s*=\s*@\(([^)]*)\)', pr)
check('A: the release zip ships ffxvr.pdb (package-release $mgdFiles) and Install.cmd installs it (install-mod $files)',
      bool(m) and '"$modId.pdb"' in m.group(1) and re.search(r"\$files = @\('ffxvr\.dll', 'ffxvr\.pdb',", im) is not None
      and "'ffxvr.pdb'" in read('tools/check-setup.ps1'))
check('A: ffxvr.csproj maps the repository to /_/ (PathMap from the repository root) and writes no Source Link table',
      re.search(r"<FfxvrRepoRoot>\$\(\[System\.IO\.Path\]::GetFullPath\('\$\(MSBuildThisFileDirectory\)\.\.\\\.\.\\'\)\)</FfxvrRepoRoot>", csproj) is not None
      and '<PathMap>$(FfxvrRepoRoot)=/_/</PathMap>' in csproj and '<EnableSourceLink>false</EnableSourceLink>' in csproj)
check('A: the native DLL names only its pdb\'s file name (/PDBALTPATH:%_PDB%)', '/PDBALTPATH:%_PDB%' in vcx)
# ---- A2 (0.2.0-alpha.2). ffxvr_native.pdb ships too, built so that it names no folder of the builder's PC
bm = read('tools/build-mod.ps1')
pub2 = read('tools/publish-release.ps1')
check('A2: ffxvr_native.pdb ships: package-release stages it and lets it into ffxvr.zip, publish-release needs it, install-mod and build-mod copy it, check-setup looks for it in the zip',
      "Copy-Item -LiteralPath $natPdb -Destination $modDst" in pr and "$mmAllowed = @($mgdFiles + @('ffxvr_native.dll', 'ffxvr_native.pdb', 'openxr_loader.dll'))" in pr
      and "'mod/ffxvr/ffxvr_native.pdb'" in pub2 and "$pdbs = @(($root + 'mod/ffxvr/ffxvr.pdb'), ($root + 'mod/ffxvr/ffxvr_native.pdb'))" in pub2
      and re.search(r"\$files = @\('ffxvr\.dll', 'ffxvr\.pdb', [^)]*'ffxvr_native\.dll', 'ffxvr_native\.pdb', 'openxr_loader\.dll'\)", im) is not None
      and "if (Test-Path -LiteralPath $natPdb) { Copy-Item -LiteralPath $natPdb -Destination $dest -Force -ErrorAction Stop }" in bm
      and "'ffxvr_native.dll', 'ffxvr_native.pdb', 'openxr_loader.dll', 'ffxvr.manifest.json')" in read('tools/check-setup.ps1'))
check('A2: the native project maps the repository root to /_/ (/pathmap from $(FfxvrRepoRoot), the include path from it too), embeds no manifest, and has no /Brepro (k_build_info shows __DATE__)',
      "<FfxvrRepoRoot>$([System.IO.Path]::GetFullPath('$(MSBuildProjectDirectory)\\..\\..\\'))</FfxvrRepoRoot>" in vcx
      and '<AdditionalOptions>"/pathmap:$(FfxvrRepoRoot)=/_/" %(AdditionalOptions)</AdditionalOptions>' in vcx
      and '$(FfxvrRepoRoot)_ext\\openxr\\headers\\include' in vcx and '<GenerateManifest>false</GenerateManifest>' in vcx
      and not re.search(r'(?i)[/-]Brepro|d1trimfile|experimental:deterministic', re.sub(r'<!--.*?-->', '', vcx, flags=re.S))
      and '__DATE__' in native)
check('A2: build-mod builds the native project through a drive letter of its own (subst, taken away in a finally), never through a PowerShell drive; -Rebuild; package-release builds with -NoDeploy -Rebuild',
      '& $substExe "${letter}:" $proj 2>&1' in bm and '& $substExe $substDrive /D 2>&1 | Out-Null' in bm
      and bm.find('} finally {\n    if ($substDrive) {') > bm.find('& $msbuild $natProj $natTarget') > 0
      and '$natProj = "${letter}:\\src\\native\\ffxvr_native.vcxproj"' in bm and '[IO.File]::Exists("${letter}:\\src\\native\\ffxvr_native.vcxproj")' in bm
      and "$natTarget = if ($Rebuild) { '/t:Rebuild' } else { '/t:Build' }" in bm and 'param([switch]$NoDeploy, [switch]$Rebuild)' in bm
      and "-File (Join-Path $PSScriptRoot 'build-mod.ps1') -NoDeploy -Rebuild" in pr)
check('A2: the scan reads an MSVC pdb\'s streams whole (Get-MsfStreamBytes; one it cannot read stops the package), looks for the repository\'s folder in our files, keeps the path-part checks to portable pdbs, and lists the folders the native pdb names',
      'function Get-MsfStreamBytes([byte[]]$B)' in pr and '$msf = Get-MsfStreamBytes $bytes' in pr and "an MSVC pdb whose streams could not be read" in pr
      and "$ourBins = @(\"$modId.dll\", \"$modId.pdb\", 'ffxvr_native.dll', 'ffxvr_native.pdb')" in pr
      and 'foreach ($p in $repoForms)' in pr and "Get-PathForms ($repoDir + '\\')" in pr
      and "[Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ceq 'BSJB'" in pr and 'folders named in it' in pr)
check('A: package-release refuses a personal path in any file of the mod folder ($env:USERPROFILE, \\Users\\, the pdb\'s path parts, the CodeView path)',
      '$env:USERPROFILE' in pr and "[regex]::Matches($t, '(?i)(?:[A-Za-z]:)?[\\\\/]Users[\\\\/]" in pr and '$([char]5)Users' in pr
      and "'RSDS" in pr and '$pathHits.Count -gt 0' in pr and 'a personal path is in the mod' in pr
      and 'WARNING: {0} contains {1}' not in pr)
check('A: the scan looks for a non-ASCII user folder in its UTF-8 form too, and for the user folder\'s name as a pdb path part only from 4 letters (a shorter one matches by chance)',
      "$l1.GetString([Text.Encoding]::UTF8.GetBytes($p))" in pr and 'foreach ($p in $profileForms)' in pr
      and '$leafPartCheck = $profileLeaf -and $profileLeaf.Length -ge 4' in pr and 'if ($leafPartCheck) {' in pr)

# ---- B. our own crash reporting is developer-only (guide-error-reporting: no SEH / VEH or error reporting of a mod's own)
crash_cs, logging_cs, menu_cs, mod_cs = read('src/managed/crash_log.cs'), read('src/managed/logging.cs'), read('src/managed/menu.cs'), read('src/managed/module.cs')
init_body = mod_cs[mod_cs.find('public override bool init('):mod_cs.find('private void load_native(')]
check('B: the managed last words are subscribed only with diag_crash_lastwords=1 (default 0), and only after the settings are read',
      'private bool _diag_crash_lastwords = false;' in crash_cs
      and re.search(r'private void crash_log_install\(\) \{\s*if \(!_diag_crash_lastwords\) return;', crash_cs) is not None
      and init_body.count('crash_log_install();') == 1 and 0 <= init_body.find('settings_load(mod_context, global_state_file);') < init_body.find('crash_log_install();') < init_body.find('load_native(')
      and sum(s.count('UnhandledException +=') + s.count('FirstChanceException +=') for s in (read(os.path.join('src/managed', f)) for f in os.listdir(os.path.join(ROOT, 'src', 'managed')) if f.endswith('.cs'))) == 2)
check('B: diag_crash_lastwords is an ini key, a Developer checkbox ("next launch", a tooltip naming Fahrenheit\'s crash logs) and a launch key',
      'case "diag_crash_lastwords": pb(k, v, ref _diag_crash_lastwords); break;' in mod_cs
      and 'diag_crash_lastwords={(_diag_crash_lastwords ? 1 : 0)}' in mod_cs
      and re.search(r'ui_check\("diag_crash_lastwords", "[^"]*developers only[^"]*", ref _diag_crash_lastwords, UiTag\.NextLaunch,\s*"[^"]*Fahrenheit\'s own crash logs', logging_cs) is not None
      and 'crash_lw = _diag_crash_lastwords,' in menu_cs and 'if (now.crash_lw != at.crash_lw) p.Add("diag_crash_lastwords");' in menu_cs
      and '"diag_crash_lastwords"' in menu_cs.split('k_dev_keys')[1][:2000])
check('B: the native last words travel as ffxvr_log_config bit 2 (the launch value, before ffxvr_init) and ffxvr_init installs them only then',
      '(_nl_at.crash_lw ? 2 : 0)' in logging_cs and 'key = v | (cap << 2)' in logging_cs
      and 'static volatile LONG g_crash_lw = 0;' in native and 'InterlockedExchange(&g_crash_lw, (flags & 2) != 0 ? 1 : 0);' in native
      and len(re.findall(r'(?<!void )\bcrash_hooks_install\(\);', native)) == 1 and 'if (g_crash_lw) crash_hooks_install();' in native)
src_all = ''.join(read(os.path.join(dp, fn).replace(ROOT + os.sep, '')) for dp, _, fs in os.walk(os.path.join(ROOT, 'src'))
                  for fn in fs if fn.endswith(('.cpp', '.h', '.cs')) and 'third_party' not in dp)
check('B: no SetUnhandledExceptionFilter, AddVectoredExceptionHandler or AddVectoredContinueHandler anywhere in src',
      re.search(r'SetUnhandledExceptionFilter|AddVectored(Exception|Continue)Handler', src_all) is None)
check('B: the six __try blocks are left for their own round (exactly 6, in ffxvr_native.cpp only) and the comment says they are to go',
      len(re.findall(r'__except\s*\(', native)) == 6 and not any('__except' in read(os.path.join('src/native', f)) for f in os.listdir(os.path.join(ROOT, 'src', 'native')) if f.endswith(('.h',)) or f in ('ffxvr_xr.cpp', 'ffxvr_hands.cpp'))
      and 'They are not "fine" because stage 0 sees the fault first' in native)
check("B: tools\\set-logging.ps1 -Profile Release turns diag_crash_lastwords off ($FfxvrDiagKeys)",
      re.search(r"diag_crash_lastwords = @\{ Release = '0'; Verbose = \$null; Dev = '1' \}", paths) is not None and 'if (_diag_crash_lastwords) on.Add("diag_crash_lastwords");' in logging_cs)
ext = []
for rel in old_scan + ['CHANGELOG.md', 'docs/fahrenheit-1.0.md', 'docs/design-notes.md'] + glob_rel('src/managed', '.cs'):
    for n, ln in enumerate(read(rel).splitlines(), 1):
        if '--extdbg' in ln and not re.search(r'(?i)never|must not|do not|not use|turns stage 0', ln):
            ext.append(f'{rel}:{n}')
check('B: nothing advises --extdbg (a line that names it also says never / must not)', not ext, ', '.join(ext) or 'none')

# ---- C. our logs in Fahrenheit's per-session logs folder (install-structure.md "logs"; its src/core/paths.cs, module.cs)
ld_cs = read('src/managed/log_dir.cs')
native_code = re.sub(r'//[^\n]*', '', native)
logs_native = ['ffxvr_diag.log', 'ffxvr_native.log', 'ffxvr_trace.log', 'ffxvr_stacks.log', 'ffxvr_cbdump_%02d.txt']
bad = [n for n in logs_native if not re.search(r'L"%s\\\\' + re.escape(n) + r'", log_dir\(\)', native_code)]
bad += [n for n in logs_native + ['ffxvr_frame_auto.log', 'ffxvr_frame.log'] if re.search(r'L"%s\\\\' + re.escape(n) + r'", g_dir\b', native_code)]
check('C: the native logs are written into log_dir() (Fahrenheit\'s session folder, else the mod folder), the frame census too; no .prev.log',
      not bad and 'L"%s\\\\%s", log_dir(), g_frame_dest_live == FD_AUTO ? L"ffxvr_frame_auto.log" : L"ffxvr_frame.log"' in native_code
      and 'prev.log' not in native_code and 'const wchar_t* log_dir() { return g_log_dir_state == 1 ? g_log_dir : g_dir; }' in native,
      ', '.join(bad) or 'ok')
check('C: the captures go into log_dir() since ABI 81 (the session\'s logs folder, else the mod folder): the BMP / DDS dumps and the bone captures; none into g_dir',
      re.search(r'L"%s\\\\%ls", log_dir\(\), name\)', native_code) is not None and 'L"%s\\\\ffxvr_bones_%d.bin", log_dir()' in native_code
      and 'L"%s\\\\%s", log_dir(), name)' in native_code and 'L"%s\\\\ffxvr_bones_seq.bin", log_dir()' in native_code
      and not re.search(r'L"%s\\\\(%ls|%s|ffxvr_bones_[^"]*)", g_dir\b', native_code))
check('C: ffxvr_log_dir (ABI 80) takes the folder once, before the first line; a line before it settles on the mod folder and says so',
      'extern "C" __declspec(dllexport) int ffxvr_log_dir(const wchar_t* dir)' in native
      and 'if (g_log_dir_state != 0 || g_log_state != 0) return -1;' in native
      and 'const bool early = InterlockedCompareExchange(&g_log_dir_state, 2, 0) == 0;' in native
      and 'this line came before the mod named Fahrenheit\'s session logs folder' in native and 'constexpr int FFXVR_ABI = 84;' in native)
ln_body = mod_cs[mod_cs.find('private void load_native('):mod_cs.find('private void clear_native_fns(')]
after_ok = ln_body[ln_body.find('_native_ok = true;'):]
check('C: managed finds the folder at init before loading the native DLL, and gives it to the DLL as the first call after the ABI check',
      0 <= init_body.find('log_dir_find(mod_context);') < init_body.find('load_native(mod_context);')
      and re.match(r'_native_ok = true;\s*log_dir_push\(mod_context\.Paths\.ModDir\.FullName\);', after_ok) is not None
      and '_fn_log_dir = (delegate* unmanaged[Cdecl]<char*, int>)req("ffxvr_log_dir");' in mod_cs and '_fn_log_dir = null;' in mod_cs
      and 'const int k_abi = 84;' in mod_cs)
check('C: the session folder is the newest logs\\yyyyMMdd_HHmmss (UTC) holding our module log, not older than the game process',
      'string mine = _module_type_name + ".log";' in ld_cs and '"yyyyMMdd_HHmmss"' in ld_cs and 'AssumeUniversal' in ld_cs
      and 'mod_context.Paths.ModDir.Parent?.Parent?.FullName' in ld_cs and 'Path.Join(fh, "logs")' in ld_cs
      and 'Process.GetCurrentProcess().StartTime.ToUniversalTime()' in ld_cs
      and "$FfxvrModuleLog = 'FFXVR.FFXVRModule.log'" in paths and 'class FFXVRModule : FhModule' in mod_cs)
check('C: the developer last-words lines reach native only after ffxvr_log_dir answered (they are process-wide; ffxvr_diag_line is bound before the ABI check)',
      'if (_fn_diag_line == null || _log_dir_used.Length == 0) return;' in crash_cs and '_log_dir_used = r == 1 ? _log_dir : mod_dir;' in ld_cs)
check('C: a session folder named after "now" is never taken (an older session from a time the clock was ahead), in log_dir.cs and in the tools',
      'DateTime hi = DateTime.UtcNow.AddSeconds(2);' in ld_cs and 'if (t < lo || t > hi) { stale = Path.GetFileName(d); continue; }' in ld_cs
      and '$s.TimeUtc -ge $SinceUtc -and $s.TimeUtc -le $hi' in paths)
# The session folder's name as a time: a Python copy of Get-FfxvrLogSessionTime run over the case table written next to it
# in tools/paths.ps1, which tools/selftest-paths.ps1 also runs.
import datetime as _dt


def session_time(name):
    if not re.fullmatch(r'\d{8}_\d{6}', name):
        return 'none'
    try:
        return _dt.datetime.strptime(name, '%Y%m%d_%H%M%S').strftime('%Y-%m-%d %H:%M:%S')
    except ValueError:
        return 'none'


SESS_CASES = [('20261220_134501', '2026-12-20 13:45:01'), ('20270101_000000', '2027-01-01 00:00:00'), ('notes', 'none'),
              ('20261220_134501_2', 'none'), ('20261220_1345', 'none'), ('20261340_000000', 'none'), (' 20261220_134501', 'none'),
              ('2026122_1345011', 'none')]
fn_src = paths[paths.find('function Get-FfxvrLogSessionTime'):paths.find('function Get-FfxvrLogSessions')]
cmt = paths[paths.find("# A session folder's name as its time"):paths.find('function Get-FfxvrLogSessionTime')]
in_cmt = re.findall(r"'([^']*)'\s+(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d|none)", cmt)
st_src = read('tools/selftest-paths.ps1')
in_st = re.findall(r"@\('([^']*)', '(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d|none)'\)", st_src[st_src.find('$sessCases'):])
bad = [f'{c!r}: {session_time(c)} vs {w}' for c, w in SESS_CASES if session_time(c) != w]
check(f'C: Get-FfxvrLogSessionTime over {len(SESS_CASES)} cases; the same table in paths.ps1\'s comment and in selftest-paths.ps1',
      not bad and sorted(in_cmt) == sorted(SESS_CASES) and sorted(in_st) == sorted(SESS_CASES)
      and "-notmatch '^\\d{8}_\\d{6}$'" in fn_src and "'yyyyMMdd_HHmmss'" in fn_src and 'AdjustToUniversal' in fn_src,
      '; '.join(bad) or f'{len(in_cmt)} in the comment, {len(in_st)} in the selftest')
check('C: run-ffx names this run\'s session folder (Get-FfxvrLogSession since the run started) and zips it into logs\\',
      "$sess = Get-FfxvrLogSession $fh ($startTime.ToUniversalTime().AddSeconds(-2))" in rf
      and '[IO.Compression.ZipFile]::CreateFromDirectory($sess.Dir, $sessZip' in rf and '-fahrenheit-logs-' in rf)
check('C: check-setup reads the newest session in which FFX VR ran (Get-FfxvrLogSession), its module log and ffxvr_diag.log, and names it',
      '$sessR = Get-FfxvrLogSession $fh' in cs and '@($FfxvrModuleLog, $FfxvrDiagLog) -contains $_.Name' in cs
      and "Add-CsResult INFO 'Session logs'" in cs)
prev = [f'{rel}:{n}' for rel in player_docs for n, ln in enumerate(read(rel).splitlines(), 1)
        if 'prev.log' in ln and not re.search(r'(?i)\bno `?\.prev\.log|is gone', ln)]   # (saying it is gone is fine)
check('C: the player docs no longer send people to ffxvr_diag.prev.log or the mod folder for the logs; they say to zip the session folder',
      not prev and all('fahrenheit-logs' in read(rel) for rel in ('README.md', 'packaging/README-zip.md', 'docs/tester-checklist.md',
                                                                  'INSTALL-ALPHA.md', '.github/ISSUE_TEMPLATE/bug_report.yml')),
      ', '.join(prev) or 'ok')

# ---- D. RivaTuner, Special K and administrator: guide-compat's advice, in our words
check('D: check-setup gives RivaTuner\'s Detours setting and Special K\'s crash-handler setting (and UnX), and FAILs a RUNASADMIN compatibility flag',
      '"Use Microsoft Detours API hooking" turned on' in cs and "crash handler to be off for the game (UseCrashHandler" in cs and 'not the old UnX' in cs
      and r"'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'" in cs
      and r"'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'" in cs
      and "-match '(?i)\\bRUNASADMIN\\b'" in cs and "Add-CsResult FAIL 'Run as admin'" in cs and "(Join-Path $fh 'bin\\fhstage0.exe')" in cs)
miss = [f'{rel}: {s}' for rel in ('docs/setup.md', 'packaging/README-zip.md')
        for s in ('Use Microsoft Detours API hooking', 'UseCrashHandler', 'Run this program as an administrator') if s not in read(rel)]
check('D: setup.md and the zip\'s README give the same three pieces of advice (the main README leaves it to them)', not miss, '; '.join(miss) or 'ok')

# ---- E. a zip Fahrenheit's mod manager installs (guide-distribution: {MOD_ID}.zip with one {MOD_ID} folder; the manager
# unzips, takes the top folder, reads its *.manifest.json and copies it to mods\<Id>: its src/modmgr/src/manager.cs)
pub = read('tools/publish-release.ps1')
tpl = read('.github/release-template.md')
check('E: package-release zips mod\\ffxvr\\ with its folder at the top into ffxvr.zip (+ .sha256), after the manifest Id, allowlist and Fahrenheit-file guards',
      '$mmName = "$modId.zip"' in pr and '[IO.Compression.ZipFile]::CreateFromDirectory($modDst, $mmZip, [IO.Compression.CompressionLevel]::Optimal, $true)' in pr
      and '"$($mf.Id)" -cne $modId' in pr and "$mmAllowed = @($mgdFiles + @('ffxvr_native.dll', 'ffxvr_native.pdb', 'openxr_loader.dll'))" in pr
      and "Fahrenheit[^\\\\/]*|Hexa\\.NET" in pr and '$mmTop.Count -ne 1 -or $mmTop[0] -cne $modId' in pr
      and 'Set-Content -Path "$mmZip.sha256"' in pr
      and pr.find('$mmAllowed -notcontains $rel') < pr.find('[IO.Compression.ZipFile]::CreateFromDirectory($root, $zip'))
check('E: publish-release checks ffxvr.zip against the player zip\'s mod folder, attaches it, and lets ffxvr.pdb and ffxvr_native.pdb (only) into the player zip',
      "$mmZip = Join-Path $dist 'ffxvr.zip'" in pub and '$assets = @($zip, "$zip.sha256", $mmZip, "$mmZip.sha256")' in pub
      and "($_ -match '\\.pdb$' -and $pdbs -notcontains $_)" in pub and "'mod/ffxvr/ffxvr.pdb'" in pub
      and "[paste from ffxvr.zip.sha256]" in tpl and 'ffxvr.zip.sha256' in tpl)
miss = [rel for rel in ('README.md', 'packaging/README-zip.md', 'docs/release.md', '.github/release-template.md') if '`ffxvr.zip`' not in read(rel)]
check('E: README, the zip\'s README, release.md and the release notes name ffxvr.zip and say it skips Install.cmd\'s checks',
      not miss and 'Check setup.cmd' in read('packaging/README-zip.md').split("### Fahrenheit's mod manager")[1][:1500]
      and 'no `ffxvr.ini`' in read('docs/release.md'), ', '.join(miss) or 'ok')

# ---------------------------------------------------------------------------------------------------------------------
# settings-state (0.2.0-alpha.1): the settings in Fahrenheit's global state file (its docs/design/state.md; src/core/paths.cs
# get_for_module, src/core/mods.cs initialize). docs/design-notes.md, "Settings in Fahrenheit's global state file".
# ---------------------------------------------------------------------------------------------------------------------
print()
print("settings-state: the settings in Fahrenheit's global state file")
ss_cs = read('src/managed/settings_state.cs')
mod_cs = read('src/managed/module.cs')
init_body = mod_cs[mod_cs.find('public override bool init('):mod_cs.find('private void load_native(')]
cs_all = {rel: read(rel) for rel in glob_rel('src/managed', '.cs')}


def cs_code(text):
    """C# with // comments and /// docs blanked (string literals kept)."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, head):
    """The text of the method whose declaration starts with head, up to its matching closing brace."""
    i = text.find(head)
    if i < 0:
        return ''
    j = text.find('{', i)
    depth = 0
    for k in range(j, len(text)):
        if text[k] == '{':
            depth += 1
        elif text[k] == '}':
            depth -= 1
            if depth == 0:
                return text[i:k + 1]
    return ''


gs_open = body_of(ss_cs, 'private string? gs_open(')
gs_write = body_of(ss_cs, 'private void gs_write_all(')
gs_mig = body_of(ss_cs, 'private int gs_migrate(')
s_load = body_of(mod_cs, 'private void settings_load(')
s_write = body_of(mod_cs, 'private bool settings_write(')
s_reload = body_of(mod_cs, 'private void settings_reload_check(')
check('settings: init hands Fahrenheit\'s global state stream to settings_load, which reads the settings only through it (gs_open)',
      init_body.count('settings_load(mod_context, global_state_file);') == 1
      and 'string? raw = gs_open(global_state_file);' in s_load and 'File.' not in cs_code(s_load)
      and '_gs_fh = global_state_file;' in gs_open and '_gs = new FileStream(_gs_fh.SafeFileHandle, FileAccess.ReadWrite, 1);' in gs_open)
check('settings: saving rewrites the global state file in place (one padded write from 0, SetLength, Flush(true)); a hand edit still wins',
      'gs_write_all(gs_compose(text));' in s_write and 'if (now_all != _gs_all) { _ini_next_check = 0; return false; }' in s_write
      and re.search(r'fs\.Seek\(0, SeekOrigin\.Begin\);\s*fs\.Write\(w, 0, w\.Length\);\s*fs\.SetLength\(b\.Length\);\s*fs\.Flush\(true\);', gs_write) is not None
      and "w[i] = (byte)'\\n';" in gs_write and 'gs_read(out string all, out string err)' in s_reload and 'File.' not in cs_code(s_write + s_reload))
closes = [f'{rel}: {m.group(0)}' for rel, t in cs_all.items() for m in re.finditer(r'_gs(_fh)?(\!|\?)?\.(Dispose|Close)\(|using\s*\(?\s*(var\s+\w+\s*=\s*)?_gs', cs_code(t))]
check('settings: the global state stream is never closed or disposed (Fahrenheit never reopens it: state.md)', not closes, ', '.join(closes) or 'ok')
check('settings: the content is the old ini text under a [settings] header; a later section is kept and written back',
      'private const string k_gs_section = "[settings]";' in ss_cs and 'string s = k_gs_section + "\\n" + settings;' in ss_cs
      and 'if (_gs_rest.Length > 0) s += (s.EndsWith(\'\\n\') ? "" : "\\n") + _gs_rest;' in ss_cs
      and 'string on_disk = gs_split(all, out _gs_rest);' in s_reload and 'string raw = gs_split(all, out _gs_rest);' in gs_open)
# The migration: written, read back, then renamed (never deleted, never over a file); a damaged file copied aside, never over one
i_w, i_rb, i_mv = gs_mig.find('gs_write_all(gs_compose(text));'), gs_mig.find('if (gs_split(back, out _).TrimEnd('), gs_mig.find('File.Move(ini, moved);')
check('settings: the old ffxvr.ini is moved in once: written, read back, then RENAMED to ffxvr.ini.migrated (or -<time>); nothing deletes it',
      0 <= i_w < i_rb < i_mv and 'string moved = ini + ".migrated", how;' in gs_mig and 'if (File.Exists(moved)) moved = ini + ".migrated-" + gs_stamp();' in gs_mig
      and 'return -2;' in gs_mig[:i_mv] and 'if (ini_kv(raw).Count > 0) { gs_old_ini_note(); return raw; }' in gs_open
      and not any(re.search(r'File\.Delete\([^)]*ini|File\.Move\(ini, [^,)]*,\s*true', cs_code(t)) for t in cs_all.values())
      and 'File.Delete' not in cs_code(ss_cs))
check('settings: a damaged state file is copied aside as <file>.bad (CreateNew: never over a file) before anything is written; no copy, no saving',
      'new FileStream(bad, FileMode.CreateNew, FileAccess.Write, FileShare.None)' in ss_cs
      and re.search(r'if \(gs_damaged\(all\)\) \{\s*if \(!gs_set_aside\(bytes, .*?\)\) \{ _gs_hold = true; return null; \}', gs_open) is not None
      and gs_open.find('gs_set_aside(') < gs_open.find('gs_migrate(') and '_settings_ok = !_gs_hold;' in s_load)
check('settings: the migration and the other notes reach ffxvr_diag.log (diag_note_add) as well as the module log',
      gs_mig.count('diag_note_add(') >= 2 and 'diag_note_add(m);' in gs_mig
      and 'if (mig.Length > 0) diag_note_add(mig);' in mod_cs and '_ini_diag_note = mig.Length > 0 ? mig : null;' not in mod_cs)
ini_lits = [(rel, n) for rel, t in cs_all.items() for n, ln in enumerate(cs_code(t).splitlines(), 1) if '"ffxvr.ini' in ln]
check('settings: no managed code path writes ffxvr.ini (its name is only in settings_state.cs, for the read and the rename)',
      all(rel == 'src/managed/settings_state.cs' for rel, _ in ini_lits) and len(ini_lits) == 2
      and not any(re.search(r'\.tmp"|\.bak"|bak-keep', cs_code(t)) for t in cs_all.values()),
      ', '.join(f'{r}:{n}' for r, n in ini_lits))
check('settings: the native DLL reads no settings file (values only come pushed from managed); the ABI is 84 (cinema-subs\' ffxvr_screen3d_text; 83: cinema-grab\'s ffxvr_cinema_grab_set / _poll; 82: issues-67\'s ffxvr_ui_set; 81: fh-polish\'s ffxvr_data_dir)',
      not re.search(r'ffxvr\.ini|GetPrivateProfile|FFXVR\.FFXVRModule', native_code) and 'constexpr int FFXVR_ABI = 84;' in native)
# The tools: one helper; nothing builds ffxvr.ini's path but it
tools_ps = [f for f in ps_files if f != 'tools/paths.ps1']
own_ini = []
for rel in tools_ps:
    code = ps_code(read(rel), ('code', 'sq', 'dq'))
    for n, ln in enumerate(code.splitlines(), 1):
        if re.search(r"'ffxvr\.ini'|ffxvr\.ini['\"]\s*\)", ln):
            own_ini.append(f'{rel}:{n}')
users = ['tools/set-logging.ps1', 'tools/check-setup.ps1', 'tools/run-ffx.ps1', 'packaging/install-mod.ps1']
check('settings: set-logging, check-setup, run-ffx and install-mod find the settings through Get-FfxvrSettingsFile; no tool names ffxvr.ini\'s path itself',
      not own_ini and all('Get-FfxvrSettingsFile $fh' in read(rel) for rel in users),
      ', '.join(own_ini) or 'ok')
gsf = paths[paths.find('function Get-FfxvrSettingsFile'):paths.find('function Get-FfxvrDiagOn')]
check("settings: Get-FfxvrSettingsFile names <fh>\\state\\global\\ffxvr\\FFXVR.FFXVRModule (our module's full type name) and returns the old ini only for kind 'ini'",
      "$FfxvrModuleType = 'FFXVR.FFXVRModule'" in paths and 'namespace FFXVR;' in mod_cs and 'class FFXVRModule : FhModule' in mod_cs
      and "[IO.Path]::Combine($Fh, 'state', 'global', 'ffxvr', $FfxvrModuleType)" in gsf
      and "if ($o.Kind -eq 'ini') { $o.Path = $ini;" in gsf and 'Read-FfxvrSettingsText $state' in gsf
      and '[IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete' in paths and not re.search(r'(?i)WriteAll|Set-Content|Out-File|Copy-Item|Move-Item|Remove-Item', ps_code(gsf)))
sl = read('tools/set-logging.ps1')
check('settings: set-logging refuses while the game runs, never edits a damaged file, edits only the settings part, backs up first',
      "Assert-FfxvrGameClosed 'the settings" in sl and "if ($sf.Kind -eq 'damaged') {" in sl
      and '$end = (Get-FfxvrSettingsPart $text).End' in sl and 'for ($i = 0; $i -lt $end; $i++) {' in sl
      and sl.find('[IO.File]::WriteAllBytes($bak, $bytes)') < sl.find('[IO.File]::WriteAllBytes($ini, $all)')
      and "if ($newHeader) { $lines += '[settings]' }" in sl)
ini_first = re.search(r'"(# FFX VR settings[^"\\]*)\\n" \+', mod_cs)
check('settings: the first line the mod writes and the one set-logging writes in a new file are the same',
      ini_first is not None and f"'{ini_first.group(1)}'" in sl, ini_first.group(1) if ini_first else 'not found')
im2 = read('packaging/install-mod.ps1')
writes_state = [f'{rel}:{n}' for rel in ('packaging/install-mod.ps1', 'tools/check-setup.ps1', 'tools/run-ffx.ps1', 'tools/build-mod.ps1')
                for n, ln in enumerate(ps_code(read(rel)).splitlines(), 1)
                if re.search(r'(?i)(WriteAll\w*|Set-Content|Out-File|Copy-Item|Move-Item|Remove-Item)\b.*\$(sf\w*\.(Path|StatePath|IniPath)|ini)\b', ln)]
check('settings: install-mod never creates, overwrites or deletes the settings (only set-logging writes them) and says where they are kept',
      not writes_state and 'your settings are kept, in Fahrenheit' in im2 and "Your settings are kept in Fahrenheit's state folder" in im2
      and "-Profile Release -IniPath $sf.Path" in im2, ', '.join(writes_state) or 'ok')
# Review of the round: a failed migration leaves no unverified copy behind; a header line of the ini cannot cut keys off;
# one rolling set-logging backup; -Purge keeps an old ffxvr.ini that has not been moved yet.
mig_catch = gs_mig[gs_mig.find('catch (Exception e) {', i_w):i_mv]
check('settings: a failed migration puts the state file back as it was (no settings) before holding the session; header lines of the ini go in as comments',
      'gs_write_all(_gs_rest.Length > 0 ? gs_compose("") : "");' in mig_catch and mig_catch.find('gs_write_all(') < mig_catch.find('return -2;')
      and 0 <= gs_mig.find('text = gs_headers_commented(text);') < i_w and 'private static string gs_headers_commented(string text)' in ss_cs
      and re.search(r'gs_set_aside\(bytes, .*?\)\) \{ _gs_hold = true; return null; \}[\s\S]{0,400}?try \{ gs_write_all\(""\); \}', gs_open) is not None)
check('settings: set-logging keeps one rolling <file>.set-logging.bak (not a new file in the state folder at every run) and refuses a damaged text',
      '$bak = "$ini.set-logging.bak"' in sl and 'Get-Date' not in sl[sl.find('# ---------------------------------------------------------------- write'):]
      and 'if (Test-FfxvrSettingsDamaged $text) {' in sl)
check('settings: install-mod -Uninstall -Purge keeps an old ffxvr.ini (settings not moved yet), found through Get-FfxvrSettingsFile',
      '$sfP = Get-FfxvrSettingsFile $fh' in im2 and "-not ((($keepIni -and $_.Name -eq $iniName) -or ($keepLabels -and $_.Name -eq 'bone_labels.txt')) -and" in im2
      and 'if ($depthNote -or $keepIni -or $keepHands -or $keepLabels) {' in im2
      and 'if ($keepIni) { $keepTop += $iniName }' in im2 and "if ($keepLabels) { $keepTop += 'bone_labels.txt' }" in im2)
check('settings: check-setup prints where the settings are and whether ffxvr.ini was moved',
      "Add-CsResult INFO 'Settings' (\"in Fahrenheit's global state" in cs and '$sf.Migrated.Count -gt 0' in cs
      and "still in the old mods\\ffxvr\\ffxvr.ini" in cs)


# Python copies of the three pure settings rules (tools/paths.ps1; the C# gs_split / gs_damaged follow the same rules),
# over the case tables written next to them and in tools/selftest-paths.ps1.
def settings_part(text):
    lines = text.split('\n')
    keys, end = 0, len(lines)
    for i, raw in enumerate(lines):
        t = raw.strip()
        hdr = len(t) >= 2 and t[0] == '[' and t[-1] == ']'
        if hdr and t.lower() != '[settings]':
            end = i
            break
        if hdr:
            continue
        if t and t[0] != '#' and '=' in t:
            keys += 1
    return keys, 'yes' if end < len(lines) else 'no'


def settings_damaged(text):
    if '\0' in text:
        return 'damaged'
    anyl = False
    for raw in text.split('\n'):
        t = raw.strip()
        if not t:
            continue
        if t[0] in '#;' or t.find('=') > 0 or (t[0] == '[' and t[-1] == ']'):
            return 'fine'
        anyl = True
    return 'damaged' if anyl else 'fine'


def settings_kind(sk, dmg, ik):
    if dmg:
        return 'ini' if ik > 0 else 'damaged'
    return 'state' if sk > 0 else ('ini' if ik > 0 else 'none')


PART_CASES = [('', 0, 'no'), ('a=1|b=2', 2, 'no'), ('[settings]|a=1|# c=3', 1, 'no'), ('[settings]|a=1|[grips]|g=1', 1, 'yes'),
              ('[SETTINGS]|a=1|[settings]|b=2', 2, 'no'), ('a=1|[other]|b=2|[settings]|c=3', 1, 'yes'), (' [grips] |a=1', 0, 'yes')]
DMG_CASES = [('', 'fine'), ('[settings]', 'fine'), ('a=1', 'fine'), ('# only a comment', 'fine'), ('garbage|more', 'damaged'),
             ('a=1|\\0', 'damaged'), ('x|=1', 'damaged')]
KIND_CASES = [(0, 'no', 0, 'none'), (5, 'no', 0, 'state'), (5, 'no', 7, 'state'), (0, 'no', 7, 'ini'), (0, 'yes', 7, 'ini'),
              (0, 'yes', 0, 'damaged'), (3, 'yes', 0, 'damaged'), (3, 'yes', 7, 'ini')]
bad = [f'part {c!r}' for c, k, r in PART_CASES if settings_part(c.replace('|', '\n')) != (k, r)]
bad += [f'damaged {c!r}' for c, w in DMG_CASES if settings_damaged(c.replace('|', '\n').replace('\\0', '\0')) != w]
bad += [f'kind {c}' for c in KIND_CASES if settings_kind(c[0], c[1] == 'yes', c[2]) != c[3]]
cmt_part = paths[paths.find('# The settings part of a settings text'):paths.find('function Get-FfxvrSettingsPart')]
cmt_dmg = paths[paths.find('# Does a settings text look damaged'):paths.find('function Test-FfxvrSettingsDamaged')]
cmt_kind = paths[paths.find('# Which file holds the settings'):paths.find('function Get-FfxvrSettingsKind')]
in_cmt_part = [(a, int(b), c) for a, b, c in re.findall(r"#   '([^']*)'\s+keys (\d)\s+rest (yes|no)", cmt_part)]
in_cmt_dmg = re.findall(r"'([^']*)'\s+(fine|damaged)", cmt_dmg)
in_cmt_kind = [(int(a), b, int(c), d) for a, b, c, d in re.findall(r'(\d) (yes|no) (\d) (none|state|ini|damaged)', cmt_kind)]
st_src = read('tools/selftest-paths.ps1')
in_st_part = [(a, int(b), c) for a, b, c in re.findall(r"@\('([^']*)', '(\d)', '(yes|no)'\)", st_src)]
in_st_dmg = re.findall(r"@\('([^']*)', '(fine|damaged)'\)", st_src)
in_st_kind = [(int(a), b, int(c), d) for a, b, c, d in re.findall(r"@\((\d), '(yes|no)', (\d), '(none|state|ini|damaged)'\)", st_src)]
same = (sorted(in_cmt_part) == sorted(PART_CASES) == sorted(in_st_part) and sorted(in_cmt_dmg) == sorted(DMG_CASES) == sorted(in_st_dmg)
        and sorted(in_cmt_kind) == sorted(KIND_CASES) == sorted(in_st_kind))
check(f'settings: Get-FfxvrSettingsPart / Test-FfxvrSettingsDamaged / Get-FfxvrSettingsKind over {len(PART_CASES) + len(DMG_CASES) + len(KIND_CASES)} cases; '
      'the same tables in paths.ps1\'s comments and in selftest-paths.ps1',
      not bad and same, '; '.join(bad) or (f'tables differ: comment {len(in_cmt_part)}/{len(in_cmt_dmg)}/{len(in_cmt_kind)}, '
                                           f'selftest {len(in_st_part)}/{len(in_st_dmg)}/{len(in_st_kind)}' if not same else 'ok'))
check('settings: the C# rules are the same as the tools\' (gs_split stops at the first header other than [settings]; gs_damaged: a NUL, or no setting / comment / header)',
      "if (header && !t.Equals(k_gs_section, StringComparison.OrdinalIgnoreCase)) { rest = all.Substring(i); break; }" in ss_cs
      and "if (all.IndexOf('\\0') >= 0) return true;" in ss_cs
      and "if (t[0] == '#' || t[0] == ';' || t.IndexOf('=') > 0 || (t[0] == '[' && t[t.Length - 1] == ']')) return false;" in ss_cs
      and '-and $t.IndexOf(\'=\') -ge 0) { $keys++ }' in paths)
stale = [f'{rel}:{n}' for rel in player_docs for n, ln in enumerate(read(rel).splitlines(), 1)
         if re.search(r'(?i)(edit|delete|change)\w*\s+`?ffxvr\.ini`?', ln) and not re.search(r'(?i)migrat|moved|old|before 0\.2', ln)]
check('settings: the player docs no longer tell anyone to edit or delete ffxvr.ini, and they name the state file',
      not stale and all('state\\global\\ffxvr\\FFXVR.FFXVRModule' in read(rel) for rel in ('README.md', 'packaging/README-zip.md', 'docs/setup.md', 'INSTALL-ALPHA.md', 'docs/tester-checklist.md')),
      ', '.join(stale) or 'ok')

# ---------------------------------------------------------------------------------------------------------------------
print()
print('FFX-60fps: CFG-MENU=0 (21 Dec 2026)')
# ---------------------------------------------------------------------------------------------------------------------
# FFX-60fps's startup crash under Fahrenheit is its CFG-MENU row (tools/paths.ps1, above Get-FfxvrFps60CfgMenu): the
# player docs say "its latest release, with CFG-MENU=0 under [rows]" instead of "use pre-release 0.4"; check-setup reads
# the line (and writes nothing); Install.cmd changes fps60.ini only after a "y" or -SetFps60CfgMenuOff, backs it up first
# and never while the game runs; game-settings -Fps sets the same line through the same function.
advice = []
for rel in player_docs:
    flat = re.sub(r'\s+', ' ', read(rel))
    sents = re.split(r'(?<=[.;:!?])\s', flat)
    for i, sent in enumerate(sents):   # the sentence that names 0.4 and the next one ("... works: use that version")
        if re.search(r'(?i)(pre-release 0\.4|FFX-60fps 0\.4\b|0\.4 \(17 October)', sent) and re.search(r'(?i)\b(use|install|download|get|switch to|for now|try)\b', ' '.join(sents[i:i + 2])):
            advice.append(f'{rel}: {sent[:90]}')
check('no player doc advises FFX-60fps pre-release 0.4 as the fix (history only)', not advice, '; '.join(advice) or 'none')
cfg_docs = ['README.md', 'INSTALL-ALPHA.md', 'packaging/README-zip.md', 'docs/setup.md', '.github/release-template.md', 'CHANGELOG.md']
miss = [rel for rel in cfg_docs if not all(x in read(rel) for x in ('`CFG-MENU=0`', '`[rows]`', 'fps60.ini', 'latest release'))]
links = [f'{rel}: {m.group(0)}' for rel in player_docs + ['CHANGELOG.md'] for m in re.finditer(r'https?://[^\s)>\]]*FFX-60fps[^\s)>\]]*', read(rel))
         if m.group(0) != 'https://github.com/peternguyenst/FFX-60fps']
check('the docs say: its latest release, CFG-MENU=0 under [rows] in fps60.ini; and link FFX-60fps\'s project page only',
      not miss and not links and all(x in read('README.md') + read('packaging/README-zip.md') for x in ('0.13', 'Config page', 'Install.cmd')),
      ', '.join(miss + links) or 'ok')
tools_04 = [rel for rel in ps_files if re.search(r'(?i)pre-release 0\.4|use (it|that version) for now', read(rel))]
check('no tool advises pre-release 0.4 either', not tools_04, ', '.join(tools_04) or 'none')

a = cs.find("    Write-CsSection 'FFX-60fps'")
b = cs.find("    Write-CsSection 'Game settings'")
cs_f60 = ps_code(cs[a:b]) if 0 < a < b else 'missing'
check('check-setup: reads CFG-MENU through paths.ps1 (PASS off; WARN on, not a number, no line, no [rows] or no fps60.ini) and writes nothing',
      '$cmi = Read-FfxvrFps60Ini $fini' in cs and '$cmr = Get-FfxvrFps60CfgMenu $cmi.Text' in cs
      and "if ($cmr.State -eq 'off') { Add-CsResult PASS 'CFG-MENU'" in cs
      and len(re.findall(r"Add-CsResult WARN 'CFG-MENU' \"on \(", cs)) == 5 and "$cfgFix = 'set CFG-MENU=0 under [rows] in fps60.ini" in cs
      and re.search(r'(?i)\b(Set-Content|Add-Content|Out-File|Copy-Item|Move-Item|Remove-Item|WriteAll\w+|Set-FfxvrFps60CfgMenuOff)\b', cs_f60) is None
      and 'Set-FfxvrFps60CfgMenuOff' not in ps_code(cs))
check('check-setup: the advice for a crash in fps60_ffx! names CFG-MENU=0 first, moving FFX-60fps out second',
      re.search(r'\$fpsFix = "set CFG-MENU=0 under \[rows\][^"]*If it still closes, move fps60_ffx\.dll', cs) is not None
      and "Add-CsResult $rl 'Run log' \"$ran ended with $code (an access violation) in FFX-60fps (fps60_ffx! in the stack)\" $fpsFix" in cs
      and 'CFG-MENU' in (ps_string(cs, 'CsFps60Note') or re.search(r'\$CsFps60Note = "([^"]*)"', cs).group(1)))

a = im.find("# ---------------------------------------------------------------- FFX-60fps's CFG-MENU and PERF-002")
b = im.find('# ---------------------------------------------------------------- the setup check')
f60 = im[a:b] if 0 < a < b else ''
f60c = ps_code(f60)
# One offer for both rows (0.3.0-alpha.1): a switch is the yes for its own row, the rest are asked about in one Read-Host
# (in a console only), then one backup and one write of every row set.
i_utf, i_sw, i_con, i_rh, i_run, i_yes = (f60.find('if ($f60.Utf16) {'), f60.find("if (($x.Name -eq 'CFG-MENU' -and $SetFps60CfgMenuOff) -or ($x.Name -eq 'PERF-002' -and $SetFps60Perf002Off)) { $f60Set += $x.Name }"),
                                          f60.find('if (-not (Test-InstallConsole)) {'),
                                          f60.find('try { $a = Read-Host "  Set $f60AskAll in fps60.ini now? [y/N]" } catch { $a = \'\' }'),
                                          f60.find('if ($f60Yes -and (Get-FfxvrGameProcess $FfxvrRootExes).Count -gt 0) {'), f60.find('if ($f60Yes) {'))
i_bak, i_ok, i_wr = (f60.find('try { Copy-Item -LiteralPath $f60File -Destination $f60Bak -ErrorAction Stop;'), f60.find('if ($f60Ok) {'),
                     f60.find('[IO.File]::WriteAllBytes($f60Full, [Text.Encoding]::GetEncoding(28591).GetBytes($f60Text))'))
check('install-mod: fps60.ini changes only after "y" or the row\'s own switch (-SetFps60CfgMenuOff, -SetFps60Perf002Off), and not while the game or its launcher runs',
      bool(f60) and "[switch]$Force, [switch]$SetFps60CfgMenuOff," in im and '[switch]$SetFps60Perf002Off,' in im
      and "foreach ($f60Name in @('CFG-MENU', 'PERF-002')) {" in f60 and '$f60r = Get-FfxvrFps60Row $f60.Text $f60Name' in f60
      and "if ($f60r.State -eq 'off') { continue }" in f60
      and f60c.count('$f60Set +=') == 2 and 'if ("$a".Trim() -match \'^(?i)(y|yes)$\') { $f60Set += $f60Ask }' in f60
      and '$f60Yes = ($f60Set.Count -gt 0)' in f60 and '$f60Set = @()\n                } else {' in f60.replace('\r\n', '\n')
      and 0 < i_sw < i_utf < i_con < i_rh < i_run < i_yes < i_wr
      and 'if ($NonInteractive) { return $false }' in im and "$a = ''" in f60
      and ps_code(im).count('WriteAllBytes') == 1 and ps_code(im).count('Set-FfxvrFps60RowOff') == 1
      and 'Set-FfxvrFps60CfgMenuOff' not in ps_code(im))
check('install-mod: fps60.ini is copied to fps60.ini.ffxvr-bak first (once, never over an existing one; no write when that fails), then only the rows set change, in one write',
      "$f60Bak = $f60File + '.ffxvr-bak'" in f60 and 0 < i_yes < i_bak < i_ok < i_wr
      and 'if ($f60Have -and -not (Test-Path -LiteralPath $f60Bak)) {' in f60
      and "catch { $f60Ok = $false;" in f60 and re.search(r'Copy-Item[^\n]*\$f60Bak[^\n]*-Force', f60) is None
      and re.search(r'foreach \(\$f60Name in \$f60Set\) \{\s*\$f60New = Set-FfxvrFps60RowOff \$f60Text \$f60Name[^\n]*\n\s*\$f60Text = \$f60New\.Text', f60) is not None
      and f60.find('$f60Text = $f60.Text') < f60.find('foreach ($f60Name in $f60Set) {') < i_bak and 'Remove-Item' not in f60)
check('install-mod: the CFG-MENU / PERF-002 part is in a try whose catch only prints (a failure there never fails the install); build-fps60 checks its result with Get-FfxvrFps60CfgMenu and Get-FfxvrFps60Perf002',
      "try {\n    if (Test-Path -LiteralPath (Join-Path $game 'fps60_ffx.dll')) {" in im.replace('\r\n', '\n')
      and re.search(r"\n\} catch \{ Write-Host ''; Write-Host \"  FFX-60fps's CFG-MENU and PERF-002 were not checked [^\n]*\}\r?\n", im) is not None
      and "if ((Get-FfxvrFps60CfgMenu $text).State -ne 'off') { Log 'WARNING:" in read('tools/build-fps60.ps1')
      and "if ((Get-FfxvrFps60Perf002 $text).State -ne 'off') { Log 'WARNING:" in read('tools/build-fps60.ps1'))
gs = read('tools/game-settings.ps1')
check('game-settings -Profile vr -Fps: CFG-MENU=0 through Set-FfxvrFps60CfgMenuOff, under the same backup; -Profile flat keeps it off',
      '$fcm = Set-FfxvrFps60CfgMenuOff $fnew' in gs and gs.find('$fcm = Set-FfxvrFps60CfgMenuOff $fnew') < gs.find('[IO.File]::WriteAllBytes($fini, $latin1.GetBytes($fnew))')
      and '$keep = Set-FfxvrFps60CfgMenuOff $now.Text' in gs and "$wasOff = ($null -ne $was.Text) -and ((Get-FfxvrFps60CfgMenu $was.Text).State -eq 'off')" in gs)

# ---------------------------------------------------------------------------------------------------------------------
print()
print('FFX-60fps: PERF-002=0 (0.3.0-alpha.1)')
# ---------------------------------------------------------------------------------------------------------------------
# FFX-60fps's PERF-002 row (on by default in every version; its shipped fps60.ini says PERF-002=1) steps the frame rate
# down when it thinks the PC cannot hold it; in VR it takes the headset's frame pacing for that and held 60 fps through
# battles on the owner's PC. Handled as CFG-MENU is: read and set through paths.ps1 (the shared row functions, above),
# check-setup PASS off / WARN otherwise and writing nothing, Install.cmd's one offer (above), game-settings -Fps sets it
# (and -Profile flat gives the backup's value back: it is a VR setting), build-fps60 sets it, and the docs say it.
cs_pc = ps_code(cs)
check('check-setup: reads PERF-002 through paths.ps1 (PASS off; WARN on, not a number, no line, no [rows] or no fps60.ini) and writes nothing',
      '$p2i = Read-FfxvrFps60Ini $fini' in cs and '$p2r = Get-FfxvrFps60Perf002 $p2i.Text' in cs
      and "if ($p2r.State -eq 'off') { Add-CsResult PASS 'PERF-002'" in cs
      and len(re.findall(r"Add-CsResult WARN 'PERF-002' \"on \(", cs)) == 5 and "$p2Fix = 'set PERF-002=0 under [rows] in fps60.ini" in cs
      and cs.find("Add-CsResult WARN 'CFG-MENU'") < cs.find("Add-CsResult WARN 'PERF-002'") < cs.find("Write-CsSection 'Game settings'")
      and not any(f in cs_pc for f in ('Set-FfxvrFps60Perf002Off', 'Set-FfxvrFps60RowOff', 'Set-FfxvrFps60CfgMenuOff'))
      and 'PERF-002=0' in (re.search(r'\$CsFps60Note = "([^"]*)"', cs).group(1)))
fl = gs[gs.find("if ($Profile -eq 'flat') {"):gs.find('else {\n    # -Fps') if 'else {\n    # -Fps' in gs else gs.find("else {\r\n    # -Fps")]
check('game-settings -Profile vr -Fps: PERF-002=0 through Set-FfxvrFps60Perf002Off, after CFG-MENU and under the same backup and write; -Profile flat gives the backup\'s value back',
      '$fp2 = Set-FfxvrFps60Perf002Off $fnew' in gs
      and gs.find('$fcm = Set-FfxvrFps60CfgMenuOff $fnew') < gs.find('$fp2 = Set-FfxvrFps60Perf002Off $fnew') < gs.find('[IO.File]::WriteAllBytes($fini, $latin1.GetBytes($fnew))')
      and gs.find('$fnew = $fp2.Text') > 0 and bool(fl) and 'Perf002' not in ps_code(fl))
bf = read('tools/build-fps60.ps1')
check('build-fps60: PERF-002=0 through Set-FfxvrFps60Perf002Off after CFG-MENU, before the one Set-Content',
      0 < bf.find("(Get-FfxvrFps60CfgMenu $text).State") < bf.find('$p2 = Set-FfxvrFps60Perf002Off $text') < bf.find('Set-Content -LiteralPath $ini -Value $text -NoNewline'))
p2_docs = ['README.md', 'INSTALL-ALPHA.md', 'packaging/README-zip.md', 'docs/setup.md', '.github/release-template.md', 'docs/tester-checklist.md']
miss = [rel for rel in p2_docs if '`PERF-002=0`' not in read(rel)] + ([] if '`PERF-002=0`' in entry else ['CHANGELOG entry'])
check('the docs say PERF-002=0 for VR (README, INSTALL-ALPHA, the zip\'s README, setup.md, the release template, the tester checklist, the CHANGELOG entry)',
      not miss and all('-SetFps60Perf002Off' in read(rel) for rel in ('packaging/README-zip.md', 'docs/setup.md')), ', '.join(miss) or 'ok')

# ---------------------------------------------------------------------------------------------------------------------
# fh-polish (0.2.0-alpha.2): the player's own data (own hand packs, FMV depth, bone labels) in Fahrenheit's state folder for
# the mod, <fahrenheit>\state\global\ffxvr\ (its src/core/paths.cs get_for_module makes it; nothing of Fahrenheit's deletes
# or lists it); the developer captures in the session's logs folder. docs/design-notes.md, "The native pdb ships, and the
# player's own data".
# ---------------------------------------------------------------------------------------------------------------------
print()
print("fh-polish: the player's own data in Fahrenheit's state folder")
pd_cs = read('src/managed/player_data.cs')
pd_code = cs_code(pd_cs)
mod_cs = read('src/managed/module.cs')
init_body = mod_cs[mod_cs.find('public override bool init('):mod_cs.find('private void load_native(')]
check('data: init finds the state folder from the global state file\'s name (only ...\\state\\global\\ffxvr) and moves the old data, before the settings are read',
      0 <= init_body.find('data_init(mod_context, global_state_file);') < init_body.find('settings_load(mod_context, global_state_file);')
      and '_data_dir = data_dir_of(global_state_file.Name);' in pd_cs
      and all(f'string.Equals({x}, "{y}", StringComparison.OrdinalIgnoreCase)' in pd_cs for x, y in (('d.Name', 'ffxvr'), ('d.Parent?.Name', 'global'), ('d.Parent?.Parent?.Name', 'state'))))
check('data: the move renames only (Directory.Move), never over an existing folder, never the shipped packs, and deletes nothing',
      'try { Directory.Move(from, to); moved.Add(what); }' in pd_code
      and 'if (Directory.Exists(to) || File.Exists(to)) { left.Add(' in pd_code
      and 'Array.Exists(HandPackJson.Shipped, s => string.Equals(s, id, StringComparison.OrdinalIgnoreCase))) continue;' in pd_code
      and re.search(r'\b(File|Directory)\.(Delete|Copy|Replace)\b|\.Delete\(|CopyTo\(', pd_code) is None
      and 'data_move(Path.Join(mod_dir, "fmvdepth"), Path.Join(_data_dir, "fmvdepth"), "fmvdepth\\\\", moved, left);' in pd_code
      and pd_code.count('diag_note_add(m);') == 2)
check('data: the state folder goes to native as the call right after ffxvr_log_dir (ffxvr_data_dir, ABI 81), bound with the others and cleared with them',
      re.search(r'log_dir_push\(mod_context\.Paths\.ModDir\.FullName\);[^\n]*\n\s*data_dir_push\(\);', mod_cs) is not None
      and '_fn_data_dir = (delegate* unmanaged[Cdecl]<char*, int>)req("ffxvr_data_dir");' in mod_cs and '_fn_data_dir = null;' in mod_cs
      and 'extern "C" __declspec(dllexport) int ffxvr_data_dir(const wchar_t* dir)' in native
      and 'constexpr int FFXVR_ABI = 84;' in native and 'const int k_abi = 84;' in mod_cs)
nat_c = re.sub(r'//[^\n]*', '', native)
fdp = nat_c[nat_c.find('static void fmv_depth_path('):]
fdp = fdp[:fdp.find('\n}\n') + 3]
check('data: native reads fmvdepth\\ from the state folder first, then the mod folder (fmv_depth_path at both reads; no other fmvdepth path)',
      nat_c.count('fmv_depth_path(wf, path);') == 2 and fdp.find('g_data_dir, wf);') < fdp.find('g_dir, wf);')
      and 'if (GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES) return;' in fdp
      and len(re.findall(r'L"%s\\\\fmvdepth', nat_c)) == 2)
fs_cs, hp_cs, hd_cs = read('src/managed/fmv_sync.cs'), read('src/managed/hand_pack.cs'), read('src/managed/hands.cs')
check('data: managed reads FMV depth and bone labels the same way (data_file: the state folder first), and saves bone labels there',
      'string path = data_file(data_dir, mod_dir, Path.Join("fmvdepth", file));' in fs_cs
      and 'string path = data_file(_data_dir, _mod_dir, "bone_labels.txt");' in mod_cs
      and '_bone_labels_path => _data_dir.Length > 0 ? Path.Join(_data_dir, "bone_labels.txt")' in mod_cs
      and re.search(r'if \(data_dir\.Length > 0\) \{\s*string p = Path\.Join\(data_dir, rel\);\s*if \(File\.Exists\(p\) \|\| mod_dir\.Length == 0\) return p;', pd_cs) is not None)
check('data: the hand packs of both folders are merged, a name in both places is the player\'s own copy (logged once), and own packs never count as shipped',
      'mine = own.Length > 0 && Directory.Exists(own) ? HandPackJson.scan(own, out own_note)' in hd_cs
      and '_h2_packs = HandPackJson.merge(mine, found, out List<string> both);' in hd_cs and '_h2_both_logged = true;' in hd_cs
      and 'foreach (HandPack p in own) { p.own_place = true; p.shipped = false; list.Add(p); }' in hp_cs
      and 'if (own.Exists(o => string.Equals(o.id, p.id, StringComparison.OrdinalIgnoreCase))) { both.Add(p.id); continue; }' in hp_cs)


def player_dir(fh, kind):
    """A Python copy of tools/paths.ps1 Get-FfxvrPlayerDir ([IO.Path]::Combine: no separator added after one)."""
    if not fh:
        return 'none'
    k = kind.lower()
    if k not in ('state', 'hands', 'fmvdepth'):
        return 'none'
    out = fh
    for part in ['state', 'global', 'ffxvr'] + ([] if k == 'state' else [k]):
        out = out + part if out.endswith(('\\', '/', ':')) else out + '\\' + part
    return out


DATA_CASES = [('C:\\G\\fahrenheit', 'state', 'C:\\G\\fahrenheit\\state\\global\\ffxvr'),
              ('C:\\G\\fahrenheit', 'hands', 'C:\\G\\fahrenheit\\state\\global\\ffxvr\\hands'),
              ('C:\\G\\fahrenheit\\', 'fmvdepth', 'C:\\G\\fahrenheit\\state\\global\\ffxvr\\fmvdepth'),
              ('D:\\Fh', 'HANDS', 'D:\\Fh\\state\\global\\ffxvr\\hands'), ('', 'hands', 'none'),
              ('C:\\G\\fahrenheit', 'art', 'none'), ('C:\\G\\fahrenheit', '', 'none')]
cmt = paths[paths.find("# The player's own data (0.2.0-alpha.2)"):paths.find('function Get-FfxvrPlayerDir')]
in_cmt = [(a, b, c) for a, b, c in re.findall(r"#\s+'([^']*)'\s+(\S+|'')\s+(\S+)\s*$", cmt, re.M)]
in_cmt = [(a, '' if b == "''" else b, c) for a, b, c in in_cmt]
st = read('tools/selftest-paths.ps1')
in_st = re.findall(r"@\('([^']*)', '([^']*)', '([^']*)'\)", st[st.find('$dataCases'):st.find('foreach ($c in $dataCases)')])
bad = [f'{c!r}: {player_dir(a, b)} vs {c}' for a, b, c in DATA_CASES if player_dir(a, b) != c]
fn = paths[paths.find('function Get-FfxvrPlayerDir'):paths.find('function Test-FfxvrOwnPack')]
check(f'data: Get-FfxvrPlayerDir over {len(DATA_CASES)} cases; the same table in paths.ps1\'s comment and in selftest-paths.ps1; $null for an empty Fahrenheit folder',
      not bad and sorted(in_cmt) == sorted(DATA_CASES) and sorted(in_st) == sorted(DATA_CASES)
      and "if (-not $Fh) { return $null }" in fn and "[IO.Path]::Combine($Fh, 'state', 'global', 'ffxvr')" in fn,
      '; '.join(bad) or f'{len(in_cmt)} in the comment, {len(in_st)} in the selftest')
mv = paths[paths.find('function Move-FfxvrPlayerData'):paths.find("# The player's own data and where it is")]
check('data: Move-FfxvrPlayerData renames ([IO.Directory]::Move) the own packs and fmvdepth\\ into the state folder, never over one there, and deletes nothing',
      '[IO.Directory]::Move($t[0], $t[1])' in mv and 'if (Test-Path -LiteralPath $t[1]) { $left +=' in mv
      and 'if (Test-FfxvrOwnPack $d)' in mv and re.search(r'(?i)Remove-Item|Move-Item|Copy-Item|\.Delete\(', ps_code(mv)) is None
      and "$FfxvrHandPacks -contains $Dir.Name.ToLowerInvariant()" in paths)
ih, cf = read('tools/import-hands.ps1'), read('tools/convert-fmv-depth.ps1')
check('data: import-hands and convert-fmv-depth write into the state folder by default (Get-FfxvrPlayerDir), move the old data first only with the game closed, and keep -OutDir',
      "$handsDir = Get-FfxvrPlayerDir $fhDir 'hands'" in ih and '$out = [IO.Path]::Combine($handsDir, $Name)' in ih
      and "$out = Get-FfxvrPlayerDir $fhDir $FfxvrFmvDepthDir" in cf
      and all(0 < t.find('else { foreach ($l in @(Move-FfxvrPlayerData $fhDir))') - t.find('if ((Get-FfxvrGameProcess).Count -gt 0) {') < 400
              and ps_code(t).count('Move-FfxvrPlayerData') == 1 for t in (ih, cf))
      and '[string]$OutDir' in ih and '[string]$OutDir' in cf
      and '--out "<game>/fahrenheit/state/global/ffxvr/hands/tidus"' in read('tools/hands/import-hands.py')
      and '--out <game>/fahrenheit/state/global/ffxvr/fmvdepth' in read('tools/fmvdepth/convert.py'))
im3 = read('packaging/install-mod.ps1')
pur = im3[im3.find('if ($Uninstall) {'):im3.find('# ---------------------------------------------------------------- checks')]
check('data: install-mod -Uninstall -Purge keeps the player\'s own folders under hands\\ (only the shipped packs go), and names the state folder\'s data instead of touching it',
      "if ($keepHands) { $keepTop += 'hands' }" in pur and '$keepHands = $ownPacks.Count -gt 0' in pur
      and 'foreach ($pk in $FfxvrHandPacks) {' in pur and '-not (Test-InOwnPack $_.FullName)' in pur
      and 'Write-PlayerDataNote\n    exit 0' in pur.replace('\r\n', '\n') and 'function Write-PlayerDataNote {' in im3
      and re.search(r'(?i)Remove-Item[^\n]*(StateDir|PlayerDir|state\\global)', ps_code(im3)) is None
      and '-Purge also deletes your own hand packs' not in im3)
cs3 = read('tools/check-setup.ps1')
check('data: check-setup lists where the own hand packs and the 3D movie data are (Get-FfxvrPlayerData: the state folder, or still the mod folder) and how to back them up',
      '$pd = Get-FfxvrPlayerData $fh' in cs3 and "Add-CsResult INFO 'Own hands'" in cs3 and "Add-CsResult INFO '3D movies'" in cs3
      and "Add-CsResult INFO 'Your data'" in cs3 and "still in the mod folder's hands\\" in cs3)
check('data: package-release refuses a state\\ folder or a settings file in the zip; publish-release refuses own hand packs and FMV depth',
      "@($rel -split '[\\\\/]') -contains 'state' -or $f.Name -ieq $FfxvrModuleType" in pr
      and "$_ -match '/mod/ffxvr/fmvdepth/'" in read('tools/publish-release.ps1'))
nocap = [m.group(0) for m in re.finditer(r'L"%s\\\\[^"]*", g_dir\b[^;]*', nat_c)]
check('data: native writes no capture into the mod folder directly (every L"%s\\\\..." with g_dir is the fmvdepth fallback or the art packs)',
      bool(nocap) and all('fmvdepth' in x or 'art\\\\' in x for x in nocap), ', '.join(nocap) or 'none')
bkp = [rel for rel in ('README.md', 'packaging/README-zip.md', 'INSTALL-ALPHA.md', 'docs/setup.md', 'docs/tester-checklist.md')
       if 'state\\global\\ffxvr\\' not in read(rel) or 'fmvdepth' not in read(rel)
       or not re.search(r'(?i)\bcopy\s+`<[^>`]+>\\fahrenheit\\state\\global\\ffxvr\\`', read(rel))]
check('data: the player docs name the new place (state\\global\\ffxvr\\) for own hands and 3D movies, and say to copy that folder to keep them', not bkp, ', '.join(bkp) or 'ok')

# ---------------------------------------------------------------------------------------------------------------------
print()
print('fh-patches: the native patches documented, the cull patches written safely, the mod manager\'s Refresh')
# ---------------------------------------------------------------------------------------------------------------------
# docs/native-patches.md lists every place FFX VR writes outside Fahrenheit's hooks (fh-patches, Dec 2026); the cull
# patches are written live as one aligned 8-byte exchange (src/native/ffxvr_codepatch.h; tests/codepatch, run by
# tests/odsword/run.sh); Install.cmd's refusal while the mod manager is open names its Refresh.
np_md = read('docs/native-patches.md')
np_rows = re.findall(r'^\| (\d+) \|', np_md, re.M)
check('native-patches: one table of 23 rows, numbered 1-23, linked from docs/developers.md ("For other mod authors", which README links) and exe-analysis',
      np_rows == [str(i) for i in range(1, 24)] and '## For other mod authors' in read('docs/developers.md')
      and read('docs/developers.md').count('(native-patches.md)') >= 2 and '(docs/developers.md)' in rm
      and '(native-patches.md)' in read('docs/exe-analysis.md'),
      f'{len(np_rows)} rows')
nat_all = native + read('src/native/ffxvr_xipad.h') + read('src/native/ffxvr_resfix.h') + read('src/native/ffxvr_odbar.h')
np_addr = ['0x62F350', '0x624167', '0x6FCCFD', '0x6FF2C3', '0x89B411', '0x89B416', '0x89B41B', '0x89B3B8', '0x89B3C3',
           '0x89B513', '0x82E32A', '0x82E378', '0x6603D1', '0x663CC0', '0x663A30', '0x6D16F5', '0x6D14AA', '0x82F4BE',
           '0x616060', '0xB0C100']
np_miss = [a for a in np_addr if a not in np_md
           or (a not in nat_all and ('0x%X' % (int(a, 16) - 0x400000)) not in nat_all)]
check('native-patches: every written address in the table is in the native code (as itself or as an FhUtil offset)', not np_miss,
      ', '.join(np_miss) or f'{len(np_addr)} addresses')
cp_h = read('src/native/ffxvr_codepatch.h')
cp_code = native[native.find('struct CodePatch {'):native.find('extern "C" __declspec(dllexport) int ffxvr_patch_set(')]
cp_apply = cp_code[cp_code.find('static int patch_apply('):]
check('cull patches: the table (66 90 at 0x82E378; the entries checked as 55 8B EC 81 EC, written at +3) and the stub (pop ebp; mov al,1; ret 4)',
      '0x82E378, { 0x74, 0xB2 }, { 0x66, 0x90 }, 2, false, false, {} }' in cp_code
      and cp_code.count('{ 0x55, 0x8B, 0xEC, 0x81, 0xEC }, {}, 5, false, true, {} }') == 2
      and 'constexpr uint8_t k_ret1_stub[6] = { 0x5D, 0xB0, 0x01, 0xC2, 0x04, 0x00 };' in cp_h
      and 'constexpr int k_entry_at = 3;' in cp_h and '0xB0, 0x01, 0xC2, 0x04, 0x00 }, 5' not in cp_code
      and '{ 0x90, 0x90 }' not in cp_code)
check('cull patches: every write is code_write_q (one InterlockedCompareExchange64 on the aligned block, then FlushInstructionCache; -5 when it does not fit); no memcpy into the code',
      'if (!cpatch::qword_span(static_cast<uint32_t>(a), n, nullptr, &off)) return -5;' in cp_code
      and 'InterlockedCompareExchange64(reinterpret_cast<volatile LONG64*>(qa)' in cp_code
      and cp_code.find('InterlockedCompareExchange64(') < cp_code.find('FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void*>(qa), 8);')
      and cp_apply.count('code_write_q(') == 3 and 'memcpy(at' not in cp_apply and 'VirtualProtect(' not in cp_apply
      and 'if (!VirtualProtect(s, 16, PAGE_EXECUTE_READ, &old))' in cp_code and '#include "ffxvr_codepatch.h"' in native)
run_sh = read('tests/odsword/run.sh')
check('cull patches: tests/odsword/run.sh builds and runs tests/codepatch (the real patch code cut out by cut_patch.py)',
      'python3 "$here/../codepatch/cut_patch.py" "$here/../.." "$tmp/ffxvr_codepatch_glue.inc"' in run_sh
      and '"$here/../codepatch/codepatch_test.cpp"' in run_sh and '"$tmp/ffxvr_codepatch_test"' in run_sh
      and "a = find('struct CodePatch { const char* name;')" in read('tests/codepatch/cut_patch.py'))
acl = paths[paths.find('function Assert-FfxvrGameClosed'):paths.find("# Fahrenheit's load order (mods\\loadorder")]
mgr_branch = acl[acl.find('if ($m.Count -gt 0) {'):]
check('mod manager: the refusal while it is open says to use Mods > Refresh Installed Mods before Play (the menu item of Fahrenheit 1.0.0\'s manager); check-setup\'s WARN too',
      'Mods > Refresh Installed Mods' in mgr_branch and 'before you press Play' in mgr_branch
      and "If you use it after an install: Mods > Refresh Installed Mods in it before Play' }" in cs)
rd_miss = [rel for rel in ('README.md', 'packaging/README-zip.md', 'docs/setup.md')
           if '*Mods > Refresh Installed Mods*' not in read(rel) or "exactly as the manager's Play does" not in read(rel)
           or 'fhstage0.exe' not in read(rel)]
check('launching: README, the zip\'s README and setup.md say Play.cmd is the manager\'s launch (stage 0 from bin, the full path) plus the logs, and Refresh before Play',
      not rd_miss, ', '.join(rd_miss) or 'ok')
cl_a2 = read('CHANGELOG.md').split('## 0.2.0-alpha.2 - ')[1].split('\n## ')[0]
fh10 = read('docs/fahrenheit-1.0.md')
check('CHANGELOG 0.2.0-alpha.2 and fahrenheit-1.0.md: the patch table, the safe cull toggle, the Refresh hint; the decision to keep the patches native',
      'docs/native-patches.md' in cl_a2 and 'Refresh Installed Mods' in cl_a2 and 'ffxvr_codepatch.h' in cl_a2
      and "**FFX VR's own code patches stay native, documented**" in fh10 and 'Revisit if\n      Fahrenheit\'s developers ask.' in fh10
      and "**The launch path and the load order match Fahrenheit's documented manual method**" in fh10)

# ---- perf-pass (23 Dec 2026; design-notes "The hitch watch, whole-window perf: maxima and the first battle's pause")
print()
print('perf-pass: the hitch watch, the perf: line\'s window maxima, the detours at boot')
cpu_cs = read('src/managed/cpu_report.cs')
hitch_h = read('src/native/ffxvr_hitch.h')
xr_cpp, xr_h = read('src/native/ffxvr_xr.cpp'), read('src/native/ffxvr_xr.h')
check('hitch_ms: an ini key (default 25, 0..250), a Developer control with its tooltip, a developer-only key, sent to native as the fourth setting of ffxvr_cpu_report (same export, no ABI change)',
      'private int _hitch_ms = 25;' in cpu_cs and 'case "hitch_ms":          pi(k, v, ref _hitch_ms, 0, 250); break;' in mod_cs
      and '$"hitch_ms={_hitch_ms.ToString(ci)}\\n" +' in mod_cs and '"hitch_ms"' in menu_cs.split('k_dev_keys')[1][:2000]
      and re.search(r'ui_slider_int\("hitch_ms", "[^"]*\(hitch_ms\)[^"]*", ref _hitch_ms, 0, 250, "[^"]*", UiTag\.None, k_hitch_tip', cpu_cs) is not None
      and 'k_cpu_settings = 4;' in cpu_cs and 'v[3] = _hitch_ms;' in cpu_cs and 'v[18] = _hitch_ms;' in cpu_cs
      and 'if (n > M_N + 3) hw_thr_set(v[M_N + 3]);' in native and 'if (k > 3) hw_thr_set(v[3]);' in native
      and 'static volatile LONG g_hw_thr_ms = 25;' in native and 'constexpr int FFXVR_ABI = 84;' in native and 'const int k_abi = 84;' in mod_cs)
_hb = native.find('static void hw_begin(LONGLONG q2) {')
hw_begin = native[_hb:native.find('static void hw_mark(const char* name)', _hb)]
check('the hitch watch stays on in the Release logging profile: hw_begin is gated by hitch_ms alone (not diag_verbose or a diagnostic key), and so are the phase timers with it',
      'g_hw_rec = g_hw_thr_ms > 0;' in hw_begin and 'g_log_verbose' not in hw_begin and 'diag_profile_on' not in hw_begin
      and 'const bool want = (g_log_verbose != 0 || g_hw_thr_ms > 0) && !g_ph_failed' in native)
bf = native[native.find('extern "C" __declspec(dllexport) void ffxvr_begin_frame() {'):native.find('extern "C" __declspec(dllexport) void ffxvr_begin_frame() {') + 9000]
check('the hitch watch brackets xr_tick and sfast_frame in ffxvr_begin_frame, and decides from the cpu: line\'s own xr rest (cq3 - cq2 - wait)',
      re.search(r'const LONGLONG cq2 = cpu_q\(\); g_cpu_wait_acc = 0;\s*hw_begin\(cq2\);[^\n]*\n\s*xr_tick\(\);[^\n]*\n\s*hw_mark\("sfast_frame"\);\s*sfast_frame\(\);[^\n]*\n\s*const LONGLONG cq3 = cpu_q\(\), cwait = g_cpu_wait_acc;\s*hw_end\(cq2, cq3, cwait\);', bf) is not None
      and 'const double rest = cpu_ms((q3 - q2) - wait), wms = cpu_ms(wait);' in native)
check('the hitch watch writes nothing on a hitch frame and at most one line a second (300 a session), through the non-blocking diag_try',
      'if (g_hw_hitch_now) return;   // never on the hitch frame itself' in native and 'constexpr double k_line_gap_ms = 1000.0;' in hitch_h
      and 'constexpr uint32_t k_lines_max = 300;' in hitch_h and 'g_hw_text_pending = !diag_try(g_hw_text);' in native
      and native.count('hw_tick();') == 1 and re.search(r'slow_frame\(fm, w, e\);[^\n]*\n\s*hw_tick\(\);', native) is not None)
check('the hitch watch\'s stamps come from ffxvr_xr.cpp\'s stage() (XrHost::mark, with the swapchain) and End\'s return (XrHost::after_end); XrHost gets them last in its list',
      'if (g_h.mark != nullptr) g_h.mark(s, g_stage_sc);' in xr_cpp and 'if (g_h.after_end != nullptr) g_h.after_end();' in xr_cpp
      and xr_cpp.count('g_stage_sc = i; stage(') == 4 and 'void (*mark)(const char* name, int sc);' in xr_h and 'void (*after_end)();' in xr_h
      and 'vpanel_copy_crop, perf_before_end,\n                 hw_stage, hw_after_end };' in native)
check('episodes: 20 hitches in 2 s start one, fewer than 5 in 2 s end it (hitch: episode START / END)',
      'constexpr int k_ep_start_n = 20;' in hitch_h and 'constexpr double k_ep_window_ms = 2000.0;' in hitch_h and 'constexpr int k_ep_end_n = 5;' in hitch_h
      and '"hitch: episode %u START:' in hitch_h and '"hitch: episode %u END: lasted' in hitch_h)
check('the GPU split at the game\'s first backbuffer write: M_BB stamped at its bind, a copy or a resolve into it, never in the overlay phase; P_BB = M_BB to Present',
      native.count('ph_stamp(pgpu::M_BB);') == 3 and native.count('!g_overlay_phase') >= 3
      and 'if (k(M_BB)) put(P_BB, M_BB, M_PRESENT);' in read('src/native/ffxvr_perf.h'))
check('the cpu: line carries the hitch counts by cause; the perf: line labels its 60-frame part and adds the window maxima since the last perf: line',
      'hw_line_part(hw, sizeof(hw));' in native and 'gap, gt, hw);' in native
      and '"perf: frame %.1f ms (last 60 frames: max %.0f;' in native and '" | window max since the last perf: line (%.0f s, %u frames): frame %.1f ms, gpu %.1f ms (%u spans read), canary %.2f ms (%u read, over 2 ms %u), xr wait %.1f ms, xr end %.1f ms"' in native
      and 'g_perf.frame_max_ms = g_acc_max;' in native)
tih = mod_cs[mod_cs.find('private void try_install_hooks() {'):mod_cs.find('private void install_draw_detours() {')]
ibd = mod_cs[mod_cs.find('private void install_boot_detours() {'):mod_cs.find('private void install_draw_detours() {')]
bv2_cs, bv_cs, sf_cs = read('src/managed/battle_vis2.cs'), read('src/managed/battle_vis.cs'), read('src/managed/sphere_fast.cs')
check('the detours at boot: right after install_draw_detours at our first ImGui frame, each gated by its setting; fxcc (research only) and the exec-frames getter (a required FFX-60fps signature: review) are not among them; the lazy triggers stay',
      re.search(r'try \{ install_draw_detours\(\); \}\s*catch \(Exception e\) \{[^\n]*\}\s*install_boot_detours\(\);', tih) is not None
      and '_bch_hook == 0 && _battle_cam_hide == 0, bch_install' in ibd and '_fxf_hook == 0 && _fx_face_eyes, fxf_install' in ibd
      and '_bv_hook == 0 && _diag_battle, bv_install' in ibd and 'sfast_install);' not in ibd and 'sfast_install()' not in ibd
      and 'fxcc_install' not in ibd
      and 'if (state == 2 && _bch_hook == 0 && _native_ready) bch_install();' in bv2_cs and 'if (fx && _fxf_hook == 0 && _native_ready) fxf_install();' in bv2_cs
      and 'if (fx && _diag_battle && _fxf_hook == 1 && _fxcc_hook == 0 && _native_ready) fxcc_install();' in bv2_cs
      and 'if (_bv_hook == 0 && _native_ready) bv_install();' in bv_cs and 'if (_sfast_hook == 0 && _sphere_fast && _sphere_fast_factor > 1 && sphh_wanted()) sfast_install();' in sf_cs
      and all(fn in src for fn, src in (('diag7_insert_begin();', bv2_cs), ('diag7_insert_begin();', bv_cs), ('diag7_insert_begin();', sf_cs))))
wh_cs, carry_cs = read('src/managed/weapon_hands.cs'), read('src/managed/carry.cs')
check('no per-frame note strings: weapon_hands and carry format their F8 notes only when shown',
      '_wh_note = I($' not in wh_cs and 'ui_grey(esc("managed: " + wh_note_text()));' in wh_cs
      and '_carry_note = I($' not in carry_cs and 'managed: {carry_note_text()}' in carry_cs)
run_sh = read('tests/odsword/run.sh')
check('tests/odsword/run.sh builds and runs tests/hitch/hitch_test.cpp with the glue cut out by tests/hitch/cut_hitch.py',
      '"$here/../hitch/cut_hitch.py" "$here/../.." "$tmp/hitch_glue.inc"' in run_sh and '"$here/../hitch/hitch_test.cpp"' in run_sh and '"$tmp/ffxvr_hitch_test"' in run_sh)

# ---- issues-67 (30 Dec 2026; design-notes "Issues #6 and #7: the eye on the head, the panel's height and tilt, the 3D
# cinema screen on demand"). Nothing here runs the game: the settings, the bindings and the single switch are pinned as text.
print()
print('issues-67: the eye\'s offset from the head, the panel\'s height and tilt, the 3D cinema screen on demand')
mod_cs, menu_cs, native = read('src/managed/module.cs'), read('src/managed/menu.cs'), read('src/native/ffxvr_native.cpp')
cin_cs, bt_cs = read('src/managed/cinema.cs'), read('src/managed/battle_transition.cs')
xr_cpp, xr_h, setup_md, cc_svg = read('src/native/ffxvr_xr.cpp'), read('src/native/ffxvr_xr.h'), read('docs/setup.md'), read('docs/img/controls-chords.svg')
dev_keys = menu_cs.split('k_dev_keys = {')[1].split('};')[0]
dev_ui = mod_cs[mod_cs.find('if (ImGui.CollapsingHeader("First person & body")) {'):]
dev_ui = dev_ui[:dev_ui.find('hands2_debug_ui();')]
check('issue #6: View > First person draws fp_head_up (-5..10), fp_head_fwd (anchor 2, 0..6) and fp_head_smooth (0.05..1) for the head-following anchors, with the same ranges as the parser',
      re.search(r'if \(_fp_head_anchor == 0\) ui_slider\("fp_eye_height"[^\n]*\n\s*else \{', menu_cs) is not None
      and 'ui_slider("fp_head_up", "Eye offset from the head (units)##fhu", ref _fp_head_up, -5f, 10f,' in menu_cs
      and 'if (_fp_head_anchor == 2) { ui_same(); ui_slider("fp_head_fwd", "forward (units)##fhf", ref _fp_head_fwd, 0f, 6f,' in menu_cs
      and 'ui_slider("fp_head_smooth", "Head smoothing##fhs", ref _fp_head_smooth, 0.05f, 1f,' in menu_cs
      and 'case "fp_head_up":        pf(k, v, ref _fp_head_up, -5f, 10f); break;' in mod_cs
      and 'case "fp_head_smooth":    pf(k, v, ref _fp_head_smooth, 0.05f, 1f); break;' in mod_cs
      and 'case "fp_head_fwd":       pf(k, v, ref _fp_head_fwd, 0f, 6f); break;' in mod_cs
      and 'negative puts the eye below the bone' in menu_cs)
check('issue #6: one widget per value: the developer sliders for fp_head_up / fp_head_smooth / fp_head_fwd are gone, and the three keys are no longer developer-only (fp_head_reach, fp_head_parts are)',
      '_fp_head_up' not in dev_ui and '_fp_head_smooth' not in dev_ui and '_fp_head_fwd' not in dev_ui and 'ref _fp_head_reach' in dev_ui
      and all(f'"{k}"' not in dev_keys for k in ('fp_head_up', 'fp_head_smooth', 'fp_head_fwd'))
      and '"fp_head_reach"' in dev_keys and '"fp_head_parts"' in dev_keys
      and '`fp_head_up` | 1.5 |' in setup_md and '`fp_head_fwd` | 1.5 |' in setup_md and '`fp_head_smooth` | 1 |' in setup_md)
# the owner's values ("default any settings to how it works for me now") for every key this work touched or exposed
owner = {'fp_head_anchor': 'private int _fp_head_anchor = 1;', 'fp_head_up': '_fp_head_up = 1.5f,', 'fp_head_smooth': '_fp_head_smooth = 1f,',
         'fp_head_fwd': '_fp_head_fwd = 1.5f;', 'fp_eye_height': '_fp_eye_h = 18f,', 'ui_panel': 'private bool _ui_on = true;',
         'ui_distance': '_ui_dist = 1.5f,', 'ui_width': '_ui_width = 1.6f;', 'ui_height / ui_tilt (new, 0 = as before)': 'private float _ui_height = 0f, _ui_tilt = 0f;',
         'stereo_screen_blitz, stereo_screen_all (unchanged)': 'private bool _s3_blitz = true, _s3_all = false;'}
off = [k for k, frag in owner.items() if frag not in mod_cs]
check('defaults: the code defaults of the keys touched here are the owner\'s values (fp_head_smooth 1, the rest as they were), native too',
      not off and 'float g_fp_head_smooth = 1.f;' in native and 'int   g_fp_head_anchor = 1; float g_fp_head_up = 1.5f;' in native
      and 'float g_fp_head_fwd = 1.5f;' in native and 'float g_ui_height = 0.f, g_ui_tilt = 0.f;' in native, ', '.join(off) or 'ok')
check('issue #7: ui_height (-0.5..0.5 m) and ui_tilt (-30..30 deg) are keys (parsed, saved), drawn under the panel\'s distance / size, and sent with ffxvr_ui_set (five arguments both sides)',
      'case "ui_height":         pf(k, v, ref _ui_height, -0.5f, 0.5f); break;' in mod_cs and 'case "ui_tilt":           pf(k, v, ref _ui_tilt, -30f, 30f); break;' in mod_cs
      and '$"ui_height={_ui_height.ToString("F2", ci)}\\n" +' in mod_cs and '$"ui_tilt={_ui_tilt.ToString("F0", ci)}\\n" +' in mod_cs
      and 'ui_slider("ui_height", "Panel height (m)##uip", ref _ui_height, -0.5f, 0.5f,' in menu_cs and 'ui_slider("ui_tilt", "tilt (deg)##uip", ref _ui_tilt, -30f, 30f,' in menu_cs
      and menu_cs.find('ui_slider("ui_width"') < menu_cs.find('ui_slider("ui_height"') < menu_cs.find('ui_slider("ui_tilt"') < menu_cs.find('if (_ui_on) uidepth_ui();')
      and '_fn_ui_set(_ui_on ? 1 : 0, _ui_dist, _ui_width, _ui_height, _ui_tilt);' in mod_cs
      and '(delegate* unmanaged[Cdecl]<int, float, float, float, float, void>)req("ffxvr_ui_set");' in mod_cs
      and 'void ffxvr_ui_set(int on, float dist, float width, float height, float tilt_deg)' in native
      and '`ui_height` | 0 |' in setup_md and '`ui_tilt` | 0 |' in setup_md)
check('issue #7: both head-locked quads (the UI panel, the ImGui layer over it) take the height as a tangent of their own distance and the tilt; uidepth\'s footprint follows (ui_place)',
      'float up_tan, tilt;' in xr_h and 'uiq.pose.orientation = ui_tilt_q(ui->tilt);' in xr_cpp and 'uiq.pose.position = { 0, ui->up_tan * ui->dist, -ui->dist };' in xr_cpp
      and 'imq.pose.orientation = ui_tilt_q(ui->tilt);' in xr_cpp and 'imq.pose.position = { 0, ui->up_tan * ui->im_dist * 0.95f, -(ui->im_dist * 0.95f) };' in xr_cpp
      and 'return { sinf(0.5f * tilt), 0, 0, cosf(0.5f * tilt) };' in xr_cpp
      and native.count('ui_place(') == 3 and 'ui_place(ui.up_tan, ui.tilt);' in native
      and 'up_tan = g_ui_dist > 0.05f ? g_ui_height / g_ui_dist : 0.f;' in native
      and 'const float v0 = (f.u - top) / (f.u - f.d), v1 = (f.u - bot) / (f.u - f.d);' in native)
screen3d_calls = re.findall(r'_fn_screen3d\(([^;]*)\);', mod_cs + menu_cs + cin_cs)
check('cinema: one switch for the stereo screen, s3_want() = everywhere || the toggle || blitzball (the later automatic rule goes there), sent every frame as ffxvr_screen3d\'s first argument',
      len(screen3d_calls) == 1 and screen3d_calls[0].startswith('s3_want() ? 1 : 0,')
      and 'private bool s3_want() => _s3_all || _s3_view || (_s3_blitz && _in_blitz);' in cin_cs
      and '"automatically during cutscenes" rule goes here too' in cin_cs and 'Later: automatic during cutscenes' in read('docs/design-notes.md'))
gt = native[native.find('static void gesture_tick() {'):native.find('// Grabs: seat view only, gestures on')]
pad_h = read('src/native/ffxvr_pad.h')
check('cinema: the chord is right grip + left stick click, never with the left grip or the right click (reset, view chord, Virtual Desktop, also a few polls apart: pad::CinemaChord, tests/pad), held from the game like the other chords, reset with them',
      'struct CinemaChord {' in pad_h and 'if (l_grip || r_click) spoiled = true;' in pad_h and 'uint32_t delay_ms = k_vd_delay_ms' in pad_h
      and 'if (g_gest_cc.step(R.squeeze > 0.5f, L.squeeze > 0.5f, L.stick_click, R.stick_click, GetTickCount())) { g_gest_cinema++;' in gt
      and 'if (g_gest_cc.held) g_vrpad_suppress = true;' in gt
      and native.count('g_gest_cc = pad::CinemaChord();') == 3
      and 'cinema_chord_test.cpp' in read('tests/odsword/run.sh')
      and '((g_gest_cinema & 0xFF) << 16)' in native and 'g_gest_cinema = 0;' in native
      and 'if (((toggles >> 16) & 0xFF) != 0) s3_view_toggle("right grip + left stick click");' in mod_cs)
check('cinema: Delete toggles on its press (after the text-input gate), is a view key for the battle transition, and the toggle ends an open window; not saved (no ini key)',
      'if (ImGui.IsKeyPressed(ImGuiKey.Delete, false)) s3_view_toggle("Delete");' in cin_cs
      and mod_cs.find('if (Convert.ToBoolean(ImGui.GetIO().WantTextInput) || !_native_ready) return;') < mod_cs.find('s3_view_keys();')
      and 'ImGuiKey.Delete' in bt_cs.split('k_bt_view_keys')[1][:400] and '_bt_user_ev = true;' in cin_cs
      and 'private string ini_text() {' in mod_cs and 's3_view' not in mod_cs[mod_cs.find('private string ini_text() {'):].split('\n    }\n')[0]
      and 'private int settings_parse(string[] lines) {' in mod_cs and 's3_view' not in mod_cs[mod_cs.find('private int settings_parse(string[] lines) {'):].split('\n    }\n')[0]
      and 'ui_check("", "3D cinema screen##vm", ref v, UiTag.None, k_s3_view_tip)' in cin_cs)
check('cinema: the view switch (End, the view chord) leaves the screen for the view it came from, a view picked in F8 for that view; the toggle never writes _fp_mode or the stereo_screen keys',
      re.search(r'private void toggle_first_person\(\) \{\s*if \(_s3_view\) \{ s3_view_set\(false,[^\n]*return; \}', mod_cs) is not None
      and 'if (_fp_mode != fp_before) { apply_mode_scale(fp_before, _fp_mode); s3_view_set(false, "a view picked in F8"); }' in menu_cs
      and not re.search(r'_fp_mode\s*=|_s3_all\s*=|_s3_blitz\s*=', cin_cs))
check('cinema: the binding is named in the F8 tooltips and help, README, the zip\'s README, INSTALL-ALPHA, setup.md, the tester checklist and the chords picture',
      'Right grip + left stick click, or Delete' in cin_cs and 'right grip + left stick click = the 3D cinema screen on / off' in menu_cs
      and 'Delete: the 3D cinema screen on / off' in menu_cs
      and all('| **Right grip + left stick click** | **Delete** |' in read(r) for r in ('README.md', 'packaging/README-zip.md', 'INSTALL-ALPHA.md'))
      and 'right grip + left stick click = the 3D cinema\nscreen on / off (keyboard: Delete' in setup_md.replace('\r\n', '\n')
      and '**Right grip + left stick click** (keyboard: Delete)' in read('docs/tester-checklist.md')
      and '>Right grip + left stick click</text>' in cc_svg and '>Keyboard: Delete.</text>' in cc_svg)

# ---- cinema-grab (30 Dec 2026; design-notes "The 3D cinema screen's grab, its hands and a stronger depth"). The gestures'
# logic has its own compiled tests (tests/pad/cinema_grab_test.cpp, cinema_glue_test.cpp); here the wiring, the ranges, the
# defaults and the docs are pinned as text.
print()
print('cinema-grab: the 3D cinema screen\'s grab, its hands, a stronger depth')
mod_cs, menu_cs, native, cin_cs, hands_cs = read('src/managed/module.cs'), read('src/managed/menu.cs'), read('src/native/ffxvr_native.cpp'), read('src/managed/cinema.cs'), read('src/managed/hands.cs')
xr_cpp, xr_h, pad_h, setup_md, cc_svg, run_sh = read('src/native/ffxvr_xr.cpp'), read('src/native/ffxvr_xr.h'), read('src/native/ffxvr_pad.h'), read('docs/setup.md'), read('docs/img/controls-chords.svg'), read('tests/odsword/run.sh')
gt = native[native.find('static void gesture_tick() {'):native.find('/// Replace the game\'s XInputGetState import')]
cgi = native[native.find('static void cinema_grab_input(XrInput& in) {'):native.find('/// The one writer of g_vrpad')]
check('cinema-grab: ABI 83 (84 since cinema-subs) adds ffxvr_cinema_grab_set(flags) / ffxvr_cinema_grab_poll(float*), bound with req and cleared with the others',
      'extern "C" __declspec(dllexport) void ffxvr_cinema_grab_set(int flags)' in native and 'extern "C" __declspec(dllexport) int ffxvr_cinema_grab_poll(float* wd)' in native
      and '(delegate* unmanaged[Cdecl]<int, void>)req("ffxvr_cinema_grab_set")' in mod_cs and '(delegate* unmanaged[Cdecl]<float*, int>)req("ffxvr_cinema_grab_poll")' in mod_cs
      and '_fn_cinema_grab_set = null; _fn_cinema_grab_poll = null;' in mod_cs and 'constexpr int FFXVR_ABI = 84;' in native and 'const int k_abi = 84;' in mod_cs)
check('cinema-grab: the ranges agree: screen_width 1..16 m, screen_distance 1..12 m in the parser, the sliders and pad::CinemaGrabCfg',
      'private const float k_screen_w_max = 16f, k_screen_d_max = 12f;' in cin_cs
      and 'case "screen_width":      pf(k, v, ref _xr_screen_width, 1f, k_screen_w_max); break;' in mod_cs and 'case "screen_distance":   pf(k, v, ref _xr_screen_dist, 1f, k_screen_d_max); break;' in mod_cs
      and 'ref _xr_screen_width, 1f, k_screen_w_max,' in menu_cs and 'ref _xr_screen_dist, 1f, k_screen_d_max,' in menu_cs
      and 'float w_min = 1.f, w_max = 16.f, d_min = 1.f, d_max = 12.f;' in pad_h and 'float rate = 1.f, dz = 0.2f;' in pad_h
      and 'Math.Clamp(wd[0], 1f, k_screen_w_max)' in cin_cs)
check('cinema-grab: the code defaults are the owner\'s / unchanged (screen 2.5 x 2.5 m, depth 1, auto depth on); the grab is on by default, saved as stereo_screen_grab',
      'private float _xr_screen_width = 2.5f, _xr_screen_dist = 2.5f;' in mod_cs and 'private float _s3_depth = 1f, _s3_plane = 300f;' in mod_cs
      and 'private bool _s3_grab = true;' in cin_cs and 'case "stereo_screen_grab": pb(k, v, ref _s3_grab); break;' in mod_cs
      and '$"stereo_screen_grab={(_s3_grab ? 1 : 0)}\\n" +' in mod_cs and 'ui_check("stereo_screen_grab", "Grab the screen:' in menu_cs
      and '| `stereo_screen_grab` | 1 |' in setup_md)
check('cinema-grab: the grab runs in vrpad_take after the menu panel took its grips, only with the stereo screen up, on, not in blitzball or a menu, the pad live, no frozen transition',
      'vpanel_input(in);\n    cinema_grab_input(in);' in native
      and 'g_cg_up = live && (g_cg_flags & 1) != 0 && (g_cg_flags & 6) == 0 && g_screen3d_now && !g_bt_frozen;' in cgi
      and '!odg && !g_sph_grips[k].owned && !(k == 0 && g_vmc_owned)' in cgi
      and 'int f = (_s3_grab ? 1 : 0) | (_in_blitz ? 2 : 0);' in cin_cs and 'if (_s3_grab && s3_want() && cinema_menu_up()) f |= 4;' in cin_cs)
check('cinema-grab: no game input leaks: a grab holds the pad back (vrpad_take and gesture_tick), its stick and a used click leave the copy, the grips defer, a used squeeze sends nothing',
      'if (g_cg.active()) g_vrpad_suppress = true;' in cgi and 'if (g_cg.active()) g_vrpad_suppress = true;' in gt
      and 'if (g_cg.stick_hold[k]) { in.hand[k].stick[0] = 0.f; in.hand[k].stick[1] = 0.f; }' in cgi and 'if (g_cg.click_hold[k]) in.hand[k].stick_click = false;' in cgi
      and 's.cinema = g_cg_up; s.used = g_cg.used[h];' in native and 'return cinema || mode >= G_ALWAYS' in pad_h and 'else if (s.grabbed || in.used) v = GV_GRAB;' in pad_h)
check('cinema-grab: the cinema grab wins over the seat / diorama world grab while the screen is up; a buzz at each grab start (the world grab\'s)',
      'const bool grip_grab = seat && g_gest_enabled && !odg_grips && !g_cg_up;' in gt
      and 'if (ev & (k ? pad::CG_BEGIN_R : pad::CG_BEGIN_L)) { xr_haptic(k, 0.3f, 0.04f);' in cgi)
check('cinema-grab: native owns the width / distance while a grab runs and until managed read its end (no snap back); managed reads them before its window and push_all',
      'if (g_cg.active() || g_cg_unread) return;' in native and 'g_cg_unread = false;' in native
      and mod_cs.find('cinema_grab_poll();') < mod_cs.find('private void push_all() {') and 'cinema_grab_poll();   // ABI 83' in mod_cs
      and mod_cs.find('poll_gestures();\n') < mod_cs.find('try { draw_window(); }') < mod_cs.find('push_all(); _cpu_t_push1'))
check('cinema-grab: the depth goes 0..6 (parser, native clamp, both sliders, one helper), F8 > View draws it beside the toggle with its own id',
      'case "stereo_screen_depth": pf(k, v, ref _s3_depth, 0f, 6f); break;' in mod_cs and 'depth > 6.f ? 6.f : depth' in native
      and 'ui_slider("stereo_screen_depth", label, ref _s3_depth, 0f, 6f, "%.2f", UiTag.None, k_s3_depth_tip, width);' in cin_cs
      and 'ui_same(); s3_depth_slider("depth##s3v", 120f);' in cin_cs and 's3_depth_slider("Depth##s3", 0f);' in menu_cs
      and (cin_cs + menu_cs).count('s3_depth_slider("') == 2 and '"stereo_screen_depth"' not in menu_cs)
check('cinema-grab: the background limit: 0.8 x 64 mm up to depth 3, then up to 0.97 x the eye distance at 6 (never above it), for the auto depth and now the fixed plane too',
      'const float m = fminf(par, 0.8f * 0.064f + (par - 0.8f * 0.064f) * t);' in native and 'const float par = 0.97f * ipd;' in native
      and 'const float t = fmaxf(0.f, fminf(1.f, (g_s3_depth - 3.f) / 3.f));' in native
      and 'const float bg_max = s3_bg_max();' in native and 'if (P0 > 0.2f) sep = fminf(sep, 2.f * s3_bg_max() * plane / P0);' in native
      and 'else { g_s3_P0_last = fabsf(reinterpret_cast<const float*>(orig + base + 64)[0]); screen3d_fixed(g_s3_P0_last); }' in native
      and 'if (!g_s3_auto) screen3d_fixed(g_s3_P0_last);' in native and 'g_screen3d_sep = g_s3_depth * g_s3_plane_set / 30.f' not in native)
check('cinema-grab review: the eased pair (the plane eases slower than the separation) is held under the background limit every frame, after the pop-out guard',
      'if (P0 > 0.f) { const float bgcap = 2.f * bg_max * g_s3_conv_cur / P0; if (g_s3_sep_cur > bgcap) g_s3_sep_cur = fmaxf(0.f, bgcap); }\n    g_screen3d_conv = g_s3_conv_cur; g_screen3d_sep = g_s3_sep_cur;' in native
      and 'held by its width{(_s3_auto ? " and the pop-out limit" : "")}' in cin_cs and '!_s3_auto || _fn_screen3d_status' not in cin_cs)
check('cinema-grab: the hands on the screen: vr_hands_views bit 16 (parser 0..31, native mask 30, checkbox), on by default (17), added once to older settings (ini_rev 3)',
      'private int    _vr_hands_views = 17;' in hands_cs and 'pi(k, v, ref _vr_hands_views, 0, 31);' in hands_cs and 'n.views = (n.views & 30) | 1;' in native
      and '"the 3D cinema screen##h2v16"' in hands_cs and 'private const int k_ini_rev = 3;' in mod_cs
      and re.search(r'if \(_ini_rev_read < 3 && \(_vr_hands_views & 16\) == 0\) \{[^}]*_vr_hands_views \|= 16;', mod_cs) is not None
      and '| `vr_hands_views` | 17 |' in setup_md)
check('cinema-grab: the hands are drawn in the room (hands_room_frame: the render views, the identity world mapping) before xr_frame, and go out as their own projection layer right over the screen',
      'if (screen.on && screen.stereo) hands_room_frame(screen);' in native
      and native.find('hands_room_frame(screen);') < native.find('xr_frame(xe1, xe2, xused, &screen, &ui, &out);')
      and 'if (!xr_render_views(ev, ef)) return;' in native and 'hands_to_world(Hr, P0, I3, 1.f, Z3, 0.f, &wb[0]);' in native
      and '|| (g_h2cfg.on && g_xr_want && (g_h2cfg.views & 16) != 0 && g_screen3d_now)) ? 1 : 0;' in native
      and 'gates::hands_game_hide(g_tapcfg.game) != 0) return;' in native
      and 'ID3D11Texture2D* hands[2];' in xr_h and 'Eye g_eye[11];' in xr_cpp
      and re.search(r'if \(stereo_screen\) layers\[nl\+\+\] = reinterpret_cast<XrCompositionLayerBaseHeader\*>\(&quad_r\);\n[^\n]*cinema-subs[^\n]*\n        if \(have_hands\) layers\[nl\+\+\]', xr_cpp) is not None   # (cinema-subs: the text's two quads between)
      and 'i == k_hands_sc || i == k_hands_sc + 1) ? 2 : 0);' in xr_cpp and 'g_last_sent.have_hands = base && have_hands;' in xr_cpp)
check('cinema-grab: the tests are wired into run.sh (the pure grab, its glue cut out of ffxvr_native.cpp)',
      '"$here/../pad/cinema_grab_test.cpp"' in run_sh and '"$tmp/ffxvr_cinema_grab_test"' in run_sh
      and '"$here/../pad/cut_cinema.py" "$here/../.." "$tmp/cinema_glue.inc"' in run_sh and '"$tmp/ffxvr_cinema_glue_test"' in run_sh)
check('cinema-grab: the gestures are in the F8 help, README, the zip\'s README, INSTALL-ALPHA, setup.md, the tester checklist and the chords picture',
      'On the 3D cinema screen: a grip + that hand\'s stick up / down = the screen farther / nearer' in menu_cs
      and all('| 3D cinema screen: nearer / farther; smaller / bigger | Hold a grip and push that hand\'s stick down / up; hold both grips and move your hands together / apart | |' in read(r)
              for r in ('README.md', 'packaging/README-zip.md', 'INSTALL-ALPHA.md'))
      and '| `screen_width` | 2.5 | "Screen size (m)" (1..16;' in setup_md and '| `stereo_screen_depth` | 1 | "Depth" (0..6;' in setup_md
      and 'hold a grip and push that hand\'s stick up /' in read('docs/tester-checklist.md')
      and '>Grab the 3D cinema screen</text>' in cc_svg and 'viewBox="0 0 2000 2098"' in cc_svg)

# ---- cinema-subs (30 Dec 2026; design-notes "Text on the 3D cinema screen"). The placement and the split rule have their own
# compiled test (tests/s3text/s3text_test.cpp); here the wiring, the defaults, the layer order and the docs are pinned as text.
print()
print('cinema-subs: the game\'s text on the 3D cinema screen')
mod_cs, menu_cs, native, cin_cs = read('src/managed/module.cs'), read('src/managed/menu.cs'), read('src/native/ffxvr_native.cpp'), read('src/managed/cinema.cs')
xr_cpp, xr_h, s3t_h, setup_md, run_sh = read('src/native/ffxvr_xr.cpp'), read('src/native/ffxvr_xr.h'), read('src/native/ffxvr_s3text.h'), read('docs/setup.md'), read('tests/odsword/run.sh')
xf = xr_cpp[xr_cpp.find('void xr_frame('):xr_cpp.find('void xr_input_get(')]
xe = xr_cpp[xr_cpp.find('bool xr_extra_frame('):]
check('cinema-subs: ABI 84 adds ffxvr_screen3d_text(mode, front) -> the text\'s distance, bound with req and cleared with the others',
      'extern "C" __declspec(dllexport) float ffxvr_screen3d_text(int mode, float front_m)' in native
      and '(delegate* unmanaged[Cdecl]<int, float, float>)req("ffxvr_screen3d_text")' in mod_cs and '_fn_screen3d_text = null;' in mod_cs
      and 'constexpr int FFXVR_ABI = 84;' in native and 'const int k_abi = 84;' in mod_cs)
check('cinema-subs: stereo_screen_text 0..2 (default 0, on the screen in front of the picture) and stereo_screen_text_front 0..2 m (default 0.3) agree in managed, native, the ini text and setup.md',
      'private int _s3_text = 0;' in cin_cs and 'private float _s3_text_front = 0.3f;' in cin_cs and 'private const float k_s3_text_front_max = 2f;' in cin_cs
      and 'case "stereo_screen_text": pi(k, v, ref _s3_text, 0, 2); break;' in mod_cs
      and 'case "stereo_screen_text_front": pf(k, v, ref _s3_text_front, 0f, k_s3_text_front_max); break;' in mod_cs
      and '$"stereo_screen_text={_s3_text.ToString(ci)}\\n" +' in mod_cs and '$"stereo_screen_text_front={_s3_text_front.ToString("F2", ci)}\\n" +' in mod_cs
      and 'constexpr float k_front_max = 2.f;' in s3t_h and 'constexpr float k_front_default = 0.3f;' in s3t_h
      and 'int   g_s3_text = s3t::M_SCREEN; float g_s3_text_front = s3t::k_front_default;' in native
      and '| `stereo_screen_text` | 0 |' in setup_md and '| `stereo_screen_text_front` | 0.3 |' in setup_md)
check('cinema-subs: "Cinema text" in F8 > View (under the toggle) and Movies, each with its own ids; pushed every frame after the screen\'s size',
      's3_text_ui(true);' in cin_cs and 's3_text_ui(false);' in menu_cs and '"on the screen, in front of the picture##s3tv"' in cin_cs and '"on the screen, in front of the picture##s3tm"' in cin_cs
      and mod_cs.find('_fn_xr_screen_set(_xr_screen_mode, _xr_screen_width, _xr_screen_dist);') < mod_cs.find('cinema_text_push();')
      and 'float z = _fn_screen3d_text(_s3_text, _s3_text_front);' in cin_cs)
check('cinema-subs: the UI pass is split off on the cinema screen as s3t::split says (never "in the picture"; the panel needs the panel on; the slow-GPU guard\'s UI item), at the opener and the blitzball overlay\'s early opener',
      'static inline bool ui_split_now() { return g_screen3d_now ? s3t::split(g_s3_text, g_ui_enabled, slow_is_off(slow::IT_UI)) : g_ui_enabled; }' in native
      and 'if (g_ui_state == UI_RESOLVED && g_xr_want && ui_split_now() && !g_ovr_suspend && !bt_no_split()) {' in native
      and 'if (g_blitz_overlay && g_ui_state == UI_RESOLVED && g_xr_want && ui_split_now() && !g_ovr_suspend && !bt_no_split() && g_eye2_cur == nullptr' in native
      and 'if (mode == M_PICTURE) return false;' in s3t_h and 'if (mode == M_PANEL) return panel_on;' in s3t_h and 'return !slow_ui_off;' in s3t_h
      and '!g_screen3d_now' not in native[native.find('extern "C" __declspec(dllexport) void ffxvr_on_clear_twin('):native.find('/// Mirrors a resource copy onto the twins')])
check('cinema-subs: at Present the finished frame\'s UI goes to the text layer (or the floating panel over the screen) before uidepth and xr_frame; the markers pass is not run on cinema frames',
      'screen.text = ui.tex; screen.text_shift = pl.shift; ui.tex = nullptr;' in native and 'ui.over_screen = true;' in native
      and native.find('s3_text_frame(screen, ui);') < native.find('uid_present(ui.tex != nullptr && (!screen.on || ui.over_screen) && e1 != nullptr, ui);') < native.find('xr_frame(xe1, xe2, xused, &screen, &ui, &out);')
      and 'if (!g_screen3d_now && (g_markers_3d || g_odv_on || odt_wanted() || sphl_wanted())) draw_markers_both(' in native
      and 'ID3D11Texture2D* text;' in xr_h and 'float text_shift;' in xr_h and 'bool  over_screen;' in xr_h)
check('cinema-subs: the text layer: two quads with the screen\'s pose and size, LEFT shifted +x and RIGHT -x along the screen, the UI panel\'s swapchain and flags; over the screen, under the hands; never with the panel',
      'const float ax[3] = { screen->text_shift, 0.f, 0.f }; float off[3]; q_rot(screen->q, ax, off);' in xf
      and 'const float sg = i == 0 ? 1.f : -1.f;' in xf and 'q.eyeVisibility = i == 0 ? XR_EYE_VISIBILITY_LEFT : XR_EYE_VISIBILITY_RIGHT;' in xf
      and xf.count('XR_COMPOSITION_LAYER_BLEND_TEXTURE_SOURCE_ALPHA_BIT | XR_COMPOSITION_LAYER_UNPREMULTIPLIED_ALPHA_BIT') == 2
      and 'if (t_src && submit_eye(3, screen->text)) {' in xf and 'q.size = { screen->width, screen->width * 9.f / 16.f };' in xf
      and xf.find('layers[nl++] = reinterpret_cast<XrCompositionLayerBaseHeader*>(&quad_r);') < xf.find('layers[nl++] = reinterpret_cast<XrCompositionLayerBaseHeader*>(&tq[0]);') < xf.find('if (have_hands) layers[nl++]')
      and 'const bool ui_base = !use_screen || (stereo_screen && ui != nullptr && ui->over_screen && !have_text);' in xf
      and 'const XrCompositionLayerBaseHeader* layers[10] = {' in xf and 'const XrCompositionLayerBaseHeader* layers[10] = {' in xe)
check('cinema-subs: the text is held like the UI panel, a fresh frame without it ends the hold, and the extra frames re-send it (world-locked) and the panel over the screen',
      'g_held.have_text = true; g_held.text_age = 0;' in xf and 'if (ok) g_held.base_text = have_text;' in xf and 'if (!t_src && !held) g_held.have_text = false;' in xf
      and 'g_last_sent.have_text = base && have_text;' in xf and 'g_last_sent.ui_over = base && have_ui && use_screen;' in xf
      and 'if (g_held.stereo && g_last_sent.have_text && g_eye[3].ever_released) {' in xe
      and '(!g_held.use_screen || (g_held.stereo && g_last_sent.ui_over))' in xe)
check('cinema-subs: on the cinema screen with its text split off a late 3D layer (Holy\'s target) stays in the stereo picture whatever late_3d_layer says',
      'g_l3d.set((g_screen3d_now && ui_split_now()) ? 1 : mode, battle != 0, static_cast<int32_t>(magic), g_frames);' in native)
check('cinema-subs review: the cursor rules (the legacy hide list, the pointer rule) act only off the cinema screen, where the markers pass draws the replacement',
      'const bool cur_rules = (g_ui_hide_cursor || g_hide_pointers) && !g_screen3d_now;' in native
      and 'if (g_ui_hide_w != 0 || g_ui_hide_notex || cur_rules) {' in native
      and 'if (!hide && cur_rules && g_draw_kind == 1 && g_draw_n >= 6 && g_draw_n % 6 == 0) {' in native
      and 'if (!hide && (g_ui_hide_cursor || g_hide_pointers) && g_draw_kind' not in native)
check('cinema-subs review: the flashback filter stays in the cinema picture (per eye, layer and specks, any dream_overlay); the text never nearer than 0.5 m unless the limit is',
      'const bool cinema = g_screen3d_now;' in native
      and 'if (g_dream_mode == 0 && !cinema) {' in native and 'if ((g_dream_mode == 2 && layer) || cinema) {' in native
      and 'constexpr float k_near_min = 0.5f;' in s3t_h and 'const float lo_near = o.z_pop < k_near_min ? o.z_pop : k_near_min;' in s3t_h)
check('cinema-subs: the unit test is wired into run.sh (step 9)',
      '"$here/../s3text/s3text_test.cpp" -o "$tmp/ffxvr_s3text_test"' in run_sh and '"$tmp/ffxvr_s3text_test"' in run_sh)
check('cinema-subs: "Cinema text" is in setup.md, README, the zip\'s README, INSTALL-ALPHA and the tester checklist',
      'Text: the game\'s subtitles, text boxes, menus and battle window ("Cinema text"' in setup_md
      and all('"Cinema text"' in read(r) for r in ('README.md', 'packaging/README-zip.md', 'INSTALL-ALPHA.md', 'docs/tester-checklist.md')))

# ---------------------------------------------------------------------------------------------------------------------
print()
print('release: placeholders')
# ---------------------------------------------------------------------------------------------------------------------
# A doc written before a fact is known carries a placeholder of one token, NAME_TBD (the first was FFX60FPS_VERSION_TBD,
# the FFX-60fps version a tester found to work; filled in on 20 Dec 2026 as pre-release 0.4). A normal run only lists
# them; the release step (docs/release.md section 7, step 2) runs this file with FFXVR_RELEASE=1, and then any placeholder
# left in the player's docs, the tools or the CHANGELOG is a FAIL, so none reaches a release.
TBD = re.compile(r'\b[A-Z0-9]+(?:_[A-Z0-9]+)*_TBD\b')
tbd = [f'{rel}:{n} {m.group(0)}' for rel in old_scan + ['CHANGELOG.md'] for n, ln in enumerate(read(rel).splitlines(), 1)
       for m in TBD.finditer(ln)]
if os.environ.get('FFXVR_RELEASE') == '1':
    check('release: no placeholder (FFX60FPS_VERSION_TBD or any other NAME_TBD) left in the player\'s docs, tools or CHANGELOG',
          not tbd, ', '.join(tbd) or 'none')
else:
    line('SKIP', 'release: no placeholder (FFX60FPS_VERSION_TBD or any other NAME_TBD) left (a FAIL only with FFXVR_RELEASE=1)',
         ', '.join(tbd) or 'none now')

print()
print('FAILED: %d check(s)' % fails if fails else 'All pins pass')
sys.exit(1 if fails else 0)
