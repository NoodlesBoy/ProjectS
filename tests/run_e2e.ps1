param(
    [switch]$SkipImport,
    [string]$Filter = "",
    [string]$GodotExe = "",
    [string]$ProjectDir = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$env:PYTHONUTF8 = "1"

function Resolve-GodotExecutable {
    param(
        [string]$ExplicitPath,
        [string]$ProjRoot
    )
    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        if (Test-Path -LiteralPath $ExplicitPath) {
            return (Resolve-Path -LiteralPath $ExplicitPath).Path
        }
        throw "Specified -GodotExe does not exist: $ExplicitPath"
    }
    if (-not [string]::IsNullOrWhiteSpace($env:GODOT_EXE) -and (Test-Path -LiteralPath $env:GODOT_EXE)) {
        return (Resolve-Path -LiteralPath $env:GODOT_EXE).Path
    }
    $localPathsFile = Join-Path $ProjRoot ".agent_out\collab\local_paths.json"
    if (Test-Path -LiteralPath $localPathsFile) {
        try {
            $lp = Get-Content -LiteralPath $localPathsFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($lp.godot_exe -and (Test-Path -LiteralPath $lp.godot_exe)) {
                return (Resolve-Path -LiteralPath $lp.godot_exe).Path
            }
        } catch {
            # Ignore malformed local_paths.json and continue fallback lookup
        }
    }
    foreach ($cmdName in @("godot", "godot4", "Godot_v4.7", "Godot_v4.7.2")) {
        $cmd = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source)) {
            return $cmd.Source
        }
    }
    $searchDirs = @()
    if ($env:USERPROFILE) {
        $searchDirs += (Join-Path $env:USERPROFILE "Desktop")
        $searchDirs += (Join-Path $env:USERPROFILE "Downloads")
    }
    if ($env:ProgramFiles) {
        $searchDirs += $env:ProgramFiles
    }
    if (${env:ProgramFiles(x86)}) {
        $searchDirs += ${env:ProgramFiles(x86)}
    }
    if ($env:LOCALAPPDATA) {
        $searchDirs += (Join-Path $env:LOCALAPPDATA "Programs")
    }
    foreach ($dir in $searchDirs) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $directMatches = Get-ChildItem -LiteralPath $dir -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch "console" } |
            Sort-Object Name -Descending
        if ($directMatches) {
            return $directMatches[0].FullName
        }
        $subDirs = Get-ChildItem -LiteralPath $dir -Filter "Godot*" -Directory -ErrorAction SilentlyContinue
        foreach ($sd in $subDirs) {
            $subMatches = Get-ChildItem -LiteralPath $sd.FullName -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch "console" } |
                Sort-Object Name -Descending
            if ($subMatches) {
                return $subMatches[0].FullName
            }
        }
    }
    throw "Could not resolve Godot executable. Pass -GodotExe <path>, set GODOT_EXE, or run tools\collab\setup_env.ps1."
}

$GodotExe = Resolve-GodotExecutable -ExplicitPath $GodotExe -ProjRoot $ProjectDir

$LogsDir = Join-Path $ProjectDir ".agent_out\logs"
$TestsOutDir = Join-Path $ProjectDir ".agent_out\tests"
$GdIgnore = Join-Path $ProjectDir ".agent_out\.gdignore"

New-Item -ItemType Directory -Force $LogsDir | Out-Null
New-Item -ItemType Directory -Force $TestsOutDir | Out-Null
if (-not (Test-Path $GdIgnore)) {
    Set-Content -Path $GdIgnore -Value ""
}

$ImportLog = Join-Path $LogsDir "import.log"
$ParseLog = Join-Path $LogsDir "parse_check.log"
$ParseJson = Join-Path $TestsOutDir "parse_check.json"
$GutLog = Join-Path $LogsDir "gut.log"
$JunitXml = Join-Path $TestsOutDir "junit.xml"

function Get-NonBenignErrors {
    param([string[]]$Lines)
    $hits = @()
    foreach ($line in $Lines) {
        if ($line -match '^(SCRIPT ERROR:|Parse Error:|SHADER ERROR:|ERROR:)') {
            # Filter known Godot 4.7.2 shutdown leak noise
            if ($line -match '^ERROR:\s+\d+\s+resources still in use at exit') { continue }
            $hits += $line
        }
    }
    return $hits
}

