# Panacea — Single-Image Variants

The main Panacea build produces a **Ventoy USB** (assembled, drop-in, updatable).
If you instead want **one file to write to a USB with Rufus**, there are two forms.
Pick based on whether you need the Windows PE tools.

| | Single `.iso` (GRUB) | Single `.img` (Ventoy) |
|---|---|---|
| Contents | Linux rescue tools only | **Everything**, incl. Panacea WinPE |
| Password reset | Yes — `chntpw` via SystemRescue | Yes — chntpw **and** WinPE GUI tools |
| Enable admin | Yes — built-in Administrator via chntpw | Yes — all methods |
| Write with | Rufus (ISO/DD mode), Etcher, `dd` | Rufus (DD mode), Win32DiskImager, `dd` |
| Build on | Linux or Windows+WSL | Any Windows (image the built USB) |
| Boot modes | BIOS + UEFI (hybrid) | BIOS + UEFI (Ventoy) |
| Updatable | Rebuild whole ISO | Rebuild / re-image |

> **Which should you use?** If you need the WinPE password/admin GUIs, use the
> `.img`. If you mainly need a Linux rescue + chntpw password/admin stick in one
> downloadable file, the `.iso` is smaller and simpler.

---

## Variant A — Single `.iso` (GRUB2 multiboot)

One hybrid BIOS+UEFI ISO that loopback-boots the Linux rescue tools: SystemRescue,
GParted, Clonezilla, Rescuezilla, Ubuntu, Kali, Super Grub2, Boot-Repair.

**Not included:** WinPE (Windows can't be redistributed and doesn't loopback-boot
cleanly). You still get offline password reset and built-in-Administrator enable
through **SystemRescue → chntpw** (see RESET-GUIDE / ADD-ADMIN-GUIDE, Method A1).

### Build it

1. First download the payload ISOs with the normal kit (`02-download-isos.ps1`)
   so they're sitting in `.staging/`.
2. On a Linux box, or Windows with **WSL** (`wsl --install`, then open Ubuntu):
   ```bash
   sudo apt-get update
   sudo apt-get install -y grub-pc-bin grub-efi-amd64-bin xorriso mtools
   cd single-image
   bash build-grub-iso.sh --src ../.staging --out ./Panacea-Single.iso
   ```
3. Output: `Panacea-Single.iso` (~15–18 GB, depending on which ISOs you included).

### Write it to USB

- **Rufus:** select the ISO, choose **Write in DD Image mode** when prompted.
- **balenaEtcher:** select the ISO → Flash.
- **dd:** `sudo dd if=Panacea-Single.iso of=/dev/sdX bs=4M status=progress oflag=sync`

> The builder uses GRUB's standard `loopback.cfg` mechanism, so it doesn't hard-code
> per-distro kernel paths — the same reason Ventoy is robust. An ISO without a
> `loopback.cfg` will show a note in the menu rather than boot; use the `.img` for it.

---

## Variant B — Single `.img` (full toolkit, incl. WinPE)

A disk image of the complete Ventoy stick: one file that carries Ventoy + every ISO
+ WinPE + tools. This is the way to get the **entire** toolkit as a single writable
file, because a plain `.iso` can't carry WinPE.

You don't need a separate builder — you image the USB you already built.

### Build it

1. Build the normal Panacea USB end to end (`build-all.ps1`).
2. Create a single image of that USB:
   - **Windows — Win32DiskImager:** pick the USB drive, set an output path like
     `Panacea.img`, click **Read**. (Win32DiskImager reads the whole device to a file.)
   - **Windows — PowerShell + dd for Windows** (`dd` from chocolatey/`dd-for-windows`):
     ```
     dd if=\\.\PhysicalDriveN of=Panacea.img bs=4M
     ```
     Find `N` with `wmic diskdrive list brief` (match the USB by size/model).
   - **Linux/WSL:** `sudo dd if=/dev/sdX of=Panacea.img bs=4M status=progress`
3. Output: `Panacea.img` (~22 GB, the size of the populated USB).

> Tip: image a USB that is **only as large as the payload** (e.g. build onto a 32 GB
> stick) so the `.img` isn't needlessly huge. You can write that image to any USB of
> equal or larger size afterward.

### Write it to USB

- **Rufus:** select `Panacea.img` → **DD Image mode** → Start.
- **Win32DiskImager:** pick the image and the target USB → **Write**.
- **dd:** `sudo dd if=Panacea.img of=/dev/sdX bs=4M status=progress oflag=sync`

After writing, the USB behaves exactly like a freshly built Panacea stick — same
menu, same tools, WinPE included.

---

## Trade-offs vs. the normal Ventoy build

The assembled Ventoy USB (the default) stays the best day-to-day form: you can drop
in or update a single ISO without rebuilding anything, and add your own Windows
install ISO to `ISO/90-Windows/` anytime. The single-file variants are for
**distribution and quick cloning** — handing someone one file, or re-flashing many
identical sticks — at the cost of having to rebuild/re-image to change contents.
