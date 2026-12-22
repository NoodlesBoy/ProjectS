param(
    [Parameter(Mandatory = $true)]
    [string]$PatchZip,
    [switch]$Apply,
    [switch]$Force,
    [switch]$SkipVerify,
    [string]$GodotExe = "",
    [string]$PythonExe = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$env:PYTHONUTF8 = "1"
$env:PYTHONUNBUFFERED = "1"

$CollabDir = $PSScriptRoot
$ProjectDir = Split-Path -Parent (Split-Path -Parent $CollabDir)
$PyScript = Join-Path $CollabDir "chronicles_collab.py"
$LocalPathsFile = Join-Path $ProjectDir ".agent_out\collab\local_paths.json"

function Resolve-PyExe {
    param([string]$ExplicitPath)
    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) { return (Resolve-Path -LiteralPath $ExplicitPath).Path }
    if (-not [string]::IsNullOrWhiteSpace($env:PYTHON_EXE) -and (Test-Path -LiteralPath $env:PYTHON_EXE)) { return (Resolve-Path -LiteralPath $env:PYTHON_EXE).Path }
    if (Test-Path -LiteralPath $LocalPathsFile) {
        try {
            $lp = Get-Content -LiteralPath $LocalPathsFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($lp.python_exe -and (Test-Path -LiteralPath $lp.python_exe)) { return $lp.python_exe }
        } catch {}
    }
    foreach ($cmdName in @("python", "python3")) {
        $c = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($c -and $c.Source -and $c.Source -notmatch 'WindowsApps') { return $c.Source }
    }
    $pyCmd = Get-Command "py" -ErrorAction SilentlyContinue
    if ($pyCmd -and $pyCmd.Source) {
        try {
            $res = (& $pyCmd.Source -3 -c "import sys; print(sys.executable)" 2>$null | Select-Object -Last 1).Trim()
            if ($res -and (Test-Path -LiteralPath $res)) { return $res }
        } catch {}
    }
    if ($env:LOCALAPPDATA) {
        foreach ($glob in @("Programs\Python\Python*\python.exe", "Python\pythoncore-*\python.exe")) {
            $hits = Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA $glob) -File -ErrorAction SilentlyContinue | Sort-Object FullName -Descending
            if ($hits) { return $hits[0].FullName }
        }
    }
    throw "Could not resolve Python 3 executable. Pass -PythonExe <path> or run setup_env.ps1."
}

Write-Host "[INPUT]  [------------------------]   0.0% | Starting Patch ZIP import & verification..."
$ResolvedPy = Resolve-PyExe -ExplicitPath $PythonExe
$cliArgs = @("-u", $PyScript, "--project-dir", $ProjectDir, "import-patch", "--patch", $PatchZip)
if ($Apply) { $cliArgs += "--apply" }
if ($Force) { $cliArgs += "--force" }
if ($SkipVerify) { $cliArgs += "--skip-verify" }
if (-not [string]::IsNullOrWhiteSpace($GodotExe)) { $cliArgs += @("--godot-exe", $GodotExe) }

& $ResolvedPy @cliArgs
exit $LASTEXITCODE