function Invoke-NativeLogged {
    param(
        [Parameter(Mandatory = $true)][string]$ExePath,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$LogPath
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $outputLines = & $ExePath @Arguments 2>&1 | ForEach-Object {
            if ($_ -is [System.Management.Automation.ErrorRecord]) {
                $_.ToString()
            } else {
                [string]$_
            }
        }
        $rc = $LASTEXITCODE
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $joined = if ($outputLines) { ($outputLines -join [Environment]::NewLine) + [Environment]::NewLine } else { "" }
        [System.IO.File]::WriteAllText($LogPath, $joined, $utf8NoBom)
        return $rc
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

$overallOk = $true

if (-not $SkipImport) {
    $importedDir = Join-Path $ProjectDir ".godot\imported"
    $needsDoublePass = -not (Test-Path -LiteralPath $importedDir)
    if ($needsDoublePass) {
        Write-Host "[Step A] Clean checkout detected (.godot/imported missing). Running pre-warm Godot --import --quit..."
        $PrewarmLog = Join-Path $LogsDir "import_prewarm.log"
        $null = Invoke-NativeLogged -ExePath $GodotExe -Arguments @("--headless", "--path", $ProjectDir, "--import", "--quit") -LogPath $PrewarmLog
    }
    Write-Host "[Step A] Running authoritative Godot --import --quit..."
    $rcA = Invoke-NativeLogged -ExePath $GodotExe -Arguments @("--headless", "--path", $ProjectDir, "--import", "--quit") -LogPath $ImportLog
    $importLines = if (Test-Path $ImportLog) { Get-Content $ImportLog -Encoding UTF8 } else { @() }
    $importErrs = Get-NonBenignErrors $importLines
    Write-Host "[Step A] exit=$rcA errors=$($importErrs.Count)"
    if ($rcA -ne 0 -or $importErrs.Count -gt 0) {
        $overallOk = $false
        $importErrs | ForEach-Object { Write-Host "  IMPORT_ERR: $_" }
    }
    $projGodotPath = Join-Path $ProjectDir "project.godot"
    if (Test-Path -LiteralPath $projGodotPath) {
        $projText = Get-Content -LiteralPath $projGodotPath -Raw -Encoding UTF8
        if ($projText -notmatch 'window/stretch/aspect="keep"') {
            Write-Host "  IMPORT_ERR: project.godot lost window/stretch/aspect=`"keep`" after --import"
            $overallOk = $false
        }
    }
}

Write-Host "[Step B] Running in-process parse check..."
if (Test-Path $ParseJson) { Remove-Item $ParseJson -Force }
$rcB = Invoke-NativeLogged -ExePath $GodotExe -Arguments @("--headless", "--path", $ProjectDir, "-s", "res://tests/run_parse_check.gd") -LogPath $ParseLog
$parseLines = if (Test-Path $ParseLog) { Get-Content $ParseLog -Encoding UTF8 } else { @() }
$parseErrs = Get-NonBenignErrors $parseLines
$parseFailedCount = -1
$parseTotalCount = 0
if (Test-Path $ParseJson) {
    $pj = Get-Content $ParseJson -Raw -Encoding UTF8 | ConvertFrom-Json
    $parseFailedCount = [int]$pj.failed_count
    $parseTotalCount = [int]$pj.total
}
Write-Host "[Step B] exit=$rcB total=$parseTotalCount failed=$parseFailedCount log_errors=$($parseErrs.Count)"
if ($rcB -ne 0 -or $parseFailedCount -ne 0 -or $parseErrs.Count -gt 0) {
    $overallOk = $false
    $parseErrs | ForEach-Object { Write-Host "  PARSE_ERR: $_" }
}

Write-Host "[Step C] Running GUT 9.7.1 headless suite..."
if (Test-Path $JunitXml) { Remove-Item $JunitXml -Force }
$gutArgs = @(
    "--headless", "--path", $ProjectDir,
    "-s", "res://addons/gut/gut_cmdln.gd",
    "-gconfig=", "-gdir=res://tests", "-ginclude_subdirs",
    "-gprefix=test_", "-gsuffix=.gd", "-gexit",
    "-gignore_pause", "-gdisable_colors",
    "-gjunit_xml_file=res://.agent_out/tests/junit.xml"
)
if (-not [string]::IsNullOrWhiteSpace($Filter)) {
    $gutArgs += "-gselect=$Filter"
}
$rcC = Invoke-NativeLogged -ExePath $GodotExe -Arguments $gutArgs -LogPath $GutLog

$gutLines = if (Test-Path $GutLog) { Get-Content $GutLog -Encoding UTF8 } else { @() }
$gutFatal = @()
foreach ($line in $gutLines) {
    if ($line -match 'Some GUT class_names have not been imported') { $gutFatal += $line }
    if ($line -match '^(SCRIPT ERROR:|Parse Error:|SHADER ERROR:)') { $gutFatal += $line }
}

$totalTests = 0
$passCount = 0
$failCount = 0
$skipped = 0
$pendingM3 = 0
$pendingM4 = 0

if (Test-Path $JunitXml) {
    [xml]$xml = Get-Content $JunitXml -Raw -Encoding UTF8
    $testcases = $xml.SelectNodes("//testcase")
    $totalTests = $testcases.Count
    foreach ($tc in $testcases) {
        $st = if ($tc.Attributes["status"]) { $tc.Attributes["status"].Value } else { "" }
        $skipNode = $tc.SelectSingleNode("skipped")
        if ($skipNode -ne $null -or $st -eq "pending") {
            $skipped++
            $txt = if ($skipNode -ne $null) { $skipNode.InnerText } else { "" }
            if ($txt -match 'PENDING_M3') { $pendingM3++ }
            elseif ($txt -match 'PENDING_M4') { $pendingM4++ }
        } elseif ($st -eq "fail" -or $tc.SelectSingleNode("failure") -ne $null -or $tc.SelectSingleNode("error") -ne $null) {
            $failCount++
        } else {
            $passCount++
        }
    }
} else {
    Write-Host "[Step C] ERROR: junit.xml missing!"
    $overallOk = $false
}

Write-Host "[Step C] rc=$rcC Total=$totalTests PASS=$passCount FAIL=$failCount PENDING_M3=$pendingM3 PENDING_M4=$pendingM4 OtherSkipped=$($skipped - $pendingM3 - $pendingM4)"

if ($rcC -ne 0 -or $totalTests -le 0 -or $failCount -gt 0 -or $gutFatal.Count -gt 0) {
    $overallOk = $false
    $gutFatal | ForEach-Object { Write-Host "  GUT_FATAL: $_" }
}

if ($overallOk) {
    Write-Host "E2E_STATUS: PASS"
    exit 0
} else {
    Write-Host "E2E_STATUS: FAIL"
    exit 1
}
