<#
  06-fetch-windows.ps1   (optional)
  Fetches an OFFICIAL Microsoft Windows 10/11 retail ISO straight into the
  90-Windows drop-in slot, using Fido (github.com/pbatard/Fido, MIT) — the same
  official-ISO resolver Rufus uses. Panacea redistributes no Windows media; this
  just automates downloading YOUR OWN copy from Microsoft's servers.

  Ventoy boots Windows setup ISOs natively, so after this the stick can install or
  repair Windows with no extra steps.

  Examples:
    .\06-fetch-windows.ps1                       # Win 11, latest, English x64
    .\06-fetch-windows.ps1 -Win 10 -Lang "English International"
    .\06-fetch-windows.ps1 -Interactive          # launch Fido's picker GUI instead
#>
[CmdletBinding()]
param(
    [ValidateSet('10','11')][string]$Win = '11',
    [string]$Release = 'latest',
    [string]$Edition = 'Windows 11 Home/Pro',   # Fido lists valid values if this doesn't match
    [string]$Language = 'English',
    [ValidateSet('x64','arm64')][string]$Arch = 'x64',
    [switch]$Interactive                          # use Fido's GUI chooser rather than params
)

. "$PSScriptRoot\Panacea.Config.ps1"
Write-Step "$($Panacea.Name) — fetch official Windows $Win ISO (Fido)"

$aria = Get-Command aria2c -ErrorAction SilentlyContinue
if (-not $aria -and -not $Interactive) { Write-Err 'aria2c not found. Run 00-prereqs.ps1, or use -Interactive.'; return }

# --- Get Fido.ps1 (pin to the latest GitHub release asset, fall back to raw) ---
$fido = Join-Path $StagingDir 'Fido.ps1'
New-Item -ItemType Directory -Force -Path $StagingDir | Out-Null
if (-not (Test-Path $fido)) {
    Write-Info 'Downloading Fido.ps1 ...'
    try {
        $rel = Invoke-RestMethod 'https://api.github.com/repos/pbatard/Fido/releases/latest' -Headers @{ 'User-Agent'='Panacea' }
        $asset = $rel.assets | Where-Object name -eq 'Fido.ps1' | Select-Object -First 1
        $url = if ($asset) { $asset.browser_download_url } else { 'https://raw.githubusercontent.com/pbatard/Fido/master/Fido.ps1' }
        Invoke-WebRequest -UseBasicParsing $url -OutFile $fido -Headers @{ 'User-Agent'='Panacea' }
        Write-Ok "Fido.ps1 saved."
    } catch { Write-Err "Could not download Fido.ps1: $($_.Exception.Message)"; return }
}

$outDir = Join-Path $StagingDir '90-Windows'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# --- Interactive mode: hand off to Fido's own GUI ---------------------------
if ($Interactive) {
    Write-Info 'Launching Fido picker — choose version/edition/language, then save the ISO into:'
    Write-Info "  $outDir"
    & powershell.exe -ExecutionPolicy Bypass -NoProfile -File $fido
    return
}

# --- Resolve the official Microsoft download URL via Fido --------------------
Write-Info "Resolving Microsoft URL: Win $Win / $Edition / $Language / $Arch ..."
$msUrl = & powershell.exe -ExecutionPolicy Bypass -NoProfile -File $fido `
            -Win $Win -Rel $Release -Ed $Edition -Lang $Language -Arch $Arch -GetUrl 2>&1

if (-not ($msUrl -match '^https?://')) {
    Write-Err 'Fido did not return a URL. It usually prints the valid options for a parameter that did not match — see above.'
    Write-Info 'Tip: run with -Interactive to pick from menus, or copy an exact Edition/Language string Fido listed.'
    return
}
$msUrl = ($msUrl | Select-String -Pattern 'https?://\S+').Matches[0].Value

# Derive a filename from the URL (…/Win11_23H2_English_x64.iso), else a sensible default.
$name = [IO.Path]::GetFileName(($msUrl -split '\?')[0])
if ($name -notmatch '\.iso$') { $name = "Windows$Win`_$Arch.iso" }

Write-Step "Downloading $name"
Write-Info 'Note: Microsoft links are time-limited (~24h), so let this finish in one go.'
& $aria.Source --continue=true --max-connection-per-server=16 --split=16 --max-tries=5 `
    --console-log-level=warn --summary-interval=10 --dir=$outDir --out=$name $msUrl

$iso = Join-Path $outDir $name
if (Test-Path $iso) {
    Write-Ok "Saved: $iso ($([math]::Round((Get-Item $iso).Length/1GB,2)) GB)"
    Write-Info 'Next: 04-deploy-payload.ps1 copies it into <USB>\ISO\90-Windows\ (Ventoy boots it natively).'
} else {
    Write-Err 'Download did not complete. Re-run (the link may have expired — Fido will fetch a fresh one).'
}
