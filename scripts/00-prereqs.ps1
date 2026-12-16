<#
  00-prereqs.ps1
  Verifies/installs the build toolchain:
    - Ventoy, aria2, 7-Zip  -> downloaded directly into .tools\  (reliable under admin)
    - Windows ADK + WinPE add-on -> winget (machine-scope; works elevated)

  Why not winget for all of them? winget refuses USER-scope packages (Ventoy, aria2,
  7-Zip ship as user-scope) when PowerShell is elevated — and the rest of the build
  requires elevation. Downloading the portable tools ourselves sidesteps that entirely
  and puts them where every Panacea script already looks (.tools\).

  Safe to re-run — it only fetches what's missing.
#>
[CmdletBinding()]
param(
    [switch]$SkipADK   # pass if you will use Hiren's PE instead of building your own
)

. "$PSScriptRoot\Panacea.Config.ps1"
Assert-Admin
Write-Step "$($Panacea.Name) — checking build prerequisites"
New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null

# --- Ventoy (portable, direct download) ------------------------------------
Write-Step 'Ventoy (bootable USB tool)'
if (Get-ToolExe 'VentoyCLI.exe') { Write-Ok 'Ventoy already present.' }
else {
    $u = Get-LatestGithubAssetUrl -Repo 'ventoy/Ventoy' -Pattern 'ventoy-.*-windows\.zip'
    if (Install-LocalZipTool -Name 'ventoy' -Url $u) { Write-Ok 'Ventoy downloaded to .tools\ventoy.' }
    else { Write-Warn2 'Could not auto-download Ventoy. Get the Windows zip from https://www.ventoy.net/en/download.html and pass -VentoyPath to 01-flash-ventoy.ps1.' }
}

# --- aria2 (resumable downloader, direct download) -------------------------
Write-Step 'aria2 (downloader)'
if (Get-ToolExe 'aria2c.exe') { Write-Ok 'aria2 already present.' }
else {
    $u = Get-LatestGithubAssetUrl -Repo 'aria2/aria2' -Pattern 'aria2-.*-win-64bit-build1\.zip'
    if (Install-LocalZipTool -Name 'aria2' -Url $u) { Write-Ok 'aria2 downloaded to .tools\aria2.' }
    else { Write-Warn2 'Could not auto-download aria2. Get it from https://github.com/aria2/aria2/releases' }
}

# --- 7-Zip (for .7z tool payloads; .zip uses built-in Expand-Archive) ------
Write-Step '7-Zip'
$sz = Get-ToolExe '7z.exe'; if (-not $sz) { $sz = Get-ToolExe '7zr.exe' }
if ($sz) { Write-Ok "7-Zip present: $sz" }
else {
    # 7zr.exe is a standalone console build that extracts .7z with no install.
    $dir = Join-Path $ToolsDir '7zip'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    try {
        Invoke-WebRequest -UseBasicParsing -Uri 'https://www.7-zip.org/a/7zr.exe' -OutFile (Join-Path $dir '7zr.exe') -Headers @{ 'User-Agent'='Panacea' }
        Write-Ok '7zr.exe downloaded to .tools\7zip.'
    } catch { Write-Warn2 'Could not download 7-Zip. .7z tool payloads may not extract; .zip payloads still work via Expand-Archive.' }
}

# --- Windows ADK + WinPE add-on (winget, machine scope) --------------------
if (-not $SkipADK) {
    $haveWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
    foreach ($id in @('Microsoft.WindowsADK','Microsoft.WindowsADK.WinPEAddon')) {
        Write-Step "Ensuring: $id"
        if (-not $haveWinget) { Write-Warn2 "winget not found. Install the ADK + 'Windows PE add-on' manually: https://learn.microsoft.com/windows-hardware/get-started/adk-install"; break }
        $installed = winget list --id $id --exact 2>$null | Select-String $id
        if ($installed) { Write-Ok "$id already installed."; continue }
        winget install --id $id --exact --scope machine --accept-source-agreements --accept-package-agreements -h
        if ($LASTEXITCODE -eq 0) { Write-Ok "$id installed." }
        else { Write-Warn2 "winget returned $LASTEXITCODE for $id. If 03-build-winpe.ps1 later fails, install the ADK + WinPE add-on manually." }
    }
    $adkRoot = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit"
    $copype  = Join-Path $adkRoot 'Windows Preinstallation Environment\copype.cmd'
    if (Test-Path $copype) { Write-Ok "ADK WinPE tooling found." }
    else { Write-Warn2 "ADK WinPE add-on not detected yet. Install the 'Windows PE add-on for the ADK' if 03 fails." }
}

Write-Step 'Prerequisites check complete.'
Write-Info 'Portable tools live in .tools\ ; next: 01-flash-ventoy.ps1.'
