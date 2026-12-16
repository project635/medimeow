<#
  01-flash-ventoy.ps1
  Installs Ventoy onto the target USB. THIS ERASES THE ENTIRE USB DISK.

  Guardrails:
    - Lists only removable / USB disks and refuses the OS/system disk.
    - Requires you to type the disk's size+model to confirm.
    - Shows the exact VentoyCLI command and asks again before running it.

  Secure Boot: Ventoy's CLI flag for secure-boot support varies slightly by
  version, so this script prints "VentoyCLI.exe /?" and lets you confirm the
  final command. Enable Secure Boot support with -SecureBoot (adds the flag
  this version documents); if unsure, flash without it and toggle "Secure Boot
  Support" in the Ventoy2Disk GUI, then re-run 02+.
#>
[CmdletBinding()]
param(
    [switch]$SecureBoot,          # request Ventoy secure-boot support
    [switch]$GPT,                 # use GPT partition style (recommended for UEFI-only machines)
    [string]$VentoyPath           # override path to the Ventoy folder if auto-detect fails
)

. "$PSScriptRoot\Panacea.Config.ps1"
Assert-Admin
Write-Step "$($Panacea.Name) — flash Ventoy to USB"

# --- Locate VentoyCLI.exe ---------------------------------------------------
function Find-VentoyCli {
    param($Hint)
    $candidates = @()
    if ($Hint) { $candidates += Join-Path $Hint 'VentoyCLI.exe' }
    # winget installs under Program Files\Ventoy or a versioned folder
    $candidates += Get-ChildItem -Path "$env:ProgramFiles","${env:ProgramFiles(x86)}","$env:LOCALAPPDATA" `
                    -Recurse -Filter 'VentoyCLI.exe' -ErrorAction SilentlyContinue |
                    Select-Object -ExpandProperty FullName
    return ($candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1)
}
$cli = Find-VentoyCli -Hint $VentoyPath
if (-not $cli) {
    Write-Err 'VentoyCLI.exe not found. Install Ventoy (00-prereqs.ps1) or pass -VentoyPath "C:\path\to\ventoy".'
    Write-Info 'You can also flash with the Ventoy2Disk.exe GUI, then skip to 02-download-isos.ps1.'
    return
}
Write-Ok "Using Ventoy CLI: $cli"
Write-Info 'Supported flags for THIS Ventoy version:'
& $cli /? 2>&1 | ForEach-Object { Write-Info "  $_" }

# --- Enumerate candidate USB disks -----------------------------------------
Write-Step 'Removable disks detected:'
$sysLetter = ($env:SystemDrive).TrimEnd(':')
$osDiskNum = (Get-Partition -DriveLetter $sysLetter -ErrorAction SilentlyContinue).DiskNumber
$usb = Get-Disk | Where-Object { $_.BusType -in 'USB','SD' -and $_.Number -ne $osDiskNum }
if (-not $usb) { Write-Err 'No removable USB disk found. Plug in the target USB and re-run.'; return }

$usb | Format-Table Number, FriendlyName, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, BusType, PartitionStyle -AutoSize | Out-Host

$diskNum = Read-Host 'Enter the DISK NUMBER to turn into a Panacea USB (or blank to abort)'
if ([string]::IsNullOrWhiteSpace($diskNum)) { Write-Warn2 'Aborted.'; return }
$target = $usb | Where-Object Number -eq [int]$diskNum
if (-not $target) { Write-Err "Disk $diskNum is not in the removable list. Aborting for safety."; return }
if ($target.Number -eq $osDiskNum) { Write-Err 'That is the system disk. Refusing.'; return }

# --- Typed confirmation -----------------------------------------------------
$sizeGb = [math]::Round($target.Size/1GB,1)
$phrase = "$sizeGb $($target.FriendlyName)".Trim()
Write-Host ''
Write-Host "  !!  THIS WILL ERASE EVERYTHING ON DISK $($target.Number): $phrase  !!" -ForegroundColor Red
$typed = Read-Host "  To proceed, type exactly:  $phrase"
if ($typed.Trim() -ne $phrase) { Write-Warn2 'Confirmation did not match. Aborted. Nothing was written.'; return }

# --- Build the command and confirm the exact invocation ---------------------
# /I = install (fresh), /Drive:<PhysicalDrive index>. Flags vary by version — confirm against /? above.
$argList = @("/I", "/Drive:$($target.Number)")
if ($GPT)        { $argList += '/GPT' }
if ($SecureBoot) { $argList += '/S' }     # secure-boot support (see /? output to confirm for your version)

Write-Host ''
Write-Host "  Command to run:  `"$cli`" $($argList -join ' ')" -ForegroundColor Yellow
$go = Read-Host '  Run this now? (type YES)'
if ($go -ne 'YES') { Write-Warn2 'Aborted. Nothing was written.'; return }

& $cli @argList
if ($LASTEXITCODE -eq 0) {
    Write-Ok 'Ventoy installed to the USB.'
    Write-Info 'Next: 02-download-isos.ps1 to fetch ISOs + tools, then 03/04 to populate the USB.'
} else {
    Write-Err "Ventoy install returned exit code $LASTEXITCODE. Check the output above."
}
