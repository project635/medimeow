<#
  02-download-isos.ps1
  Downloads every ISO (isos.json) and portable tool (tools.json) into .staging/,
  resumable and parallel via aria2, extracting archives and verifying checksums
  against each project's published sums file when one exists.

  Nothing copyrighted is bundled with Panacea — this fetches from official sources.

  Checksums: items with a machine-readable checksum (Ubuntu/Kali SHA256SUMS, some
  GitHub releases) are verified and a MISMATCH is always discarded. Most projects
  publish only an HTML checksum page we can't parse — those are kept by default with
  a "verify manually" warning. Use -StrictChecksum to discard unverifiable items.

  Params:
    -IsoOnly / -ToolsOnly   limit scope
    -Only id1,id2           fetch just these manifest ids
    -StrictChecksum         discard any item with no machine-readable checksum
    -AcceptUnverified       (compat; keeping unverified items is already the default)
    -Jobs <n>               parallel connections per file (default 16)
#>
[CmdletBinding()]
param(
    [switch]$IsoOnly,
    [switch]$ToolsOnly,
    [string[]]$Only,
    [switch]$AcceptUnverified,   # kept for compatibility; keeping unverified items is now the default
    [switch]$StrictChecksum,     # discard any item that has no machine-readable checksum
    [int]$Jobs = 16
)

. "$PSScriptRoot\Panacea.Config.ps1"
Write-Step "$($Panacea.Name) — download ISOs + tools"
Write-Info ("Parallel connections per file: $Jobs" + $(if ($StrictChecksum) { '  |  STRICT: discarding items with no machine-readable checksum' } elseif ($AcceptUnverified) { '  |  keeping unverified items' } else { '  |  unverified items kept with a warning' }))

$aria = Get-ToolExe 'aria2c.exe'
if (-not $aria) { Write-Err 'aria2 not found. Run 00-prereqs.ps1 first.'; return }
$sevenZip = Get-ToolExe '7z.exe'; if (-not $sevenZip) { $sevenZip = Get-ToolExe '7zr.exe' }

New-Item -ItemType Directory -Force -Path $StagingDir | Out-Null
$lock = @{ generated = (Get-Date).ToString('o'); items = @() }

# --- helpers ---------------------------------------------------------------

function Invoke-Aria {
    param($Url, $OutDir, $OutName)
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    # A browser User-Agent is needed for SourceForge and some vendor hosts, which
    # reject aria2's default UA. aria2 follows redirects automatically (there is no
    # --max-redirect option). --check-certificate stays on.
    & $aria --continue=true --max-connection-per-server=$Jobs --split=$Jobs `
        --max-tries=5 --retry-wait=3 --console-log-level=warn --summary-interval=10 `
        --auto-file-renaming=false --allow-overwrite=true `
        --user-agent="Mozilla/5.0 (Windows NT 10.0; Win64; x64)" --referer="$Url" `
        --dir=$OutDir --out=$OutName $Url
    return ($LASTEXITCODE -eq 0)
}

