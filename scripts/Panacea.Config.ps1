<#
  Panacea.Config.ps1
  Shared settings + helpers, dot-sourced by every build script.
  RENAME THE WHOLE PROJECT by changing $Panacea.Name below.
#>

# ---------------------------------------------------------------------------
# Project identity (change $Name to rebrand everything)
# ---------------------------------------------------------------------------
$script:Panacea = [ordered]@{
    Name        = 'Panacea'
    Version     = '1.0.0'
    # Folders on the USB, relative to its root
    IsoRoot     = 'ISO'
    ToolsRoot   = 'tools'
    DocsRoot    = 'docs'
    VentoyRoot  = 'ventoy'
}

# ---------------------------------------------------------------------------
# Paths (resolved relative to the repo, not the current directory)
# ---------------------------------------------------------------------------
$script:RepoRoot   = Split-Path -Parent $PSScriptRoot           # ..\panacea
$script:ConfigDir  = Join-Path $RepoRoot 'config'
$script:ManifestDir= Join-Path $RepoRoot 'manifest'
$script:WinPEDir   = Join-Path $RepoRoot 'winpe'
$script:PwResetDir = Join-Path $RepoRoot 'passwordreset'
$script:StagingDir = Join-Path $RepoRoot '.staging'             # downloads land here before deploy
$script:LockFile   = Join-Path $RepoRoot 'panacea.lock.json'    # records verified hashes

# ---------------------------------------------------------------------------
# Console helpers — consistent, readable output
# ---------------------------------------------------------------------------
function Write-Step  ($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Write-Ok    ($m) { Write-Host "    [ok]   $m" -ForegroundColor Green }
function Write-Warn2 ($m) { Write-Host "    [warn] $m" -ForegroundColor Yellow }
function Write-Err   ($m) { Write-Host "    [ERR]  $m" -ForegroundColor Red }
function Write-Info  ($m) { Write-Host "    $m" -ForegroundColor Gray }

# ---------------------------------------------------------------------------
# Require an elevated session (flashing, DISM, mounting all need admin)
# ---------------------------------------------------------------------------
function Assert-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Err 'This script must be run from an elevated (Administrator) PowerShell.'
        throw 'Elevation required.'
    }
}

# ---------------------------------------------------------------------------
# Load a manifest JSON
# ---------------------------------------------------------------------------
function Get-Manifest ($fileName) {
    $p = Join-Path $ManifestDir $fileName
    if (-not (Test-Path $p)) { throw "Manifest not found: $p" }
    return Get-Content $p -Raw | ConvertFrom-Json
}

# ---------------------------------------------------------------------------
# SHA256 compare helper (returns $true on match)
# ---------------------------------------------------------------------------
function Test-Sha256 ($Path, $Expected) {
    if ([string]::IsNullOrWhiteSpace($Expected)) { return $null }   # nothing to compare
    $actual = (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToLower()
    return ($actual -eq $Expected.ToLower())
}

# NOTE: this file is dot-sourced (not imported as a module), so its functions and
# variables are already visible to the caller. No Export-ModuleMember needed.
