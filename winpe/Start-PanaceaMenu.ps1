<#
  Start-PanaceaMenu.ps1
  The launcher shown when Panacea WinPE boots. Console menu (robust in PE), driven
  by pe-tools.json. Finds each tool's exe (exact path first, then a glob search of
  its folder), plus built-in actions: command prompt, disk list, reboot, shutdown.
  Runs in a loop until the technician reboots.
#>
$ErrorActionPreference = 'Continue'
$root     = $PSScriptRoot                       # X:\Panacea
$toolsDir = Join-Path $root 'tools'
$cfgPath  = Join-Path $root 'pe-tools.json'

function Show-Header {
    Clear-Host
    Write-Host ''
    Write-Host '   ____  _    _   _  _    ___  ____    _    ' -ForegroundColor Cyan
    Write-Host '  |  _ \| |  | \ | |/ \  / __|| ___|  / \   ' -ForegroundColor Cyan
    Write-Host '  | |_) | |__|  \| / _ \| (__ | _|   / _ \  ' -ForegroundColor Cyan
    Write-Host '  |  __/|____|_|\__/_/ \_\\___||____/_/ \_\ ' -ForegroundColor Cyan
    Write-Host "   Panacea WinPE  —  technician toolkit" -ForegroundColor DarkCyan
    Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm')  |  type a number + Enter" -ForegroundColor DarkGray
    Write-Host ''
}

# Resolve a tool's launchable path.
function Resolve-ToolExe {
    param($Item)
    $base = Join-Path (Join-Path $toolsDir $Item.category) $Item.id
    if (-not (Test-Path $base)) { return $null }
    if ($Item.exe) {
        $direct = Join-Path $base $Item.exe
        if (Test-Path $direct) { return $direct }
    }
    # Fallback: search recursively for the first file matching the glob.
    $glob = if ($Item.match) { $Item.match } else { '*.exe' }
    $hit  = Get-ChildItem $base -Recurse -Filter $glob -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { return $hit.FullName }
    return $null
}

function Invoke-Item2 {
    param($Item)
    try {
        if ($Item.script) {
            $sp = Join-Path $root $Item.script
            if (Test-Path $sp) { & powershell.exe -ExecutionPolicy Bypass -NoProfile -File $sp }
            else { Write-Host "  Script not found: $sp" -ForegroundColor Red; Start-Sleep 2 }
            return
        }
        $exe = Resolve-ToolExe -Item $Item
        if ($exe) { Start-Process -FilePath $exe }
        else {
            Write-Host "  Not on this build: $($Item.name)" -ForegroundColor Yellow
            Write-Host "  (tool was not downloaded before the WinPE image was built)" -ForegroundColor DarkGray
            Start-Sleep 2
        }
    } catch {
        Write-Host "  Failed to launch: $($_.Exception.Message)" -ForegroundColor Red; Start-Sleep 2
    }
}

# Load config
if (-not (Test-Path $cfgPath)) { Write-Host "pe-tools.json missing — dropping to cmd." -ForegroundColor Red; Start-Process cmd.exe; return }
$cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json

# Main loop
while ($true) {
    Show-Header
    $map = @{}          # number -> item
    $n = 0
    foreach ($sec in $cfg.sections) {
        Write-Host "  $($sec.title)" -ForegroundColor White
        foreach ($it in $sec.items) {
            $n++; $map[$n] = $it
            Write-Host ("    {0,2}. {1}" -f $n, $it.name) -ForegroundColor Gray
        }
        Write-Host ''
    }
    Write-Host "  System" -ForegroundColor White
    Write-Host "    C. Command Prompt (SYSTEM)"       -ForegroundColor Gray
    Write-Host "    D. List disks / volumes"          -ForegroundColor Gray
    Write-Host "    N. Re-init network (wpeinit)"      -ForegroundColor Gray
    Write-Host "    R. Reboot"                         -ForegroundColor Gray
    Write-Host "    S. Shut down"                      -ForegroundColor Gray
    Write-Host ''
    $choice = (Read-Host '  Select').Trim()

    switch -Regex ($choice) {
        '^[Cc]$' { Start-Process cmd.exe; continue }
        '^[Dd]$' { Clear-Host; Get-Disk | Format-Table Number,FriendlyName,@{n='GB';e={[math]::Round($_.Size/1GB,1)}},PartitionStyle -AutoSize | Out-Host
                   Get-Volume | Format-Table DriveLetter,FileSystemLabel,FileSystem,@{n='GB';e={[math]::Round($_.Size/1GB,1)}} -AutoSize | Out-Host
                   Read-Host '  Enter to return'; continue }
        '^[Nn]$' { Start-Process wpeinit.exe -Wait; continue }
        '^[Rr]$' { wpeutil reboot; return }
        '^[Ss]$' { wpeutil shutdown; return }
        '^\d+$'  { $k=[int]$choice; if ($map.ContainsKey($k)) { Invoke-Item2 -Item $map[$k] } ; continue }
        default  { }
    }
}