# Resolve an owner/repo GitHub "latest release" page to a concrete asset URL + optional sha.
function Resolve-GitHubAsset {
    param($PageUrl, $Pattern)   # $Pattern e.g. '\.iso$'
    if ($PageUrl -notmatch 'github\.com/([^/]+)/([^/]+)') { return $null }
    $owner, $repo = $Matches[1], ($Matches[2] -replace '/releases.*$','')
    $api = "https://api.github.com/repos/$owner/$repo/releases/latest"
    try {
        $rel = Invoke-RestMethod -Uri $api -Headers @{ 'User-Agent'='Panacea' }
    } catch { Write-Warn2 "GitHub API failed for $owner/${repo}: $($_.Exception.Message)"; return $null }
    # Of the assets matching the type pattern, pick the best Windows 64-bit one.
    # Scoring avoids the classic wrong picks: arm64 builds, translation packs, debug
    # symbols, and source archives.
    $cands = $rel.assets | Where-Object { $_.name -match $Pattern }
    if (-not $cands) { return $null }
    $asset = $cands | Sort-Object @{Expression={
        $n = $_.name.ToLower(); $s = 0
        if ($n -match 'x64|amd64|win64|x86_64|64bit|64-bit') { $s += 10 }
        if ($n -match 'portable') { $s += 4 }
        if ($n -match 'win|windows') { $s += 2 }
        if ($n -match 'arm') { $s -= 20 }
        if ($n -match 'translation|lang|debug|symbol|\.sig$|source|src') { $s -= 20 }
        if ($n -match 'setup|installer') { $s -= 1 }   # prefer portable/zip over installer
        -$s   # Sort ascending, so negate to put the highest score first
    }} | Select-Object -First 1
    if (-not $asset) { return $null }
    # Look for a checksum asset referencing our file
    $sumAsset = $rel.assets | Where-Object { $_.name -match '(sha256|SHA256SUMS|checksums?)' } | Select-Object -First 1
    $sha = $null
    if ($sumAsset) {
        try {
            $txt = (Invoke-WebRequest -UseBasicParsing -Uri $sumAsset.browser_download_url -Headers @{ 'User-Agent'='Panacea' }).Content
            $line = ($txt -split "`n") | Where-Object { $_ -match [regex]::Escape($asset.name) } | Select-Object -First 1
            if ($line -match '([0-9a-fA-F]{64})') { $sha = $Matches[1] }
        } catch { $sha = $null }   # no checksum asset on the release; leave unverified
    }
    return [pscustomobject]@{ Url=$asset.browser_download_url; Name=$asset.name; Sha256=$sha }
}

# Pull the sha for $fileName out of a SHA256SUMS-style file at $sumsUrl.
function Get-ShaFromSumsUrl {
    param($SumsUrl, $FileName)
    if ([string]::IsNullOrWhiteSpace($SumsUrl)) { return $null }
    if ($SumsUrl -eq 'github-release-assets') { return $null }   # handled elsewhere
    try {
        $txt = (Invoke-WebRequest -UseBasicParsing -Uri $SumsUrl -Headers @{ 'User-Agent'='Panacea' }).Content
        $line = ($txt -split "`n") | Where-Object { $_ -match [regex]::Escape($FileName) } | Select-Object -First 1
        if ($line -match '([0-9a-fA-F]{64})') { return $Matches[1] }
    } catch { Write-Warn2 "Could not read checksum file: $SumsUrl" }
    return $null
}

# Resolve a SourceForge project URL to a DIRECT download link on downloads.sourceforge.net,
# which serves the file with no "download will start shortly" interstitial (that HTML page
# is a JS/meta-refresh redirect aria2 cannot follow, so it saves the page instead of the ISO).
# Uses the project RSS feed to find the newest .iso, preferring a 64-bit build.
function Resolve-SourceForge {
    param([string]$Url)
    if ($Url -notmatch 'sourceforge\.net/projects/([^/]+)') { return $null }
    $project = $Matches[1]
    # best_release.json is SourceForge's stable "recommended download" endpoint. Its
    # release.filename is a project-relative path we can hang off the direct host.
    try {
        $best = Invoke-RestMethod -UseBasicParsing -Uri "https://sourceforge.net/projects/$project/best_release.json" -Headers @{ 'User-Agent'='Mozilla/5.0' }
        $fn = $best.release.filename
        if ($fn -and $fn -match '\.iso$') { return "https://downloads.sourceforge.net/project/$project$fn" }
    } catch { Write-Warn2 "SourceForge lookup failed for ${project}: $($_.Exception.Message)" }
    return $null
}

# True if the file is actually an HTML page (a saved error/interstitial), not the real
# binary. Checks the first bytes for an HTML signature — reliable even for tiny ISOs.
function Test-LooksLikeHtml {
    param([string]$Path)
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        $n = [Math]::Min(1024, $bytes.Length)
        $head = [System.Text.Encoding]::ASCII.GetString($bytes, 0, $n).ToLower()
        return ($head -match '<!doctype html|<html|<head|<body')
    } catch { return $false }
}

