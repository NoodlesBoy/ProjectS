param(
    [string]$GodotExe = "",
    [string]$PythonExe = "",
    [switch]$SkipImport
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$env:PYTHONUTF8 = "1"

$CollabDir = $PSScriptRoot
$ProjectDir = Split-Path -Parent (Split-Path -Parent $CollabDir)
$CollabOutDir = Join-Path $ProjectDir ".agent_out\collab"
$LocalPathsFile = Join-Path $CollabOutDir "local_paths.json"
$GdIgnore = Join-Path $ProjectDir ".agent_out\.gdignore"

New-Item -ItemType Directory -Force $CollabOutDir | Out-Null
if (-not (Test-Path -LiteralPath $GdIgnore)) {
    [System.IO.File]::WriteAllText($GdIgnore, "", (New-Object System.Text.UTF8Encoding($false)))
}

$existingCfg = $null
if (Test-Path -LiteralPath $LocalPathsFile) {
    try {
        $existingCfg = Get-Content -LiteralPath $LocalPathsFile -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        $existingCfg = $null
    }
}

function Test-UsablePython {
    param([string]$ExePath)
    if ([string]::IsNullOrWhiteSpace($ExePath) -or -not (Test-Path -LiteralPath $ExePath)) {
        return $false
    }
    if ($ExePath -match 'WindowsApps') {
        try {
            $out = & $ExePath -c "import sys; print(sys.executable)" 2>$null
            return ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($out))
        } catch {
            return $false
        }
    }
    return $true
}

function Resolve-PythonInteractive {
    param([string]$ExplicitPath, $SavedCfg)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        if (Test-UsablePython $ExplicitPath) {
            return (Resolve-Path -LiteralPath $ExplicitPath).Path
        }
        throw "Specified -PythonExe is not valid: $ExplicitPath"
    }
    if (-not [string]::IsNullOrWhiteSpace($env:PYTHON_EXE) -and (Test-UsablePython $env:PYTHON_EXE)) {
        return (Resolve-Path -LiteralPath $env:PYTHON_EXE).Path
    }
    if ($SavedCfg -and $SavedCfg.python_exe -and (Test-UsablePython $SavedCfg.python_exe)) {
        return (Resolve-Path -LiteralPath $SavedCfg.python_exe).Path
    }
    foreach ($cmdName in @("python", "python3")) {
        $cmd = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-UsablePython $cmd.Source)) {
            return $cmd.Source
        }
    }
    $pyCmd = Get-Command "py" -ErrorAction SilentlyContinue
    if ($pyCmd -and $pyCmd.Source) {
        try {
            $resolved = (& $pyCmd.Source -3 -c "import sys; print(sys.executable)" 2>$null | Select-Object -Last 1).Trim()
            if (Test-UsablePython $resolved) {
                return $resolved
            }
        } catch {}
    }
    if ($env:LOCALAPPDATA) {
        foreach ($glob in @("Programs\Python\Python*\python.exe", "Python\pythoncore-*\python.exe")) {
            $hits = Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA $glob) -File -ErrorAction SilentlyContinue | Sort-Object FullName -Descending
            if ($hits) {
                return $hits[0].FullName
            }
        }
    }
    if ([Environment]::UserInteractive) {
        $entered = Read-Host "Enter full path to python.exe"
        if (Test-UsablePython $entered) {
            return (Resolve-Path -LiteralPath $entered).Path
        }
    }
    throw "Could not resolve Python 3 executable. Pass -PythonExe <path> or set PYTHON_EXE."
}

