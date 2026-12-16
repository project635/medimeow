<#
  05-verify.ps1
  Confirms the USB payload matches what was downloaded: re-hashes each ISO on the
  USB and compares to panacea.lock.json (written by 02). Reports missing / changed.
#>
[CmdletBinding()]
param([string]$Drive)

. "$PSScriptRoot\Panacea.Config.ps1"
Write-Step "$($Panacea.Name) — verify USB payload"

if (-not (Test-Path $LockFile)) { Write-Err "No lock file ($LockFile). Run 02-download-isos.ps1 first."; return }
if (-not $Drive) {
    $vol = Get-Volume | Where-Object FileSystemLabel -eq 'Ventoy' | Select-Object -First 1
    if (-not $vol) { Write-Err 'No Ventoy volume found. Pass -Drive X.'; return }
    $Drive = "$($vol.DriveLetter):"
}
$Drive  = $Drive.TrimEnd(':') + ':'
$isoBase = Join-Path $Drive $Panacea.IsoRoot
$lock = Get-Content $LockFile -Raw | ConvertFrom-Json

$ok = 0; $bad = 0; $missing = 0
foreach ($it in $lock.items) {
    if ($it.file -notmatch '\.iso$') { continue }   # verify ISOs (large, boot-critical)
    $p = Join-Path (Join-Path $isoBase $it.dest) $it.file
    if (-not (Test-Path $p)) { Write-Warn2 "MISSING: $($it.dest)/$($it.file)"; $missing++; continue }
    Write-Info "hashing $($it.file) ..."
    $h = (Get-FileHash $p -Algorithm SHA256).Hash
    if ($it.sha256 -and ($h -ieq $it.sha256)) { Write-Ok "$($it.file)"; $ok++ }
    elseif ($it.sha256) { Write-Err "CHANGED: $($it.file) (hash differs from download)"; $bad++ }
    else { Write-Warn2 "no recorded hash for $($it.file) — present but unverified"; }
}

Write-Step "Verify summary:  $ok ok, $bad changed, $missing missing"
if ($bad -or $missing) { Write-Warn2 'Re-run 02 (download) and 04 (deploy) for the affected items.' }
else { Write-Ok 'All recorded ISOs present and intact. Safe to boot-test.' }
