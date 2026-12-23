<#
  04-deploy-payload.ps1
  Copies the staged ISOs + tools, the Ventoy config/theme, and the docs onto the
  Ventoy data partition of the USB. Re-runnable (updates in place).

  -Drive is the Ventoy data partition letter. If omitted, the script finds the
  volume labeled "Ventoy" automatically.
#>
[CmdletBinding()]
param(
    [string]$Drive,
    [switch]$SkipTools,
    [switch]$SkipDocs
)

. "$PSScriptRoot\Panacea.Config.ps1"
Write-Step "$($Panacea.Name) — deploy payload to USB"

# --- Find the Ventoy partition ---------------------------------------------
if (-not $Drive) {
    $vol = Get-Volume | Where-Object { $_.FileSystemLabel -eq 'Ventoy' } | Select-Object -First 1
    if (-not $vol) { Write-Err 'No volume labeled "Ventoy" found. Flash the USB (01) first, or pass -Drive X.'; return }
    $Drive = "$($vol.DriveLetter):"
}
$Drive = $Drive.TrimEnd(':') + ':'
if (-not (Test-Path $Drive)) { Write-Err "Drive $Drive not accessible."; return }
Write-Ok "Target USB (Ventoy partition): $Drive"

# --- Create the folder skeleton --------------------------------------------
$isoBase   = Join-Path $Drive $Panacea.IsoRoot
$toolsBase = Join-Path $Drive $Panacea.ToolsRoot
$docsBase  = Join-Path $Drive $Panacea.DocsRoot
$ventBase  = Join-Path $Drive $Panacea.VentoyRoot
'00-WinPE','10-Rescue','20-Disk','30-Diag','40-Linux','50-Wipe','60-AV','70-Boot','80-DOS','90-Windows' |
    ForEach-Object { New-Item -ItemType Directory -Force -Path (Join-Path $isoBase $_) | Out-Null }
New-Item -ItemType Directory -Force -Path $toolsBase,$docsBase,$ventBase | Out-Null

# --- Copy Ventoy control files (ventoy.json, theme, custom grub) -------------
Write-Step 'Deploying Ventoy config + theme'
Copy-Item (Join-Path $ConfigDir 'ventoy.json')        $ventBase -Force
Copy-Item (Join-Path $ConfigDir 'ventoy_grub.cfg')    $ventBase -Force
$themeDst = Join-Path $ventBase 'theme'
New-Item -ItemType Directory -Force -Path $themeDst | Out-Null
Copy-Item (Join-Path $ConfigDir 'theme\*')            $themeDst -Recurse -Force
Write-Ok 'Ventoy config in place.'

# --- Copy staged ISOs -------------------------------------------------------
Write-Step 'Copying ISOs (this is the long part)'
Get-ChildItem $StagingDir -Directory | Where-Object { $_.Name -match '^\d0-' } | ForEach-Object {
    $catDst = Join-Path $isoBase $_.Name
    New-Item -ItemType Directory -Force -Path $catDst | Out-Null
    Get-ChildItem $_.FullName -Filter *.iso -File -ErrorAction SilentlyContinue | ForEach-Object {
        Write-Info "  $($_.Name)  ($([math]::Round($_.Length/1GB,2)) GB)"
        Copy-Item $_.FullName $catDst -Force
    }
}
Write-Ok 'ISOs copied.'

# --- Copy portable tools ----------------------------------------------------
if (-not $SkipTools) {
    Write-Step 'Copying portable tools'
    $toolCats = (Get-Manifest 'tools.json').categories.PSObject.Properties.Name
    foreach ($c in $toolCats) {
        $src = Join-Path $StagingDir $c
        if (Test-Path $src) {
            $dst = Join-Path $toolsBase $c
            New-Item -ItemType Directory -Force -Path $dst | Out-Null
            Copy-Item "$src\*" $dst -Recurse -Force -ErrorAction SilentlyContinue
            Write-Info "  tools\$c"
        }
    }
    # Pair the Linux launcher with the Dredge binary when present. exFAT can't keep the
    # Unix exec bit, so run-dredge.sh copies Dredge to tmp + chmod +x at runtime.
    $dredgeDst = Join-Path $toolsBase 'Recovery\dredge'
    $launcher  = Join-Path $RepoRoot 'linux-tools\run-dredge.sh'
    if ((Test-Path $dredgeDst) -and (Test-Path $launcher)) {
        Copy-Item $launcher $dredgeDst -Force
        Write-Info '  tools\Recovery\dredge\run-dredge.sh (Linux launcher)'
    }
    Write-Ok 'Tools copied.'
}

# --- Copy docs --------------------------------------------------------------
if (-not $SkipDocs) {
    Write-Step 'Copying documentation'
    $docSrc = Join-Path $RepoRoot 'docs'
    if (Test-Path $docSrc) { Copy-Item "$docSrc\*" $docsBase -Recurse -Force }
    Copy-Item (Join-Path $PwResetDir '*-GUIDE.*') $docsBase -Force -ErrorAction SilentlyContinue  # RESET-GUIDE + ADD-ADMIN-GUIDE
    Write-Ok 'Docs copied.'
}

Write-Step 'Deploy complete.'
Write-Info 'Run 05-verify.ps1 to confirm integrity, then safely eject and boot-test.'