function Resolve-GodotInteractive {
    param([string]$ExplicitPath, $SavedCfg)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        if (Test-Path -LiteralPath $ExplicitPath) {
            return (Resolve-Path -LiteralPath $ExplicitPath).Path
        }
        throw "Specified -GodotExe does not exist: $ExplicitPath"
    }
    if (-not [string]::IsNullOrWhiteSpace($env:GODOT_EXE) -and (Test-Path -LiteralPath $env:GODOT_EXE)) {
        return (Resolve-Path -LiteralPath $env:GODOT_EXE).Path
    }
    if ($SavedCfg -and $SavedCfg.godot_exe -and (Test-Path -LiteralPath $SavedCfg.godot_exe)) {
        return (Resolve-Path -LiteralPath $SavedCfg.godot_exe).Path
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
    if ($env:ProgramFiles) { $searchDirs += $env:ProgramFiles }
    if (${env:ProgramFiles(x86)}) { $searchDirs += ${env:ProgramFiles(x86)} }
    if ($env:LOCALAPPDATA) { $searchDirs += (Join-Path $env:LOCALAPPDATA "Programs") }
    foreach ($dir in $searchDirs) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $direct = Get-ChildItem -LiteralPath $dir -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch "console" } | Sort-Object Name -Descending
        if ($direct) { return $direct[0].FullName }
        $subs = Get-ChildItem -LiteralPath $dir -Filter "Godot*" -Directory -ErrorAction SilentlyContinue
        foreach ($sd in $subs) {
            $subHits = Get-ChildItem -LiteralPath $sd.FullName -Filter "*Godot*.exe" -File -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch "console" } | Sort-Object Name -Descending
            if ($subHits) { return $subHits[0].FullName }
        }
    }
    if ([Environment]::UserInteractive) {
        $entered = Read-Host "Enter full path to Godot 4.7.2 executable (Godot*.exe)"
        if (-not [string]::IsNullOrWhiteSpace($entered) -and (Test-Path -LiteralPath $entered)) {
            return (Resolve-Path -LiteralPath $entered).Path
        }
    }
    throw "Could not resolve Godot executable. Pass -GodotExe <path> or set GODOT_EXE."
}

Write-Host "[SETUP] [####--------------------]  20.0% | Locating Python 3..."
$ResolvedPython = Resolve-PythonInteractive -ExplicitPath $PythonExe -SavedCfg $existingCfg
Write-Host "[SETUP] [##########--------------]  40.0% | Locating Godot 4.7.2..."
$ResolvedGodot = Resolve-GodotInteractive -ExplicitPath $GodotExe -SavedCfg $existingCfg

$payload = @{
    godot_exe = $ResolvedGodot
    python_exe = $ResolvedPython
    updated_at = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
} | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText($LocalPathsFile, ($payload + "`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host "[SETUP] [##############----------]  60.0% | Saved local toolchain paths"
Write-Host "Saved local toolchain paths to: $LocalPathsFile"
Write-Host "  Godot : $ResolvedGodot"
Write-Host "  Python: $ResolvedPython"

# Check optional art-pipeline Python packages (Pillow, numpy) without failing setup
$artCheck = & $ResolvedPython -c "import PIL, numpy; print('OK')" 2>$null
if ($LASTEXITCODE -eq 0 -and $artCheck -match "OK") {
    Write-Host "  Art pipeline packages (Pillow, numpy): OK"
} else {
    Write-Host "  NOTE: Pillow/numpy not detected in $ResolvedPython. Collab scripts still work; run 'pip install pillow numpy' if using process_art_sheet.py."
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

if (-not $SkipImport) {
    $logsDir = Join-Path $ProjectDir ".agent_out\logs"
    New-Item -ItemType Directory -Force $logsDir | Out-Null
    $importedDir = Join-Path $ProjectDir ".godot\imported"
    $needsDouble = -not (Test-Path -LiteralPath $importedDir)
    if ($needsDouble) {
        Write-Host "[SETUP] [#################-------]  70.0% | Clean checkout: running Godot --import pass 1/2 (pre-warm)..."
        $preLog = Join-Path $logsDir "setup_import_prewarm.log"
        $null = Invoke-NativeLogged -ExePath $ResolvedGodot -Arguments @("--headless", "--path", $ProjectDir, "--import", "--quit") -LogPath $preLog
    }
    Write-Host "[SETUP] [####################----]  85.0% | Running Godot --import --quit..."
    $impLog = Join-Path $logsDir "setup_import.log"
    $rcImp = Invoke-NativeLogged -ExePath $ResolvedGodot -Arguments @("--headless", "--path", $ProjectDir, "--import", "--quit") -LogPath $impLog
    if ($rcImp -ne 0) {
        throw "Godot --import exited with code $rcImp. See $impLog"
    }
    $pgPath = Join-Path $ProjectDir "project.godot"
    $pgRaw = Get-Content -LiteralPath $pgPath -Raw -Encoding UTF8
    if ($pgRaw -notmatch 'window/stretch/aspect="keep"') {
        throw 'CRITICAL: project.godot lost window/stretch/aspect="keep" after --import!'
    }
    Write-Host "[SETUP] [########################] 100.0% | Godot import complete and window/stretch/aspect=`"keep`" verified."
} else {
    Write-Host "[SETUP] [########################] 100.0% | Environment setup complete (skipped --import)."
}

Write-Host "SETUP_ENV_OK"
exit 0
