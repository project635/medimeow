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
| **Kaspersky Rescue Disk** | https://www.kaspersky.com/downloads/free-rescue-disk | `ISO\60-AV\` |
| **ESET SysRescue** | https://www.eset.com/int/support/sysrescue/ | `ISO\60-AV\` |
| **FreeDOS** | https://www.freedos.org/download/ | `ISO\80-DOS\` |

## Kali Linux Live — exact steps

Kali's filename changes every release, so use the page button, never a direct URL:

1. Go to **https://www.kali.org/get-kali/#kali-live**
2. Find **"Kali Linux 64-bit (Live)"**.
3. Click the **HTTP/direct download** icon (the down-arrow), not Torrent.
4. It downloads `kali-linux-<current>-live-amd64.iso` (~4 GB). Copy it into `ISO\40-Linux\`.

## What still downloads automatically

These come down fine via `02-download-isos.ps1` and need no manual step: **Hiren's
BootCD PE**, **Rescuezilla**, **ShredOS**, and your locally-built **Panacea WinPE**.

## Priority

For a password/admin + rescue stick, the ones worth grabbing are **SystemRescue**,
**GParted**, and **Clonezilla**. The AV disks, Ubuntu, Memtest, and FreeDOS are optional
extras; add them only if you want them.
