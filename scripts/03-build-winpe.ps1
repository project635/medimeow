<#
  03-build-winpe.ps1   (RUN AS ADMINISTRATOR)
  Builds the custom "Panacea WinPE" ISO using the Microsoft ADK + WinPE add-on.

  Windows / WinPE cannot be redistributed, so you build your OWN here. This is the
  one step that genuinely requires the ADK installed (00-prereqs.ps1 -SkipADK:$false).

  What it does:
    1. copype amd64  -> a clean WinPE working tree
    2. Mounts boot.wim and adds feature packages (WMI, .NET, PowerShell, storage,
       HTA, BitLocker/SecureStartup) in the correct dependency order
    3. Injects the in_winpe tools from .staging and the Panacea launcher menu
    4. Commits, then builds PanaceaPE.iso into .staging/00-WinPE/

  No reboot required. Takes ~10-20 min depending on disk speed.
#>
[CmdletBinding()]
param(
    [string]$WorkDir = "$env:SystemDrive\PanaceaPE_build",   # scratch; wiped each run
    [switch]$KeepWork                                        # keep the mount tree for inspection
)

. "$PSScriptRoot\Panacea.Config.ps1"
Assert-Admin
Write-Step "$($Panacea.Name) — build custom WinPE"

# --- Locate the ADK ---------------------------------------------------------
$adk    = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit"
$setEnv = Join-Path $adk 'Deployment Tools\DandISetEnv.bat'
$ocRoot = Join-Path $adk 'Windows Preinstallation Environment\amd64\WinPE_OCs'
$makeMedia = Join-Path $adk 'Windows Preinstallation Environment\MakeWinPEMedia.cmd'
if (-not (Test-Path $setEnv))  { Write-Err "ADK Deployment Tools not found ($setEnv). Install the Windows ADK."; return }
if (-not (Test-Path $ocRoot))  { Write-Err "WinPE add-on not found ($ocRoot). Install the 'Windows PE add-on for the ADK'."; return }

