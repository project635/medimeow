<#
  build-all.ps1   (RUN AS ADMINISTRATOR)
  One-command orchestrator for a full Panacea build.

  It is deliberately STEP-GATED: flashing erases a disk and building WinPE takes
  time, so each phase pauses for confirmation unless you pass -Unattended.

  Typical first build:
      .\build-all.ps1

  Rebuild payload only (USB already flashed, ISOs already downloaded):
      .\build-all.ps1 -SkipPrereqs -SkipFlash -SkipWinPE -SkipDownload
#>
[CmdletBinding()]
param(
    [switch]$SkipPrereqs,
    [switch]$SkipFlash,
    [switch]$SkipDownload,
    [switch]$SkipWinPE,
    [switch]$SkipDeploy,
    [switch]$SkipVerify,
    [switch]$Unattended,          # don't pause between phases (still confirms the disk wipe)
    [switch]$AcceptUnverified
)

. "$PSScriptRoot\Panacea.Config.ps1"
Assert-Admin
Write-Host ""
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host "   $($Panacea.Name) build  v$($Panacea.Version)" -ForegroundColor Cyan
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Info ("Mode: " + $(if ($Unattended) { 'unattended' } else { 'interactive' }) + $(if ($AcceptUnverified) { ' | accept-unverified downloads' } else { '' }))

function Phase($title, $block) {
    Write-Host ""
    Write-Host "  >> PHASE: $title" -ForegroundColor Magenta
    if (-not $Unattended) {
        $a = Read-Host "     Run this phase? (Y/n/skip)"
        if ($a -eq 'n')    { throw "Stopped by user at: $title" }
        if ($a -eq 'skip') { Write-Warn2 "Skipped: $title"; return }
    }
    & $block
}

try {
    if (-not $SkipPrereqs)  { Phase 'Prerequisites'        { & "$PSScriptRoot\00-prereqs.ps1" } }
    if (-not $SkipFlash)    { Phase 'Flash Ventoy (ERASES USB)' { & "$PSScriptRoot\01-flash-ventoy.ps1" -GPT } }
    if (-not $SkipDownload) { Phase 'Download ISOs + tools' { & "$PSScriptRoot\02-download-isos.ps1" -AcceptUnverified:$AcceptUnverified } }
    if (-not $SkipWinPE)    { Phase 'Build custom WinPE'    { & "$PSScriptRoot\03-build-winpe.ps1" } }
    if (-not $SkipDeploy)   { Phase 'Deploy payload to USB' { & "$PSScriptRoot\04-deploy-payload.ps1" } }
    if (-not $SkipVerify)   { Phase 'Verify payload'        { & "$PSScriptRoot\05-verify.ps1" } }

    Write-Host ""
    Write-Ok "$($Panacea.Name) build finished. Safely eject the USB and boot-test on a spare machine."
    Write-Info 'Boot: insert USB -> boot menu / F-key -> pick the USB -> Panacea menu appears.'
} catch {
    Write-Err $_.Exception.Message
    Write-Info 'Fix the issue and re-run build-all.ps1 with the -Skip* flags for phases already done.'
}
