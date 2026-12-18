#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Pins for the move to Fahrenheit 1.0.0 (docs/fahrenheit-1.0.md). Run from the repository root:

    python3 tests/pins.py

Prints one line per check. Phase 1 checks (the build) print PASS or FAIL; the script exits 1 if any fails.
Phase 2 checks (the player's tools and the docs) print TODO while they still name the old Fahrenheit or .NET,
and DONE once they no longer do; they never fail the run. Reads files only: no PowerShell, no compiler, no network.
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
net_major = ps_string(paths, 'FfxvrDotnetMajor')
tfm = ps_string(paths, 'FfxvrTfm')

print('Phase 1: the build')

m = re.search(r'<Project\s+Sdk="Fahrenheit\.Sdk/([^"]+)"', csproj)
sdk = m.group(1) if m else None
check('csproj Fahrenheit.Sdk version equals $FfxvrFhVersion', sdk is not None and sdk == fh_ver,
      f'csproj {sdk}, paths.ps1 {fh_ver}')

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

print()
print('Phase 2: the player\'s tools and the docs (TODO until the next phase; never a failure)')
old_fh = [r'\.NET 10\b', r'Runtime\.10\b', r'dotnet/10\b', r'SDK\.10\b', r'alpha12', r'7e85839', r"-Filter '10\.\*'", r'\| 10\.0\.\d+ \|']
phase2 = ['packaging/install-mod.ps1', 'packaging/README-zip.md', 'tools/check-setup.ps1', 'tools/run-ffx.ps1',
          'tools/paths.ps1', 'tools/install-fahrenheit.ps1', 'README.md', 'INSTALL-ALPHA.md', 'docs/setup.md',
          'docs/tester-checklist.md', 'docs/release.md', '.github/release-template.md', '.github/ISSUE_TEMPLATE/bug_report.yml']
for rel in phase2:
    if not os.path.isfile(os.path.join(ROOT, rel)):
        continue
    h = hits(rel, old_fh)
    if h:
        lines = sorted({n for n, _ in h})
        shown = ', '.join(str(n) for n in lines[:8]) + (' ...' if len(lines) > 8 else '')
        line('TODO', f'{rel} still names the old Fahrenheit / .NET', f'{len(lines)} lines ({shown})')
    else:
        line('DONE', f'{rel} names no old Fahrenheit / .NET')
cs = read('tools/check-setup.ps1')
if re.search(r"alpha\(\\d\+\)\$'\s*-and\s*\[int\]\$Matches\[1\]\s*-lt\s*12", cs):
    line('TODO', 'check-setup still fails only Fahrenheit alphas before 12 (1.0.x policy: fail every 1.0.0-alpha)')
else:
    line('DONE', 'check-setup version policy changed')

print()
print('FAILED: %d check(s)' % fails if fails else 'Phase 1 pins: all pass')
sys.exit(1 if fails else 0)
