# Panacea — Manual Downloads

A few ISOs can't be fetched reliably by `02-download-isos.ps1` and are grabbed by hand
instead. Two reasons:

- **SourceForge** serves a JavaScript "your download will start shortly" page that
  scripted downloaders can't follow (they save the page, not the file).
- **Version-pinned filenames** (Ubuntu, Kali, the AV disks) change with every release,
  so a hard-coded URL goes stale and 404s.

These are marked `"manual": true` in `manifest/isos.json`, so the download script now
**skips them and prints exactly where to get each one** rather than failing.

## How to add a manual ISO

Panacea boots on **Ventoy**, so there's nothing to run — just drop the `.iso` into the
right folder on the USB and it appears in the boot menu next time you boot:

1. Open the download page below in a **browser** (the 10-second SourceForge timer works
   fine in a browser).
2. Download the **64-bit `.iso`** (amd64 / x86-64).
3. Copy it into the matching `ISO\...` folder on the USB (drive letter is whatever
   Windows gave the **Ventoy** partition — e.g. `D:`).

Optional: name SystemRescue `systemrescue.iso` to get its custom menu label; otherwise
Ventoy just lists it by filename.

## The list

| Tool | Download page | USB folder |
|---|---|---|
| **SystemRescue** (chntpw password reset) | https://www.system-rescue.org/Download/ | `ISO\10-Rescue\` |
| **GParted** (partition editor) | https://gparted.org/download.php | `ISO\20-Disk\` |
| **Clonezilla** (disk imaging) | https://clonezilla.org/downloads.php | `ISO\20-Disk\` |
| **Boot-Repair-Disk** | https://sourceforge.net/projects/boot-repair-cd/files/ | `ISO\70-Boot\` |
| **Super Grub2 Disk** | https://www.supergrubdisk.org/category/download/supergrub2diskdownload/ | `ISO\70-Boot\` |
| **Ubuntu Desktop** | https://ubuntu.com/download/desktop | `ISO\40-Linux\` |
| **Kali Linux (Live)** | https://www.kali.org/get-kali/#kali-live | `ISO\40-Linux\` |
| **Memtest86+** | https://www.memtest.org/ | `ISO\30-Diag\` |
| **MemTest86 (PassMark)** | https://www.memtest86.com/download.htm | `ISO\30-Diag\` |
| **Dr.Web LiveDisk** (offline AV — pick the **.iso**, not the USB exe) | https://free.drweb.com/livedisk | `ISO\60-AV\` |
| **FreeDOS** | https://www.freedos.org/download/ | `ISO\80-DOS\` |

## Kali Linux Live — exact steps

Kali's filename changes every release, so use the page button, never a direct URL:

1. Go to **https://www.kali.org/get-kali/#kali-live**
2. Find **"Kali Linux 64-bit (Live)"**.
3. Click the **HTTP/direct download** icon (the down-arrow), not Torrent.
4. It downloads `kali-linux-<current>-live-amd64.iso` (~4 GB). Copy it into `ISO\40-Linux\`.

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

## Portable tools (the `tools\` folder)

The portable Windows utilities don't download reliably by script either (gated/redirect
URLs), so grab the ones you want by hand. They are **portable** — you don't install them;
you place the files on the USB and run them when booted.

| Tool | Download | `D:\tools\...` |
|---|---|---|
| NTPWEdit (password) | cdslow.org.ua/en/ntpwedit | `passwordreset\` |
| Lazesoft Recovery (password/admin) | lazesoft.com/download.html | `passwordreset\` |
| CrystalDiskInfo (SMART) | crystalmark.info/en/download | `disk\` |
| GSmartControl | gsmartcontrol.sourceforge.io | `disk\` |
| AOMEI Partition Assistant | diskpart.com | `disk\` |
| TestDisk / PhotoRec | cgsecurity.org/wiki/TestDisk_Download | `recovery\` |
| HWiNFO (portable) | hwinfo.com/download | `diagnostics\` |
| CPU-Z | cpuid.com/softwares/cpu-z.html | `diagnostics\` |
| GPU-Z | techpowerup.com/gpuz | `diagnostics\` |
| Sysinternals Suite | learn.microsoft.com/sysinternals | `system\` |
| NirLauncher (100+ utilities) | launcher.nirsoft.net | `system\` |
| 7-Zip | 7-zip.org (or portableapps.com for portable) | `utilities\` |
| Notepad++ (portable) | notepad-plus-plus.org/downloads | `utilities\` |
| Explorer++ | explorerplusplus.com | `utilities\` |
| Everything (search) | voidtools.com | `utilities\` |
| Rufus | rufus.ie | `utilities\` |

### How to add a tool

1. **`.zip`** (most): extract it, copy the folder into `D:\tools\<category>\`, run the
   `.exe` inside when booted.
2. **Single portable `.exe`** (GPU-Z, Rufus, NTPWEdit after unzip): copy the `.exe`
   straight into the category folder.
3. **Installer `.exe`** (Lazesoft, AOMEI, 7-Zip setup): prefer a portable build from
   **portableapps.com** when one exists; otherwise run the installer from the USB on a
   booted Windows. These few aren't pure copy-and-run.

Tools you want available *inside* Panacea WinPE (not just loose on the stick) must be
added to `tools.json` with `"in_winpe": true` and the WinPE rebuilt (`03-build-winpe.ps1`).

### Finding more tools

- **NirSoft** (nirsoft.net) — 100+ free single-purpose utilities; NirLauncher bundles them.
- **Sysinternals** (live.sysinternals.com) — Microsoft's deep system tools.
- **PortableApps.com** — large library of apps that run without installing.
- **The Portable Freeware Collection** (portablefreeware.com) — curated portable utilities.

## What still downloads automatically

These come down fine via `02-download-isos.ps1` and need no manual step: **Hiren's
BootCD PE**, **Rescuezilla**, **ShredOS**, and your locally-built **Panacea WinPE**.

## Priority

For a password/admin + rescue stick, the ones worth grabbing are **SystemRescue**,
**GParted**, and **Clonezilla**. The AV disks, Ubuntu, Memtest, and FreeDOS are optional
extras; add them only if you want them.
