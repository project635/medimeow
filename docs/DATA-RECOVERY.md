# Panacea — Data Recovery Guide (Dredge)

Recover deleted files, carve data off formatted/corrupted/RAW volumes, rebuild lost
partitions, and image failing drives — using **Dredge**, Panacea's own portable
recovery tool, run from a Linux rescue environment on the stick.

> **The golden rule: never recover onto the source drive.** Write recovered files to a
> **different** disk — recovering onto the source overwrites the very data you are
> rescuing. Dredge enforces this and refuses a destination on the source disk.

---

## Before you start

- Have a **separate destination** ready: an external drive or a second USB stick with
  enough free space for what you're recovering.
- For a **failing/clicking** drive, don't scan it repeatedly — image it first (below) and
  recover from the image. Every read on bad hardware risks more damage.
- **Encryption:** BitLocker/FileVault/LUKS volumes must be unlocked with their key first.
  Dredge detects and reports encryption rather than pretending to get around it.

---

## Run it

1. Boot the stick → **SystemRescue** (or **Ubuntu**).
2. Mount the Ventoy data partition, and attach your **destination** drive.
3. exFAT doesn't keep the Linux executable bit, so use the included **launcher** — it
   copies Dredge to a tmp dir, marks it runnable, checks its engines, and starts it:
   ```
   sudo bash /path/to/usb/tools/Recovery/dredge/run-dredge.sh
   ```
   It warns (without blocking) if any engine Dredge drives — `ddrescue`, `photorec`,
   `ntfsundelete`, `lsblk` — is missing from PATH; SystemRescue ships them all.
4. Pick the **source** disk or partition, then a recovery mode:
   - **Recover ALL deleted files** — bulk; best first pass.
   - **Browse & pick specific files** — a scan list you select from (NTFS by name,
     ext by path).
   - **Carve by file type** — signature recovery from formatted/corrupted/RAW volumes
     (recovers content; original names are lost — files come out as `fNNNNNNNN.ext`).
   - **Lost-partition recovery** — rebuild a deleted/damaged partition table (backs up
     the current table first and asks before writing).
5. Choose a **destination folder on a different disk** and let it run.

---

## Failing drives — image first

For a dying drive, use Dredge's **image-first** option: it `ddrescue`s the drive to an
image file (with a mapfile so it can resume), then you recover from that image instead of
the failing hardware. Point the image at your destination drive, not the source.

---

## What recovers well, by filesystem

| Filesystem | Named undelete | Notes |
|---|---|---|
| **NTFS** (Windows) | **Reliable** | Names + content recover from the MFT. |
| **ext2/3/4** (Linux) | Best-effort | ext4 often loses the pointers on delete — **carving is the primary path**. |
| **exFAT / FAT** | Limited | Use **carving**. |
| **APFS / HFS+** (macOS) | Carving only | Read-only from Linux; carve content. |

---

## Scope & ethics

Data recovery for drives and data you own or are authorized to service. Dredge operates
read-only on the source and never writes to it; the only disk-modifying action is the
lost-partition rewrite, which backs up the current table and requires your confirmation.
