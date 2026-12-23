<#
  Start-PanaceaMenu.ps1
  The launcher shown when Panacea WinPE boots. Console menu (robust in PE), driven
  by pe-tools.json, plus built-in actions: command prompt, disk list, reboot, shutdown.
  Runs in a loop until the technician reboots.

  Tool resolution searches MULTIPLE roots, in order:
    1. X:\Panacea\tools   - tools baked into boot.wim (manifest in_winpe=true)
    2. <USB>\tools        - the full toolkit deployed to the Panacea/Ventoy USB
                            partition by 04-deploy-payload.ps1
  Under Ventoy the USB's drive letter is assigned at boot and is NOT fixed, so the
  roots are discovered live by volume label + presence of a \tools folder rather
  than hard-coded. This is why non-embedded tools (and tools whose folder name
  drifted from pe-tools.json) now launch instead of reporting "not on this build".
#>
$ErrorActionPreference = 'Continue'
$root     = $PSScriptRoot                       # X:\Panacea
$toolsDir = Join-Path $root 'tools'
$cfgPath  = Join-Path $root 'pe-tools.json'

# --- Navy console theme -----------------------------------------------------
# WinPE's console only supports the 16 named ConsoleColors, so DarkBlue is the
# true-navy stand-in; it matches the navy GRUB/WinPE splash. Setting the buffer
# + window background and clearing repaints the whole console navy.
try {
    $ui = $host.UI.RawUI
    $ui.BackgroundColor = 'DarkBlue'
    $ui.ForegroundColor = 'Gray'
    Clear-Host
} catch { }   # never let theming stop the menu

function Show-Header {
    Clear-Host
    Write-Host ''
    Write-Host '   ____  _    _   _  _    ___  ____    _    ' -ForegroundColor Cyan
    Write-Host '  |  _ \| |  | \ | |/ \  / __|| ___|  / \   ' -ForegroundColor Cyan
    Write-Host '  | |_) | |__|  \| / _ \| (__ | _|   / _ \  ' -ForegroundColor Cyan
    Write-Host '  |  __/|____|_|\__/_/ \_\\___||____/_/ \_\ ' -ForegroundColor Cyan
    Write-Host "   Panacea WinPE  -  technician toolkit" -ForegroundColor DarkCyan
    Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm')  |  type a number + Enter" -ForegroundColor Gray
    if ($script:toolRoots -and $script:toolRoots.Count) {
        Write-Host ("   tools: " + ($script:toolRoots -join '  ')) -ForegroundColor Gray
    } else {
        Write-Host "   tools: none found (check the USB \tools folder)" -ForegroundColor Yellow
    }
    Write-Host ''
}

# Discover every folder that could hold tools, best-first:
#   1. the embedded PE copy (X:\Panacea\tools)
#   2. \tools on the Panacea/Ventoy USB partition (drive letter varies under Ventoy)
#   3. \tools on any other mounted volume (last resort)
# The PE's own RAM drive is X:, so it is only used via $toolsDir (root 1), never scanned as a USB.
function Get-ToolRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    if (Test-Path $toolsDir) { [void]$roots.Add($toolsDir) }          # embedded in boot.wim
    $vols = @(Get-Volume -ErrorAction SilentlyContinue |
              Where-Object { $_.DriveLetter -and $_.DriveLetter -ne 'X' })
    # Panacea/Ventoy-labelled volumes first, then any other volume that has a \tools folder.
    $ordered = $vols | Sort-Object @{ Expression = { if ($_.FileSystemLabel -in 'Panacea','Ventoy') { 0 } else { 1 } } }, DriveLetter
    foreach ($v in $ordered) {
        $cand = "$($v.DriveLetter):\tools"
        if ((Test-Path $cand) -and (-not $roots.Contains($cand))) { [void]$roots.Add($cand) }
    }
    return $roots
}

# Architecture score for a candidate exe path. Higher = better. Many portable tools
# ship 3 builds in one folder (x64 / x86 / ARM64); on an x64 PE the ARM build throws
# "could not be used on this system" and the 32-bit one is second-best, so we must
# actively prefer the 64-bit x86 build rather than take whatever matches first.
function Get-ArchScore {
    param([string]$Path)
    $p = $Path.ToLower()
    if ($p -match 'arm|a64|64a|aarch') { return -100 }   # ARM: won't run on x64 PE
    $s = 0
    if ($p -match 'x64|win64|amd64|_64|64\.exe|64-|\\64\\') { $s += 10 }   # 64-bit x86
    if ($p -match 'x32|win32|_32|32\.exe|x86|-86|\\86') { $s -= 5 }        # 32-bit
    return $s
}

# From a set of candidate files, pick the best: highest arch score, then shortest path
# (shortest tends to be the main exe, not a helper buried deeper).
function Select-BestExe {
    param($Candidates)
    $list = @($Candidates)
    if (-not $list.Count) { return $null }
    $best = $list | Sort-Object `
        @{ Expression = { Get-ArchScore $_.FullName }; Descending = $true }, `
        @{ Expression = { $_.FullName.Length }; Ascending = $true } | Select-Object -First 1
    return $best.FullName
}

# Resolve a tool's launchable path across all known tool roots, preferring the x64 build.
function Resolve-ToolExe {
    param($Item)
    # Prefer the tool's specific glob; fall back to its exe name, then any exe.
    $glob = if ($Item.match) { $Item.match } elseif ($Item.exe) { $Item.exe } else { '*.exe' }
    foreach ($root in $script:toolRoots) {
        if (-not (Test-Path $root)) { continue }
        $catDir = Join-Path $root $Item.category
        $base   = Join-Path $catDir $Item.id
        # 1) exact tools\<category>\<id>\<exe> (explicit path wins outright)
        if ($Item.exe) {
            $direct = Join-Path $base $Item.exe
            if (Test-Path $direct) { return $direct }
        }
        # 2) glob search: id folder, then category folder, arch-ranked
        foreach ($scope in @($base, $catDir)) {
            if (Test-Path $scope) {
                $best = Select-BestExe (Get-ChildItem $scope -Recurse -Filter $glob -File -ErrorAction SilentlyContinue)
                if ($best) { return $best }
            }
        }
        # 3) last resort: a SPECIFIC glob across the whole tools root (handles category drift)
        if ($glob -ne '*.exe') {
            $best = Select-BestExe (Get-ChildItem $root -Recurse -Filter $glob -File -ErrorAction SilentlyContinue)
            if ($best) { return $best }
        }
    }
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
        if ($exe) {
            # Launch from the exe's own folder so bundled DLLs/resources load (GTK apps,
            # benchmarks, etc. fail otherwise).
            Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent)
        }
        else {
            Write-Host "  Not found: $($Item.name)" -ForegroundColor Yellow
            Write-Host "  (no matching exe in the embedded image or on the USB \tools)" -ForegroundColor Gray
            Start-Sleep 2
        }
    } catch {
        Write-Host "  Failed to launch: $($_.Exception.Message)" -ForegroundColor Red; Start-Sleep 2
    }
}

# Load config
if (-not (Test-Path $cfgPath)) { Write-Host "pe-tools.json missing - dropping to cmd." -ForegroundColor Red; Start-Process cmd.exe; return }
$cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json

# Discover tool roots once at startup (embedded PE copy + USB \tools).
$script:toolRoots = Get-ToolRoots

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