# Run a command inside the ADK Deployment & Imaging environment.
# We write a temp .cmd and execute it — this avoids all the PowerShell/cmd nested-quote
# breakage that bites when ADK paths (always containing spaces) are passed inline.
function Invoke-AdkCmd {
    param([string]$CommandLine)
    $bat = [System.IO.Path]::GetTempFileName() + '.cmd'
    @(
        '@echo off'
        "call `"$setEnv`""
        $CommandLine
        'exit /b %ERRORLEVEL%'
    ) | Set-Content -Path $bat -Encoding Ascii
    & cmd.exe /c $bat
    $code = $LASTEXITCODE
    Remove-Item $bat -Force -ErrorAction SilentlyContinue
    return $code
}

# --- Fresh working tree -----------------------------------------------------
if (Test-Path $WorkDir) {
    Write-Warn2 "Removing previous build tree: $WorkDir"
    # Discard any stale mount from a failed prior run (ignore errors if nothing is mounted).
    Dism /Unmount-Image /MountDir:"$WorkDir\mount" /Discard 2>$null | Out-Null
    Remove-Item $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Step 'copype amd64 (building clean WinPE tree)'
Invoke-AdkCmd "copype amd64 `"$WorkDir`"" | Out-Null
if (-not (Test-Path "$WorkDir\media\sources\boot.wim")) { Write-Err 'copype failed (boot.wim missing).'; return }

$mount = Join-Path $WorkDir 'mount'
$wim   = Join-Path $WorkDir 'media\sources\boot.wim'

# --- Mount boot.wim ---------------------------------------------------------
Write-Step 'Mounting boot.wim'
Dism /Mount-Image /ImageFile:"$wim" /Index:1 /MountDir:"$mount"
if ($LASTEXITCODE -ne 0) { Write-Err 'Mount failed.'; return }

# --- Add feature packages (ORDER MATTERS — deps first) ----------------------
# WMI -> NetFx -> Scripting -> PowerShell -> StorageWMI -> DismCmdlets, plus extras.
$packages = @(
    'WinPE-WMI','WinPE-NetFx','WinPE-Scripting','WinPE-PowerShell',
    'WinPE-StorageWMI','WinPE-DismCmdlets','WinPE-HTA','WinPE-FontSupport-WinRE',
    'WinPE-EnhancedStorage','WinPE-SecureStartup'   # SecureStartup = BitLocker unlock support in PE
)
foreach ($p in $packages) {
    $cab   = Join-Path $ocRoot "$p.cab"
    $lang  = Join-Path $ocRoot "en-us\${p}_en-us.cab"
    if (-not (Test-Path $cab)) { Write-Warn2 "Package not found, skipping: $p"; continue }
    Write-Info "Adding $p"
    Dism /Image:"$mount" /Add-Package /PackagePath:"$cab" | Out-Null
    if (Test-Path $lang) { Dism /Image:"$mount" /Add-Package /PackagePath:"$lang" | Out-Null }
}
Write-Ok 'Feature packages added.'

# --- Inject the Panacea launcher + tools ------------------------------------
$peTarget = Join-Path $mount 'Panacea'
New-Item -ItemType Directory -Force -Path $peTarget | Out-Null

# Launcher files from the repo's winpe/ folder
Copy-Item (Join-Path $WinPEDir 'Start-PanaceaMenu.ps1') $peTarget -Force -ErrorAction SilentlyContinue
Copy-Item (Join-Path $WinPEDir 'pe-tools.json')         $peTarget -Force -ErrorAction SilentlyContinue
Copy-Item (Join-Path $PwResetDir 'Create-LocalAdmin.ps1') $peTarget -Force -ErrorAction SilentlyContinue

# winpeshl.ini controls what PE launches at boot (our menu instead of plain cmd)
Copy-Item (Join-Path $WinPEDir 'winpeshl.ini') (Join-Path $mount 'Windows\System32\winpeshl.ini') -Force

# Branded navy boot background (winpe.jpg) — matches the GRUB splash. Shown briefly
# during boot before the navy console menu takes over. Generated by scripts/_gen_background.py.
# The default winpe.jpg already in the WIM is owned by TrustedInstaller and ACL-locked, so
# even an elevated Copy-Item is denied until we take ownership and grant Administrators full
# control (SID S-1-5-32-544 is language-independent). Report honestly if it still fails.
$winpeJpg = Join-Path $ConfigDir 'winpe.jpg'
if (Test-Path $winpeJpg) {
    $winpeTarget = Join-Path $mount 'Windows\System32\winpe.jpg'
    try {
        if (Test-Path $winpeTarget) {
            & takeown /f $winpeTarget 2>&1 | Out-Null
            & icacls $winpeTarget /grant '*S-1-5-32-544:F' 2>&1 | Out-Null
            Set-ItemProperty $winpeTarget -Name IsReadOnly -Value $false -ErrorAction SilentlyContinue
        }
        Copy-Item $winpeJpg $winpeTarget -Force -ErrorAction Stop
        Write-Ok 'Navy WinPE splash applied (winpe.jpg).'
    } catch {
        Write-Warn2 "Could not apply winpe.jpg splash (ACL-protected): $($_.Exception.Message)"
        Write-Warn2 'Navy console still applies; only the boot wallpaper is unchanged.'
    }
} else {
    Write-Warn2 'config\winpe.jpg not found - run scripts\_gen_background.py to generate it. Skipping splash.'
}

# in_winpe tools from staging
$toolDefs = (Get-Manifest 'tools.json').tools | Where-Object in_winpe
foreach ($t in $toolDefs) {
    $src = Join-Path (Join-Path $StagingDir $t.category) $t.id   # extracted folder
    if (-not (Test-Path $src)) { $src = Join-Path $StagingDir $t.category }  # fall back to category dir
    if (Test-Path $src) {
        $dst = Join-Path $peTarget "tools\$($t.category)\$($t.id)"
        New-Item -ItemType Directory -Force -Path $dst | Out-Null
        Copy-Item "$src\*" $dst -Recurse -Force -ErrorAction SilentlyContinue
        Write-Info "PE tool staged: $($t.name)"
    } else { Write-Warn2 "PE tool not downloaded yet, skipping: $($t.name)" }
}

# Set a larger scratch space so tools can run in-RAM
Dism /Image:"$mount" /Set-ScratchSpace:512 | Out-Null

# --- Commit + unmount -------------------------------------------------------
Write-Step 'Committing and unmounting'
Dism /Unmount-Image /MountDir:"$mount" /Commit
if ($LASTEXITCODE -ne 0) { Write-Err 'Unmount/commit failed. The image may still be mounted — fix with: Dism /Cleanup-Wim'; return }

# --- Build the ISO ----------------------------------------------------------
$outDir = Join-Path $StagingDir '00-WinPE'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$outIso = Join-Path $outDir 'PanaceaPE.iso'
if (Test-Path $outIso) { Remove-Item $outIso -Force }   # MakeWinPEMedia refuses to overwrite
Write-Step "MakeWinPEMedia -> $outIso"
Invoke-AdkCmd "`"$makeMedia`" /ISO `"$WorkDir`" `"$outIso`"" | Out-Null

if (Test-Path $outIso) {
    Write-Ok "Built: $outIso ($([math]::Round((Get-Item $outIso).Length/1GB,2)) GB)"
    if (-not $KeepWork) { Remove-Item $WorkDir -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Info 'Next: 04-deploy-payload.ps1 to copy everything onto the USB.'
} else {
    Write-Err 'ISO was not produced. Review the MakeWinPEMedia output above.'
}
