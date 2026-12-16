<#
  00-prereqs.ps1
  Installs/verifies the build toolchain: Ventoy, aria2, 7-Zip, and the
  Windows ADK + WinPE add-on (needed only for the custom WinPE build).

  Uses winget when available (cleanest). Falls back to printing manual
  download links. Safe to re-run — it only installs what's missing.
#>
[CmdletBinding()]
param(
    [switch]$SkipADK   # pass if you will use Hiren's PE instead of building your own
)

. "$PSScriptRoot\Panacea.Config.ps1"
Assert-Admin
Write-Step "$($Panacea.Name) — checking build prerequisites"

# winget IDs for the toolchain. ADK + PE add-on are separate packages.
$pkgs = @(
    @{ Id='Ventoy.Ventoy';            Name='Ventoy';              Cmd=$null     },
    @{ Id='aria2.aria2';              Name='aria2 (downloader)';  Cmd='aria2c'  },
    @{ Id='7zip.7zip';                Name='7-Zip';               Cmd=$null     }
)
if (-not $SkipADK) {
    $pkgs += @{ Id='Microsoft.WindowsADK'; Name='Windows ADK';          Cmd=$null }
    $pkgs += @{ Id='Microsoft.ADKPEAddon'; Name='Windows PE add-on';    Cmd=$null }
}

$haveWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $haveWinget) {
    Write-Warn2 'winget not found. Install "App Installer" from the Microsoft Store, or install the items below manually:'
    foreach ($p in $pkgs) { Write-Info "  - $($p.Name)" }
    Write-Info '  Ventoy:   https://www.ventoy.net/en/download.html'
    Write-Info '  aria2:    https://github.com/aria2/aria2/releases'
    Write-Info '  7-Zip:    https://www.7-zip.org/'
    Write-Info '  ADK+PE:   https://learn.microsoft.com/windows-hardware/get-started/adk-install'
    return
}

foreach ($p in $pkgs) {
    Write-Step "Ensuring: $($p.Name)"
    # Already present? (winget list is the reliable check)
    $installed = winget list --id $p.Id --exact 2>$null | Select-String $p.Id
    if ($installed) {
        Write-Ok "$($p.Name) already installed."
        continue
    }
    Write-Info "Installing $($p.Name) via winget..."
    winget install --id $p.Id --exact --accept-source-agreements --accept-package-agreements -h
    if ($LASTEXITCODE -eq 0) { Write-Ok "$($p.Name) installed." }
    else { Write-Warn2 "winget returned $LASTEXITCODE for $($p.Name). Install it manually if the build later fails." }
}

# Confirm the ADK WinPE tooling is actually on PATH-ish locations the build script expects.
if (-not $SkipADK) {
    $adkRoot = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit"
    $copype  = Join-Path $adkRoot 'Windows Preinstallation Environment\copype.cmd'
    if (Test-Path $copype) { Write-Ok "ADK WinPE tooling found: $copype" }
    else { Write-Warn2 "ADK WinPE add-on not detected yet. If 03-build-winpe.ps1 fails, reboot and re-run, or install the 'Windows PE add-on for the ADK' manually." }
}

Write-Step 'Prerequisites check complete.'
Write-Info 'Next: 01-flash-ventoy.ps1 to prepare the USB.'
