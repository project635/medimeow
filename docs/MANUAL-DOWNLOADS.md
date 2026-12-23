# Panacea — Manual Downloads

Most of the kit downloads automatically with `scripts/02-download-isos.ps1`. A handful
of items can't be fetched by script and must be grabbed by hand. There are three reasons:

- **Vendor download gates** — the "download" URL is an HTML page with a mirror picker,
  a countdown, or a newsletter prompt. A scripted downloader saves the *page*, not the
  file. (Most portable **tools** fall here.)
- **SourceForge interstitials** — a JavaScript "your download will start shortly" page
  that scripted downloaders can't follow. (Some **ISOs**.)
- **Version-pinned filenames** — Ubuntu, Kali, the AV disks and a few tools change their
  filename every release, so a hard-coded URL goes stale and 404s.

Items in this situation are marked `"manual": true` in `manifest/isos.json` /
`manifest/tools.json`. The download script **skips them and prints exactly where to get
each one** instead of saving a broken file. It now also detects when a vendor returns an
HTML page instead of a real download (for tools as well as ISOs) and reports it rather
than keeping the junk.

---

## Tools that do NOT download automatically

Grab these by hand from the pages below, then drop them into the matching
`<USB>\tools\<Category>\` folder (the category folders are **capitalized** — they match
`manifest/tools.json`). The WinPE menu searches both the embedded PE copy and the USB
`\tools` folder, so a tool placed here works from the booted menu without a rebuild.

| Tool | Why it's manual | Last-known download page | USB folder |
|---|---|---|---|
| **AOMEI Partition Assistant** (Standard) | Download gate (no direct link) | https://www.diskpart.com/free-partition-manager.html | `tools\Disk\` |
| **GPU-Z** | Download gate (mirror picker + newsletter) | https://www.techpowerup.com/download/techpowerup-gpu-z/ | `tools\Diagnostics\` |
| **AOMEI Backupper** (Standard) | Download gate | https://www.ubackup.com/free-backup-software.html | `tools\Disk\` |
| **OCCT** (Personal) | Download gate | https://www.ocbase.com/download/edition:Personal | `tools\Stress\` |
| **Prime95** | Page lists versioned win64 zips | https://www.mersenne.org/download/ | `tools\Stress\` |
| **FurMark** | Download gate / mirror list | https://geeks3d.com/furmark/downloads/ | `tools\Stress\` |
| **NirLauncher** (NirSoft suite) | Download gate; also trips AV heuristics | https://launcher.nirsoft.net/ | `tools\System\` |

**Notes**
- **GPU-Z, OCCT** ship as a single portable `.exe` — on the gate page choose a mirror,
  click past the newsletter ("No thanks"), and copy the `.exe` straight into the folder.
- **Prime95, FurMark, AOMEI tools** are zips/installers — extract the zip into the folder,
  or run the installer once on a booted Windows to get the portable payload.
- **NirLauncher** is expected to trigger antivirus heuristics (it bundles password/key
  viewers). Whitelist the `tools\System\` folder in your own AV when building.

---

## Tools that DO download automatically

These are fetched by `02-download-isos.ps1` and need no manual step — listed here only so
the picture is complete. A couple have caveats worth knowing.

| Tool | USB folder | Note |
|---|---|---|
| NTPWEdit (password) | `tools\Password\` | direct zip |
| CrystalDiskInfo (SMART) | `tools\Disk\` | redirect → current zip |
| GSmartControl | `tools\Disk\` | GitHub release |
| TestDisk / PhotoRec | `tools\Recovery\` | **version-pinned URL** — bump `7.2` in the manifest when a newer build ships, or it 404s |
| HWiNFO (portable) | `tools\Diagnostics\` | direct zip |
| CPU-Z | `tools\Diagnostics\` | direct zip |
| Sysinternals Suite | `tools\System\` | official Microsoft, stable URL |
| Everything (search) | `tools\Utilities\` | direct zip |
| Notepad++ (portable) | `tools\Utilities\` | GitHub release |
| Explorer++ | `tools\Utilities\` | GitHub release |
| WizTree (portable) | `tools\Utilities\` | direct zip |
| Rufus | `tools\Utilities\` | GitHub release |
| Lazesoft Recovery (password/admin) | `tools\Password\` | **downloads as an INSTALLER** `.exe`, not portable — run once on booted Windows to extract, or build its WinPE plugin |
| 7-Zip | `tools\Utilities\` | **downloads as an installer** `.exe` — run once to get the portable payload, or use the portableapps.com build |
| PWRico (Panacea, Linux) | `tools\Password\` | own GitHub release asset — needs a published `pwrico` release |
| Dredge (Panacea, Linux) | `tools\Recovery\` | own GitHub release asset — needs a published `dredge` release |

---

## How to add a tool

1. **`.zip`** (most): extract it, copy the folder into `<USB>\tools\<Category>\`, run the
   `.exe` inside when booted.
2. **Single portable `.exe`** (GPU-Z, OCCT, Rufus, NTPWEdit after unzip): copy the `.exe`
   straight into the category folder.
3. **Installer `.exe`** (Lazesoft, AOMEI, 7-Zip setup): prefer a portable build from
   **portableapps.com** when one exists; otherwise run the installer from the USB on a
   booted Windows. These few aren't pure copy-and-run.

Tools you want available *inside* Panacea WinPE (not just loose on the stick) must have
`"in_winpe": true` in `tools.json` and the WinPE rebuilt (`03-build-winpe.ps1`). Tools on
the USB `\tools` folder are found by the menu either way.

---

## Manual-download ISOs

Panacea boots on **Ventoy**, so there's nothing to run — drop the `.iso` into the right
`ISO\...` folder on the USB and it appears in the boot menu next time you boot.

1. Open the download page in a **browser** (the SourceForge countdown works fine there).
2. Download the **64-bit `.iso`** (amd64 / x86-64).
3. Copy it into the matching `ISO\...` folder on the USB (the Ventoy/Panacea partition —
   its drive letter is whatever Windows assigned, e.g. `D:`).

| ISO | Download page | USB folder |
|---|---|---|
| **SystemRescue** (chntpw password reset) | https://www.system-rescue.org/Download/ | `ISO\10-Rescue\` |
| **GParted** (partition editor) | https://gparted.org/download.php | `ISO\110-GParted\` |
| **Clonezilla** (disk imaging) | https://clonezilla.org/downloads.php | `ISO\120-Clonezilla\` |
| **Super GRUB2 Disk** | https://www.supergrubdisk.org/category/download/supergrub2diskdownload/ | `ISO\100-SuperGrub\` |
| **Kali Linux (Live)** | https://www.kali.org/get-kali/#kali-live | `ISO\40-Linux\` |
| **MemTest86 (PassMark)** | https://www.memtest86.com/download.htm | `ISO\30-Diag\` |
| **Dr.Web LiveDisk** (offline AV — pick the **.iso**, not the USB exe) | https://free.drweb.com/livedisk | `ISO\60-AV\` |
| **Windows 11 Setup** (or use `scripts\06-fetch-windows.ps1`) | https://www.microsoft.com/software-download/windows11 | `ISO\130-Win11\` |

### Kali Linux Live — exact steps

Kali's filename changes every release, so use the page button, never a direct URL:

1. Go to **https://www.kali.org/get-kali/#kali-live**
2. Find **"Kali Linux 64-bit (Live)"**.
3. Click the **HTTP/direct download** icon (the down-arrow), not Torrent.
4. It downloads `kali-linux-<current>-live-amd64.iso` (~4 GB). Copy it into `ISO\40-Linux\`.

---

## A note on antivirus rescue disks

The free *bootable-ISO* AV landscape shrank a lot: most vendors moved to EXE-based USB
creators or Windows-integrated scans.

- **Kaspersky Rescue Disk** — not available to US users (US sales/distribution ban, 2024).
- **ESET SysRescue** — now ships as a Windows "Live Creator" `.exe` that writes a USB
  directly; there is no plain ISO to drop into Ventoy.
- **Dr.Web LiveDisk** — still offers a real `.iso` (choose the ISO download, not the USB
  tool). This is the recommended pick for `ISO\60-AV\`.

You may not need a dedicated AV ISO at all: **SystemRescue** can run ClamAV, **Hiren's
BootCD PE** bundles AV removal tools, and Windows has **Microsoft Defender Offline**
(Windows Security → Virus & threat protection → Scan options → offline scan).

---

## What still downloads automatically (ISOs)

These come down fine via `02-download-isos.ps1` and need no manual step: **Hiren's
BootCD PE**, **Rescuezilla**, **ShredOS**, and your locally-built **Panacea WinPE**.

---

## Finding more tools

- **NirSoft** (nirsoft.net) — 100+ free single-purpose utilities; NirLauncher bundles them.
- **Sysinternals** (live.sysinternals.com) — Microsoft's deep system tools.
- **PortableApps.com** — large library of apps that run without installing.
- **The Portable Freeware Collection** (portablefreeware.com) — curated portable utilities.

---

## Priority

For a password/admin + rescue stick, the ones worth grabbing are **SystemRescue**,
**GParted**, and **Clonezilla**. The AV disks, Kali, Memtest and the stress tools are
optional extras; add them only if you want them.