# Core fetch+verify+extract for one manifest entry.
# (Named Get-ManifestItem, not Get-Item, to avoid shadowing the built-in cmdlet.)
function Get-ManifestItem {
    param($Item, $Kind)   # $Kind = 'iso' | 'tool'

    if ($Item.build_local) { Write-Info "skip (built locally): $($Item.name)"; return }

    # Staging destination. ISOs use their numbered 'dest' folder (00-WinPE, 10-Rescue, ...).
    # Tools use their 'category' (Password, Disk, ...) so the staged tree matches exactly
    # what 03-build-winpe.ps1 and 04-deploy-payload.ps1 read: $StagingDir\<category>\<id>.
    # (Tools have no 'dest' field — keying on it before left tools un-staged.)
    $destRel = if ($Kind -eq 'tool') { $Item.category } else { $Item.dest }
    $dest    = Join-Path $StagingDir $destRel

    # Items that can't be fetched reliably by script (vendor download-gate / interstitial
    # HTML pages, version-pinned filenames). Tell the user exactly where to grab them.
    if ($Item.manual) {
        Write-Warn2 "MANUAL download: $($Item.name)"
        Write-Info  "  Get it from:  $($Item.manual_page)"
        if ($Kind -eq 'tool') {
            $loc = "<USB>\tools\$($Item.category)\"
            Write-Info "  Extract/place it in:  $loc"
        } else {
            $loc = "<USB>\ISO\$($Item.dest)\"
            Write-Info "  Place the .iso in:  $loc   (Ventoy lists it automatically)"
        }
        $script:manual += "$($Item.name)  ->  $loc   ($($Item.manual_page))"
        return
    }

    Write-Step "$($Item.name)  ->  $destRel/"
    $url  = $Item.url
    $expectedSha = $null
    $name = if ($Item.filename) { $Item.filename } else { $null }

    # GitHub release indirection
    if ($Item.checksum_url -eq 'github-release-assets' -or $url -match 'github\.com/.+/releases/latest') {
        $pattern = if ($Kind -eq 'iso') { '\.iso$' } else { '\.(zip|7z|exe|msi)$' }
        $ga = Resolve-GitHubAsset -PageUrl $url -Pattern $pattern
        if ($ga) { $url = $ga.Url; $name = $ga.Name; $expectedSha = $ga.Sha256 }
        else { Write-Warn2 'Could not resolve GitHub asset; using manifest URL as-is.' }
    }
    elseif ($Item.checksum_url) {
        $expectedSha = Get-ShaFromSumsUrl -SumsUrl $Item.checksum_url -FileName $name
    }

    # SourceForge: swap the interstitial URL for a direct-download URL aria2 can fetch.
    if ($url -match 'sourceforge\.net/projects/') {
        $sf = Resolve-SourceForge -Url $url
        if ($sf) { $url = $sf; Write-Info "SourceForge direct: $url" }
        else { Write-Warn2 'Could not resolve a direct SourceForge URL; trying the original.' }
    }

    # Derive a filename WITH its real extension from the URL when the manifest/resolvers
    # didn't give one. aria2 --out forces the saved name, and the extract step keys on
    # the extension, so saving as a bare id (no .zip/.7z) silently skipped extraction.
    if (-not $name) {
        if ($url -match '/([^/?#]+\.(zip|7z|exe|msi|iso))(?:[?#]|$)') { $name = $Matches[1] }
        else { $name = $Item.id }   # last resort; extract step may skip if there's no extension
    }

    # Download
    if (-not (Invoke-Aria -Url $url -OutDir $dest -OutName $name)) {
        Write-Err "Download failed: $($Item.name)  ($url)"
        $script:failures += $Item.name; return
    }
    $file = Join-Path $dest $name

    # Reject a saved HTML page (gate/interstitial/error) masquerading as the real file.
    # Applies to TOOLS as well as ISOs now — gated vendor pages were previously kept as
    # broken "downloads". source_page is where to grab it by hand.
    if (Test-LooksLikeHtml -Path $file) {
        $kindLabel = if ($Kind -eq 'iso') { 'an ISO' } else { 'the real file' }
        Write-Err "Got an HTML page, not $kindLabel, for $($Item.name). The URL is gated/stale - download manually from $($Item.source_page)"
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        $script:failures += "$($Item.name) (HTML page, not a real download)"; return
    }

    # Verify
    $match = Test-Sha256 -Path $file -Expected $expectedSha
    if ($match -eq $true)  { Write-Ok "SHA256 verified." }
    elseif ($match -eq $false) {
        Write-Err "SHA256 MISMATCH for $($Item.name). The file may be corrupt or the URL stale. Deleting."
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        $script:failures += "$($Item.name) (hash mismatch)"; return
    }
    else {
        # No machine-readable checksum. Keep it by default (most official projects
        # publish only an HTML checksum page we can't parse); discard only in strict mode.
        if ($StrictChecksum) {
            Write-Warn2 "No machine-readable checksum; -StrictChecksum set, discarding. Verify manually: $($Item.source_page)"
            Remove-Item $file -Force -ErrorAction SilentlyContinue; return
        } else {
            Write-Warn2 "Kept UNVERIFIED (no machine-readable checksum). Verify against: $($Item.source_page)"
        }
    }

    # Extract archives when asked (tools, or zipped ISOs).
    # .zip uses built-in Expand-Archive (no 7-Zip needed); .7z uses 7-Zip/7zr.
    if ($Item.extract -and ($name -match '\.(zip|7z)$')) {
        $outSub = Join-Path $dest ($Item.id)
        Write-Info "Extracting -> $outSub"
        if ($name -match '\.zip$') {
            try { Expand-Archive -Path $file -DestinationPath $outSub -Force }
            catch { if ($sevenZip) { & $sevenZip x -y "-o$outSub" $file | Out-Null } else { Write-Warn2 "Could not extract $name (no 7-Zip)." } }
        } elseif ($sevenZip) {
            & $sevenZip x -y "-o$outSub" $file | Out-Null
        } else {
            Write-Warn2 "7-Zip/7zr not available to extract $name."
        }
    }

    $lock.items += @{ id=$Item.id; name=$Item.name; dest=$destRel; file=$name
                      sha256=(Get-FileHash $file -Algorithm SHA256 -ErrorAction SilentlyContinue).Hash }
}

