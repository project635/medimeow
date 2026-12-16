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
$script:ToolsDir   = Join-Path $RepoRoot '.tools'              # portable build tools (Ventoy, aria2, 7-Zip)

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

# ---------------------------------------------------------------------------
# Portable-tool handling. We download Ventoy/aria2/7-Zip straight into .tools\
# rather than via winget, because winget refuses user-scope packages when run
# elevated (and the whole build needs elevation). These resolvers find a tool
# wherever it lives: our .tools\ first, then PATH, fixed locations, winget dirs.
# ---------------------------------------------------------------------------

# Direct download URL of the first GitHub release asset matching $Pattern.
function Get-LatestGithubAssetUrl {
    param([string]$Repo, [string]$Pattern)
    try {
        $rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -Headers @{ 'User-Agent'='Panacea' }
        $a = $rel.assets | Where-Object { $_.name -match $Pattern } | Select-Object -First 1
        if ($a) { return $a.browser_download_url }
    } catch { Write-Warn2 "GitHub lookup failed for ${Repo}: $($_.Exception.Message)" }
    return $null
}

# Download a .zip into .tools\<name>\ and expand it (uses built-in Expand-Archive,
# so no 7-Zip is needed to bootstrap). Idempotent.
function Install-LocalZipTool {
    param([string]$Name, [string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { return $false }
    $dir = Join-Path $ToolsDir $Name
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $zip = Join-Path $dir "$Name.zip"
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $zip -Headers @{ 'User-Agent'='Panacea' }
        Expand-Archive -Path $zip -DestinationPath $dir -Force
        Remove-Item $zip -Force -ErrorAction SilentlyContinue
        return $true
    } catch { Write-Err "Download/extract failed for ${Name}: $($_.Exception.Message)"; return $false }
}

# Locate an exe by file name. Returns a full path or $null.
function Get-ToolExe {
    param([string]$ExeName)
    # 1. our own .tools\ (where 00-prereqs puts the portable tools)
    if (Test-Path $ToolsDir) {
        $hit = Get-ChildItem $ToolsDir -Recurse -Filter $ExeName -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    # 2. already on PATH
    $cmd = Get-Command $ExeName -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    # 3. common fixed install locations
    foreach ($f in @("$env:ProgramFiles\7-Zip\$ExeName", "${env:ProgramFiles(x86)}\7-Zip\$ExeName")) {
        if (Test-Path $f) { return $f }
    }
    # 4. winget install dirs (Packages = real exe, Links = shims)
    foreach ($r in @("$env:LOCALAPPDATA\Microsoft\WinGet\Packages", "$env:LOCALAPPDATA\Microsoft\WinGet\Links")) {
        if (Test-Path $r) {
            $hit = Get-ChildItem $r -Recurse -Filter $ExeName -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($hit) { return $hit.FullName }
        }
    }
    return $null
}

# NOTE: this file is dot-sourced (not imported as a module), so its functions and
# variables are already visible to the caller. No Export-ModuleMember needed.
