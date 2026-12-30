# selftest-paths.ps1 - a check of tools\paths.ps1 to run once on Windows PowerShell 5.1 (a developer's tool; not in the
# player zip). The Fahrenheit 1.0 changes to the scripts were written where no PowerShell could run them: this runs the
# parts that can be tested without touching anything.
#
# READ-ONLY: it changes nothing, installs nothing and uses no network. It dot-sources paths.ps1 and runs its pure
# functions over case tables. The same tables are in the comments next to those functions and in tests\pins.py, which
# checks that they agree and runs Python copies of the functions over them:
#   - the Fahrenheit version policy            Get-FfxvrFhVerdict
#   - the Visual C++ version comparison        Get-FfxvrVcState
#   - the load order's lines                   Get-FfxvrLoadOrder
#   - FFX-60fps's CFG-MENU line in fps60.ini   Get-FfxvrFps60CfgMenu, Set-FfxvrFps60CfgMenuOff (on text only: no file)
#   - and its PERF-002 line                    Get-FfxvrFps60Perf002, Set-FfxvrFps60Perf002Off (the same, on text only)
#   - a session logs folder's name as a time   Get-FfxvrLogSessionTime (Fahrenheit's logs\<yyyyMMdd_HHmmss>\)
#   - "is this override a full path"           Test-FfxvrFullPath, and Find-FfxvrFh with a wrong FFXVR_FH_DIR (set for
#                                              this process only, and put back)
#   - the settings in the global state file    Get-FfxvrSettingsPart, Test-FfxvrSettingsDamaged, Get-FfxvrSettingsKind
#   - the player's own data's folders          Get-FfxvrPlayerDir (Fahrenheit's state folder: hands\, fmvdepth\)
# Then it shows, without judging, what the detection finds on this PC. One line a case, PASS or FAIL, and a one-line
# summary; the exit code is the number of FAIL lines.
#
# Run with:
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\selftest-paths.ps1

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'paths.ps1')

$script:StPass = 0
$script:StFail = 0
function Test-StCase([string]$What, [string]$Got, [string]$Want) {
    if ($Got -ceq $Want) { $script:StPass++; Write-Host ('PASS  {0}: {1}' -f $What, $Got) }
    else { $script:StFail++; Write-Host ('FAIL  {0}: got {1}, expected {2}' -f $What, $Got, $Want) -ForegroundColor Red }
}
function Get-StYesNo($Value) { if ($Value) { return 'yes' } else { return 'no' } }