# --- run -------------------------------------------------------------------
$script:failures = @()
$script:manual   = @()

if (-not $ToolsOnly) {
    $isos = (Get-Manifest 'isos.json').isos
    foreach ($i in $isos) {
        if ($Only -and ($i.id -notin $Only)) { continue }
        Get-ManifestItem -Item $i -Kind 'iso'
    }
}
if (-not $IsoOnly) {
    $tools = (Get-Manifest 'tools.json').tools
    foreach ($t in $tools) {
        if ($Only -and ($t.id -notin $Only)) { continue }
        Get-ManifestItem -Item $t -Kind 'tool'
    }
}

$lock | ConvertTo-Json -Depth 6 | Set-Content -Path $LockFile -Encoding UTF8
Write-Step 'Download pass complete.'
if ($script:failures.Count) {
    Write-Warn2 "Items needing attention:"
    $script:failures | ForEach-Object { Write-Info "  - $_" }
}
if ($script:manual.Count) {
    Write-Warn2 "Grab these by hand (see docs/MANUAL-DOWNLOADS), then copy onto the USB:"
    $script:manual | ForEach-Object { Write-Info "  - $_" }
}
Write-Info "Staged under: $StagingDir"
Write-Info "Lock file:    $LockFile"
Write-Info 'Next: 03-build-winpe.ps1 (optional custom PE), then 04-deploy-payload.ps1.'
