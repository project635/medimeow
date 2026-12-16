<#
  Create-LocalAdmin.ps1   (runs inside Panacea WinPE)
  Tool-free offline access method: swaps the Ease-of-Access / Sticky Keys helper on
  the OFFLINE Windows install for cmd.exe, so that at the normal login screen you get
  a SYSTEM command prompt. From there you reset a password or create a local admin.

  Legitimate use only: machines you own or are authorized to service. This is the
  standard, documented recovery technique — physical access already implies this
  capability under the Windows local-account model.

  It does NOT touch Microsoft-account passwords (those are online). For those, use
  the SYSTEM prompt to create a NEW local admin instead.

  Always offers to RESTORE the original helper afterward (option 3). Leaving the swap
  in place is a security hole — restore it when done.
#>
$ErrorActionPreference = 'Stop'

function Pause2 { Read-Host "`n  Press Enter to continue" | Out-Null }

Clear-Host
Write-Host "  Panacea — Offline Access / Local Admin helper" -ForegroundColor Cyan
Write-Host "  ------------------------------------------------" -ForegroundColor DarkCyan

# --- Find offline Windows installations ------------------------------------
$targets = @()
foreach ($d in (Get-Volume | Where-Object DriveLetter).DriveLetter) {
    $util = "${d}:\Windows\System32\utilman.exe"
    $sam  = "${d}:\Windows\System32\config\SAM"
    if ((Test-Path $util) -and (Test-Path $sam)) { $targets += "${d}:" }
}
if (-not $targets) {
    Write-Host "`n  No offline Windows installation found on any volume." -ForegroundColor Yellow
    Write-Host "  If the disk is BitLocker-encrypted, unlock it first:" -ForegroundColor Yellow
    Write-Host "     manage-bde -unlock X: -RecoveryPassword <48-digit-key>" -ForegroundColor Gray
    Write-Host "     manage-bde -status X:    (to check encryption state)" -ForegroundColor Gray
    Pause2; return
}

Write-Host "`n  Windows installations found:" -ForegroundColor White
for ($i=0; $i -lt $targets.Count; $i++) { Write-Host ("    {0}. {1}\Windows" -f ($i+1), $targets[$i]) }
$sel = Read-Host "`n  Pick the target number"
if ($sel -notmatch '^\d+$' -or [int]$sel -lt 1 -or [int]$sel -gt $targets.Count) { Write-Host "  Invalid." -ForegroundColor Red; Pause2; return }
$win = $targets[[int]$sel - 1]

# --- BitLocker / writability sanity check ----------------------------------
$sys = "$win\Windows\System32"
try {
    $probe = Join-Path $sys 'panacea.write.test'
    'x' | Out-File $probe -Encoding Ascii; Remove-Item $probe -Force
} catch {
    Write-Host "`n  Cannot write to $sys — the volume is likely BitLocker-locked or read-only." -ForegroundColor Red
    Write-Host "  Unlock it first:  manage-bde -unlock $win -RecoveryPassword <key>" -ForegroundColor Yellow
    Pause2; return
}

function Enable-LoginShell {
    param([string]$HelperName)   # 'utilman.exe' or 'sethc.exe'
    $helper = Join-Path $sys $HelperName
    $backup = "$helper.panacea.bak"
    $cmd    = Join-Path $sys 'cmd.exe'
    if (-not (Test-Path $backup)) { Copy-Item $helper $backup -Force; Write-Host "  Backed up $HelperName -> $(Split-Path $backup -Leaf)" -ForegroundColor Green }
    else { Write-Host "  Backup already exists ($(Split-Path $backup -Leaf)) — keeping it." -ForegroundColor DarkGray }
    Copy-Item $cmd $helper -Force
    Write-Host "  $HelperName now launches cmd.exe (SYSTEM) at the login screen." -ForegroundColor Green
}

function Restore-Helper {
    param([string]$HelperName)
    $helper = Join-Path $sys $HelperName
    $backup = "$helper.panacea.bak"
    if (Test-Path $backup) { Copy-Item $backup $helper -Force; Remove-Item $backup -Force; Write-Host "  Restored original $HelperName." -ForegroundColor Green }
    else { Write-Host "  No backup found for $HelperName — nothing to restore." -ForegroundColor Yellow }
}

while ($true) {
    Write-Host "`n  Target: $win\Windows" -ForegroundColor White
    Write-Host "    1. Enable SYSTEM prompt via Ease-of-Access button (utilman.exe)"
    Write-Host "    2. Enable SYSTEM prompt via Sticky Keys (press Shift x5)   (sethc.exe)"
    Write-Host "    3. RESTORE original helpers (do this when finished)"
    Write-Host "    4. Show the at-login instructions again"
    Write-Host "    0. Back"
    switch ((Read-Host "`n  Select").Trim()) {
        '1' { Enable-LoginShell 'utilman.exe'
              Write-Host "`n  NEXT: reboot into Windows, and at the login screen click the" -ForegroundColor Cyan
              Write-Host "  Ease-of-Access icon (bottom-right) — a SYSTEM command prompt opens." -ForegroundColor Cyan
            }
        '2' { Enable-LoginShell 'sethc.exe'
              Write-Host "`n  NEXT: reboot into Windows, and at the login screen press SHIFT five" -ForegroundColor Cyan
              Write-Host "  times — a SYSTEM command prompt opens." -ForegroundColor Cyan
            }
        '3' { Restore-Helper 'utilman.exe'; Restore-Helper 'sethc.exe' }
        '4' { }
        '0' { return }
        default { continue }
    }

    Write-Host "`n  At that SYSTEM prompt, do ONE of:" -ForegroundColor White
    Write-Host "    Reset a known local account's password:" -ForegroundColor Gray
    Write-Host "        net user <username> <NewPassword>" -ForegroundColor DarkGray
    Write-Host "    See local accounts:" -ForegroundColor Gray
    Write-Host "        net user" -ForegroundColor DarkGray
    Write-Host "    Create a brand-new local administrator:" -ForegroundColor Gray
    Write-Host "        net user PanaceaAdmin P@ssw0rd!23 /add" -ForegroundColor DarkGray
    Write-Host "        net localgroup Administrators PanaceaAdmin /add" -ForegroundColor DarkGray
    Write-Host "    (For a Microsoft-account PC, create a local admin as above and log in with it.)" -ForegroundColor DarkGray
    Write-Host "`n  SECURITY: boot back into Panacea WinPE and run option 3 to RESTORE the helper." -ForegroundColor Yellow
    Pause2
}