try {
    Write-Host "selftest-paths: Windows PowerShell $($PSVersionTable.PSVersion); Fahrenheit $FfxvrFhVersion ($($FfxvrFhCommit.Substring(0, 7)); built against Fahrenheit.Sdk $FfxvrFhSdkVersion), .NET $FfxvrDotnetMajor, Visual C++ $FfxvrVcMin"

    # ---------------------------------------------------------------- the Fahrenheit version policy
    Write-Host ''
    Write-Host '[Get-FfxvrFhVerdict: the Fahrenheit version policy]'
    $verdictCases = @(
        @('1.1.0+c649d2906c51db5f647f0d63c33a7e1bafea777c', 'tested'),
        @('1.1.0+c649d29', 'tested'),
        @('1.0.0+4892fc6cb28402ca23b23b4f81d9cb02cdcc544b', 'tested'),
        @('1.0.0+4892fc6', 'tested'),
        @(' 1.0.0 + 4892fc6 ', 'tested'),
        @('1.0.0', 'supported'),
        @('1.0.0+0123456789abcdef', 'supported'),
        @('1.0.1+0123456', 'supported'),
        @('1.0.12', 'supported'),
        @('1.1.0', 'supported'),
        @('1.1.0+0123456', 'supported'),
        @('1.1.3+abcdef0', 'supported'),
        @('1.0.0+c649d29', 'supported'),
        @('1.1.0+4892fc6', 'supported'),
        @('1.0.1+4892fc6', 'supported'),
        @('', 'unknown'),
        @('banana', 'unknown'),
        @('1.0.0-alpha12+7e85839aaaaaaaa', 'old'),
        @('1.0.0-alpha3', 'old'),
        @('1.0.0-rc1+4892fc6', 'old'),
        @('0.9.5+abcdef0', 'old'),
        @('1.2.0', 'untested'),
        @('2.0.0', 'untested'),
        @('1.0.1-beta1', 'untested'),
        @('1.1.0-rc1', 'untested'),
        @('1.1.0-rc1+c649d29', 'untested'),
        @('1.0', 'unknown'),
        @('1.0.0.0', 'unknown')
    )
    foreach ($c in $verdictCases) { Test-StCase ("'" + $c[0] + "'") (Get-FfxvrFhVerdict $c[0]) $c[1] }

    # ---------------------------------------------------------------- the Visual C++ version comparison
    # Each case: Installed, 'major.minor.build' ($null: the Bld value is absent), the answer. $null, $null: no registry key.
    # The lowest version is given here (14.52.37029), so the table does not move with $FfxvrVcMin.
    Write-Host ''
    Write-Host '[Get-FfxvrVcState: the Visual C++ Redistributable against 14.52.37029, as one version]'
    $vcCases = @(
        @($null, $null, 'missing'),
        @(0, '14.52.37029', 'missing'),
        @(1, $null, 'missing'),
        @(1, '14.52.37028', 'old'),
        @(1, '14.51.99999', 'old'),
        @(1, '13.99.99999', 'old'),
        @(1, '14.52.37029', 'ok'),
        @(1, '14.52.37030', 'ok'),
        @(1, '14.60.100', 'ok'),
        @(1, '15.0.0', 'ok'),
        @(1, '14.44.35211', 'old'),
        @(1, '14.100.0', 'ok')
    )
    foreach ($c in $vcCases) {
        $raw = $null
        $name = 'no key'
        if ($null -ne $c[0]) {
            $raw = @{ Installed = $c[0]; Major = 14; Minor = 52; Bld = $null }
            $name = "Installed $($c[0]), no Bld"
            if ($null -ne $c[1]) {
                $part = "$($c[1])".Split('.')
                $raw.Major = [int]$part[0]; $raw.Minor = [int]$part[1]; $raw.Bld = [int]$part[2]
                $name = "Installed $($c[0]), $($c[1])"
            }
        }
        Test-StCase $name (Get-FfxvrVcState $raw '14.52.37029') $c[2]
    }

    # ---------------------------------------------------------------- the load order's lines
    # Each case: add or remove (the id 'ffxvr') or before (the id 'pack' added with -Before 'ffxvr'), the file's lines, the
    # lines after, Had, Changed. _ stands for a space, | separates lines.
    Write-Host ''
    Write-Host '[Get-FfxvrLoadOrder: mods\loadorder with an id added or removed (_ is a space, | a line break)]'
    $loCases = @(
        @('add', '', 'ffxvr', 'no', 'yes'),
        @('add', 'ffxvr', 'ffxvr', 'yes', 'no'),
        @('add', 'other|ffxvr', 'other|ffxvr', 'yes', 'no'),
        @('add', 'other', 'other|ffxvr', 'no', 'yes'),
        @('add', 'ffxvr_|other', 'ffxvr|other', 'yes', 'yes'),
        @('add', '_FFXVR|other|ffxvr', 'ffxvr|other', 'yes', 'yes'),
        @('add', 'other||ffxvr', 'other|ffxvr', 'yes', 'yes'),
        @('add', '_other_|ffxvr', '_other_|ffxvr', 'yes', 'no'),
        @('remove', 'other|ffxvr_', 'other', 'yes', 'yes'),
        @('remove', 'other', 'other', 'no', 'no'),
        @('remove', 'ffxvr', '', 'yes', 'yes'),
        @('remove', 'ffxvr|other|FFXVR', 'other', 'yes', 'yes'),
        @('before', 'other|ffxvr', 'other|pack|ffxvr', 'no', 'yes'),
        @('before', 'ffxvr', 'pack|ffxvr', 'no', 'yes'),
        @('before', 'other', 'pack|other', 'no', 'yes'),
        @('before', '', 'pack', 'no', 'yes'),
        @('before', 'ffxvr|pack', 'ffxvr|pack', 'yes', 'no'),
        @('before', 'other|_FFXVR|pack_', 'other|_FFXVR|pack', 'yes', 'yes'),
        @('before', 'other|_FFXVR', 'other|pack|_FFXVR', 'no', 'yes')
    )
    foreach ($c in $loCases) {
        $before = @()
        if ($c[1] -ne '') { $before = @($c[1].Replace('_', ' ').Split('|')) }
        if ($c[0] -eq 'before') { $r = Get-FfxvrLoadOrder $before 'pack' -Before 'ffxvr' }
        else { $r = Get-FfxvrLoadOrder $before 'ffxvr' -Remove:($c[0] -eq 'remove') }
        $got = (@($r.Lines) -join '|').Replace(' ', '_') + ' Had ' + (Get-StYesNo $r.Had) + ' Changed ' + (Get-StYesNo $r.Changed)
        $shown = '(no lines)'
        if ($c[1] -ne '') { $shown = $c[1] }
        Test-StCase ($c[0] + ' ' + $shown) $got ($c[2] + ' Had ' + $c[3] + ' Changed ' + $c[4])
    }

    # ---------------------------------------------------------------- FFX-60fps's CFG-MENU line in fps60.ini
    # Each case: the file's text, the state read, the text after Set-FfxvrFps60CfgMenuOff (= unchanged). | is CRLF, ~ LF,
    # _ a space, > a tab, ^ a UTF-8 BOM (as ISO-8859-1), (empty) an empty file.
    Write-Host ''
    Write-Host '[Get-FfxvrFps60CfgMenu / Set-FfxvrFps60CfgMenuOff: CFG-MENU in fps60.ini (| CRLF, ~ LF, _ a space, > a tab, ^ a BOM)]'
    $cfgCases = @(
        @('[rows]|CFG-MENU=0|', 'off', '='),
        @('[rows]|CFG-MENU=1|', 'on', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=2|', 'on', '[rows]|CFG-MENU=0|'),
        @('[rows]|SMOOTH=1|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|'),
        @('[fps60]|fps=90|', 'unset', '[fps60]|fps=90|[rows]|CFG-MENU=0|'),
        @('[fps60]~fps=90', 'unset', '[fps60]~fps=90~[rows]~CFG-MENU=0~'),
        @('[ROWS]~__cfg-menu_=_0__;off~', 'off', '='),
        @('>[rows]>|CFG-MENU>=>1|', 'on', '>[rows]>|CFG-MENU=0|'),
        @('[_rows_]|CFG-MENU=0|', 'unset', '[_rows_]|CFG-MENU=0|[rows]|CFG-MENU=0|'),
        @('[rows]_;_x|CFG-MENU=0|', 'off', '='),
        @('[rows|CFG-MENU=0|', 'unset', '[rows|CFG-MENU=0|[rows]|CFG-MENU=0|'),
        @('[rows]|[x|CFG-MENU=0|', 'off', '='),
        @('[rows]|;CFG-MENU=0|#CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|;CFG-MENU=0|#CFG-MENU=0|'),
        @('[rows]|CFG-MENU-SCROLL=0|CFG-MENU=1', 'on', '[rows]|CFG-MENU-SCROLL=0|CFG-MENU=0'),
        @('[fps60]|CFG-MENU=0|[rows]|SMOOTH=1|', 'unset', '[fps60]|CFG-MENU=0|[rows]|CFG-MENU=0|SMOOTH=1|'),
        @('[rows]|SMOOTH=1|[fps60]|fps=90|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|[fps60]|fps=90|'),
        @('[rows]|SMOOTH=1|[rows]|CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|SMOOTH=1|[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=0|[rows]|CFG-MENU=1|', 'off', '='),
        @('[rows]|CFG-MENU=off|', 'unset', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=|', 'unset', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU|CFG-MENU=0|', 'unset', '[rows]|CFG-MENU=0|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=0x0|', 'off', '='),
        @('[rows]|CFG-MENU=08|', 'off', '='),
        @('[rows]|CFG-MENU=0x10|', 'on', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=0x|', 'unset', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU="0"|', 'off', '='),
        @('[rows]|CFG-MENU="_0"|', 'off', '='),
        @('[rows]|CFG-MENU="0|', 'unset', '[rows]|CFG-MENU=0|'),
        @('[rows]|CFG-MENU=1|CFG-MENU=0|', 'on', '[rows]|CFG-MENU=0|CFG-MENU=0|'),
        @('[rows]~CFG-MENU=1|x=1~', 'on', '[rows]~CFG-MENU=0|x=1~'),
        @('(empty)', 'unset', '[rows]|CFG-MENU=0|'),
        @('[rows]', 'unset', '[rows]|CFG-MENU=0'),
        @('^[rows]|CFG-MENU=0|', 'unset', '^[rows]|CFG-MENU=0|[rows]|CFG-MENU=0|'),
        @('^;x|[rows]|CFG-MENU=0|', 'off', '=')
    )
    $stBom = "$([char]0xEF)$([char]0xBB)$([char]0xBF)"   # a UTF-8 BOM read as ISO-8859-1
    foreach ($c in $cfgCases) {
        $t = ''
        if ($c[0] -ne '(empty)') { $t = $c[0].Replace('|', "`r`n").Replace('~', "`n").Replace('_', ' ').Replace('>', "`t").Replace('^', $stBom) }
        $st = (Get-FfxvrFps60CfgMenu $t).State
        $s = Set-FfxvrFps60CfgMenuOff $t
        $shown = '='
        if ($s.Changed) { $shown = $s.Text.Replace("`r`n", '|').Replace("`n", '~').Replace(' ', '_').Replace("`t", '>').Replace($stBom, '^') }
        $again = Set-FfxvrFps60CfgMenuOff $s.Text   # a second pass changes nothing
        if ($again.Changed -or (Get-FfxvrFps60CfgMenu $s.Text).State -ne 'off') { $shown += ' (not off after one pass)' }
        Test-StCase $c[0] ($st + ' ' + $shown) ($c[1] + ' ' + $c[2])
    }

    # ---------------------------------------------------------------- FFX-60fps's PERF-002 line in fps60.ini (0.3.0-alpha.1)
    # The same reader and writer for another row (Get-FfxvrFps60Row / Set-FfxvrFps60RowOff, through the PERF-002 pair).
    # Each case: 'perf002', the file's text, the state read, the text after Set-FfxvrFps60Perf002Off (= unchanged).
    Write-Host ''
    Write-Host '[Get-FfxvrFps60Perf002 / Set-FfxvrFps60Perf002Off: PERF-002 in fps60.ini (| CRLF, ~ LF, _ a space)]'
    $p2Cases = @(
        @('perf002', '[rows]|PERF-002=0|', 'off', '='),
        @('perf002', '[rows]|PERF-002=1|', 'on', '[rows]|PERF-002=0|'),
        @('perf002', '[rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=1|', 'on', '[rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=0|'),
        @('perf002', '[rows]|PERF-002-FPS=55|PERF-002=1|', 'on', '[rows]|PERF-002-FPS=55|PERF-002=0|'),
        @('perf002', '[rows]|PERF-002-FPS=0|', 'unset', '[rows]|PERF-002=0|PERF-002-FPS=0|'),
        @('perf002', '[rows]|CFG-MENU=0|', 'unset', '[rows]|PERF-002=0|CFG-MENU=0|'),
        @('perf002', '[rows]|CFG-MENU=0|PERF-002=1|', 'on', '[rows]|CFG-MENU=0|PERF-002=0|'),
        @('perf002', '[rows]~perf-002_=_0_;_VR~', 'off', '='),
        @('perf002', '[fps60]|PERF-002=0|[rows]|PERF-002=1|', 'on', '[fps60]|PERF-002=0|[rows]|PERF-002=0|'),
        @('perf002', '[fps60]|fps=90|', 'unset', '[fps60]|fps=90|[rows]|PERF-002=0|'),
        @('perf002', '(empty)', 'unset', '[rows]|PERF-002=0|')
    )
    foreach ($c in $p2Cases) {
        $t = ''
        if ($c[1] -ne '(empty)') { $t = $c[1].Replace('|', "`r`n").Replace('~', "`n").Replace('_', ' ').Replace('>', "`t").Replace('^', $stBom) }
        $st = (Get-FfxvrFps60Perf002 $t).State
        $s = Set-FfxvrFps60Perf002Off $t
        $shown = '='
        if ($s.Changed) { $shown = $s.Text.Replace("`r`n", '|').Replace("`n", '~').Replace(' ', '_').Replace("`t", '>').Replace($stBom, '^') }
        $again = Set-FfxvrFps60Perf002Off $s.Text   # a second pass changes nothing
        if ($again.Changed -or (Get-FfxvrFps60Perf002 $s.Text).State -ne 'off') { $shown += ' (not off after one pass)' }
        Test-StCase ('PERF-002 ' + $c[1]) ($st + ' ' + $shown) ($c[2] + ' ' + $c[3])
    }
    # Both rows, one after the other, on FFX-60fps's shipped [rows] (no CFG-MENU line, PERF-002=1): both off, one [rows].
    $t = "[fps60]`r`nfps=60`r`n[rows]`r`nSMOOTH=1`r`nPERF-002=1`r`n"
    $t = (Set-FfxvrFps60Perf002Off (Set-FfxvrFps60CfgMenuOff $t).Text).Text
    Test-StCase 'CFG-MENU then PERF-002 on the shipped [rows]' ($t.Replace("`r`n", '|')) '[fps60]|fps=60|[rows]|CFG-MENU=0|SMOOTH=1|PERF-002=0|'

    # ---------------------------------------------------------------- a session logs folder's name (0.2.0-alpha.1)
    Write-Host ''
    Write-Host '[Get-FfxvrLogSessionTime: a folder under Fahrenheit''s logs, named yyyyMMdd_HHmmss (UTC)]'
    $sessCases = @(
        @('20261220_134501', '2026-12-20 13:45:01'),
        @('20270101_000000', '2027-01-01 00:00:00'),
        @('notes', 'none'),
        @('20261220_134501_2', 'none'),
        @('20261220_1345', 'none'),
        @('20261340_000000', 'none'),
        @(' 20261220_134501', 'none'),
        @('2026122_1345011', 'none')
    )
    foreach ($c in $sessCases) {
        $st = Get-FfxvrLogSessionTime $c[0]
        $got = 'none'
        if ($null -ne $st) { $got = $st.ToString('yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture) }
        Test-StCase ("'" + $c[0] + "'") $got $c[1]
    }

    # ---------------------------------------------------------------- the settings (0.2.0-alpha.1)
    Write-Host ''
    Write-Host '[Get-FfxvrSettingsPart: the settings part of the global state file (| a line break)]'
    $partCases = @(
        @('', '0', 'no'),
        @('a=1|b=2', '2', 'no'),
        @('[settings]|a=1|# c=3', '1', 'no'),
        @('[settings]|a=1|[grips]|g=1', '1', 'yes'),
        @('[SETTINGS]|a=1|[settings]|b=2', '2', 'no'),
        @('a=1|[other]|b=2|[settings]|c=3', '1', 'yes'),
        @(' [grips] |a=1', '0', 'yes')
    )
    foreach ($c in $partCases) {
        $r = Get-FfxvrSettingsPart ($c[0] -replace '\|', "`n")
        Test-StCase ("'" + $c[0] + "'") "keys $($r.Keys) rest $(Get-StYesNo $r.Rest)" "keys $($c[1]) rest $($c[2])"
    }
    Write-Host ''
    Write-Host '[Test-FfxvrSettingsDamaged: not a settings text (| a line break, \0 a NUL)]'
    $dmgCases = @(
        @('', 'fine'),
        @('[settings]', 'fine'),
        @('a=1', 'fine'),
        @('# only a comment', 'fine'),
        @('garbage|more', 'damaged'),
        @('a=1|\0', 'damaged'),
        @('x|=1', 'damaged')
    )
    foreach ($c in $dmgCases) {
        $t = ($c[0] -replace '\|', "`n").Replace('\0', [string][char]0)
        $got = 'fine'; if (Test-FfxvrSettingsDamaged $t) { $got = 'damaged' }
        Test-StCase ("'" + $c[0] + "'") $got $c[1]
    }
    Write-Host ''
    Write-Host '[Get-FfxvrSettingsKind: which file the mod uses at its next start (state keys, damaged, ini keys)]'
    $kindCases = @(
        @(0, 'no', 0, 'none'), @(5, 'no', 0, 'state'), @(5, 'no', 7, 'state'), @(0, 'no', 7, 'ini'),
        @(0, 'yes', 7, 'ini'), @(0, 'yes', 0, 'damaged'), @(3, 'yes', 0, 'damaged'), @(3, 'yes', 7, 'ini')
    )
    foreach ($c in $kindCases) { Test-StCase ("{0} {1} {2}" -f $c[0], $c[1], $c[2]) (Get-FfxvrSettingsKind $c[0] ($c[1] -eq 'yes') $c[2]) $c[3] }

    # ---------------------------------------------------------------- the player's own data (0.2.0-alpha.2)
    Write-Host ''
    Write-Host '[Get-FfxvrPlayerDir: Fahrenheit''s state folder for the mod, and its hands\ and fmvdepth\ (Fahrenheit folder, kind)]'
    $dataCases = @(
        @('C:\G\fahrenheit', 'state', 'C:\G\fahrenheit\state\global\ffxvr'),
        @('C:\G\fahrenheit', 'hands', 'C:\G\fahrenheit\state\global\ffxvr\hands'),
        @('C:\G\fahrenheit\', 'fmvdepth', 'C:\G\fahrenheit\state\global\ffxvr\fmvdepth'),
        @('D:\Fh', 'HANDS', 'D:\Fh\state\global\ffxvr\hands'),
        @('', 'hands', 'none'),
        @('C:\G\fahrenheit', 'art', 'none'),
        @('C:\G\fahrenheit', '', 'none')
    )
    foreach ($c in $dataCases) {
        $got = Get-FfxvrPlayerDir $c[0] $c[1]
        if ($null -eq $got) { $got = 'none' }
        Test-StCase ("'" + $c[0] + "' " + $c[1]) $got $c[2]
    }

    # ---------------------------------------------------------------- an override must be a full path
    Write-Host ''
    Write-Host '[Test-FfxvrFullPath: a drive letter, a colon and a slash, or a share]'
    $pathCases = @(
        @('D:\Games\Fahrenheit', 'yes'),
        @('d:/Games/Fahrenheit', 'yes'),
        @('\\server\share\fh', 'yes'),
        @('C:\', 'yes'),
        @('\foo', 'no'),
        @('C:foo', 'no'),
        @('foo', 'no'),
        @('..\fahrenheit', 'no'),
        @('', 'no'),
        @('C:', 'no')
    )
    foreach ($c in $pathCases) { Test-StCase ("'" + $c[0] + "'") (Get-StYesNo (Test-FfxvrFullPath $c[0])) $c[1] }

    # The finder with a wrong FFXVR_FH_DIR: an error, never a fall back. The variable is set for this process only and put
    # back (assigning $null removes it).
    Write-Host ''
    Write-Host '[Find-FfxvrFh: a wrong override is an error, not a fall back to <game>\fahrenheit]'
    $envBefore = $env:FFXVR_FH_DIR
    try {
        foreach ($wrong in @('\ffxvr-selftest', 'C:ffxvr-selftest', 'C:\ffxvr-selftest-no-such-folder')) {
            $env:FFXVR_FH_DIR = $wrong
            $f = Find-FfxvrFh 'C:\ffxvr-selftest-no-such-game'
            $got = 'no error'
            if ($f.Error -and $f.Override -and -not $f.Found) { $got = 'an error' }
            Test-StCase "FFXVR_FH_DIR = '$wrong'" $got 'an error'
        }
        $env:FFXVR_FH_DIR = $null
        if ($FfxvrFhOverride) {
            Write-Host '      (tools\paths.local.ps1 sets $FfxvrFhOverride: the case without an override is skipped)'
        } else {
            $f = Find-FfxvrFh 'C:\ffxvr-selftest-no-such-game'
            $got = "$($f.Dir), found $(Get-StYesNo $f.Found), override $(Get-StYesNo $f.Override), error '$($f.Error)'"
            Test-StCase 'no override' $got "C:\ffxvr-selftest-no-such-game\fahrenheit, found no, override no, error ''"
        }
    } finally { $env:FFXVR_FH_DIR = $envBefore }

    # ---------------------------------------------------------------- what this PC has (shown, not judged)
    Write-Host ''
    Write-Host '[This PC: what the detection finds (shown, not judged, except that there are four rows)]'
    $pre = @(Get-FfxvrPrereqs)
    Test-StCase 'Get-FfxvrPrereqs gives four rows' "$($pre.Count)" '4'
    foreach ($q in $pre) { Write-Host ('      {0,-15} {1,-8} {2}' -f $q.Short, $q.State, $q.Found) }
    foreach ($arch in 'x86', 'x64') {
        $reg = Get-FfxvrDotnetRegistered $arch
        $list = @($reg | Where-Object { $_ })
        $shown = 'none'
        if ($list.Count -gt 0) { $shown = $list -join ' | ' }
        Write-Host "      registered $arch .NET location(s): $shown"
    }
    $game = Find-FfxvrGame
    if (-not $game) { Write-Host '      game folder: not found' }
    else {
        Write-Host "      game folder: $game"
        $f = Find-FfxvrFh $game
        if ($f.Error) { Write-Host "      Fahrenheit: $($f.Error)" }
        else {
            Write-Host "      Fahrenheit: $($f.Dir) (found: $(Get-StYesNo $f.Found); from $($f.Source))"
            $dll = [IO.Path]::Combine($f.Dir, 'bin', 'fh.dll')
            if (Test-Path -LiteralPath $dll) {
                $pv = "$((Get-Item -LiteralPath $dll).VersionInfo.ProductVersion)"
                Write-Host "      fh.dll: '$pv' -> $(Get-FfxvrFhVerdict $pv)"
            }
            $sf = Get-FfxvrSettingsFile $f.Dir
            if ($sf.Error) { Write-Host "      settings: $($sf.Error)" }
            else { Write-Host "      settings: $($sf.Kind), $($sf.Path) (state keys $($sf.StateKeys), old ffxvr.ini keys $($sf.IniKeys), migrated: $(Get-StYesNo ($sf.Migrated.Count -gt 0)))" }
            $pd = Get-FfxvrPlayerData $f.Dir
            Write-Host ("      your own data: {0}; hand packs {1}; .fvd files {2} there, {3} still in the mod folder" -f $pd.StateDir, $(if ($pd.Packs.Count -gt 0) { ($pd.Packs | ForEach-Object { "$($_.Name) ($($_.Where))" }) -join ', ' } else { 'none' }), $pd.FvdState.Count, $pd.FvdMod.Count)
        }
    }
} catch {
    $script:StFail++
    Write-Host ("FAIL  the self-test stopped at line {0}: {1}" -f $_.InvocationInfo.ScriptLineNumber, $_.Exception.Message) -ForegroundColor Red
}

Write-Host ''
Write-Host ('selftest-paths: {0} PASS, {1} FAIL' -f $script:StPass, $script:StFail)
exit $script:StFail
