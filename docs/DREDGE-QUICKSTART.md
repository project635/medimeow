# Dredge — Quick Start (recover files)

Dredge is Panacea's data-recovery / file-undelete tool. It runs from the **Linux** side
of the stick (SystemRescue), because it drives Linux recovery engines (ddrescue,
ntfsundelete, photorec). This card gets you from power-on to the Dredge menu fast.

> **Golden rule:** never recover onto the drive you're recovering *from*. Send recovered
> files to a **different** disk (an external or a second USB). For a failing/clicking
> drive, use **Image drive** first, then recover from the image.

---

## Fastest path: one command

1. Boot the stick → pick **SystemRescue** (the Linux rescue entry).
2. At the `root@sysrescue` prompt, paste this **one line**:

```
mkdir -p /mnt/usb && mount /dev/mapper/VentoyPart /mnt/usb && bash /mnt/usb/tools/Recovery/dredge/run-dredge.sh
```

That mounts the stick's data partition and launches Dredge. Done.

### Why `/dev/mapper/VentoyPart` and not `/dev/sda1`?

When you boot a Ventoy stick, Ventoy wraps the USB's data partition in device-mapper, so
`mount /dev/sda1` fails with **"Can't open blockdev."** The real, mountable exFAT device
is **`/dev/mapper/VentoyPart`**. That's expected, not a fault.

---

## Step by step (if the one-liner errors)

```
ls /dev/mapper/                       # confirm the name (control  ventoy  VentoyPart)
mkdir -p /mnt/usb
mount /dev/mapper/VentoyPart /mnt/usb # if the name differs, use what ls showed
ls /mnt/usb/tools/Recovery/dredge/    # sanity check: dredge + run-dredge.sh
bash /mnt/usb/tools/Recovery/dredge/run-dredge.sh
```

If `mount` says *unknown filesystem type*: `mount -t exfat /dev/mapper/VentoyPart /mnt/usb`.
If it says *already mounted / busy*: `findmnt /dev/mapper/VentoyPart` and run the launcher
from the path it shows.

---

## Using the menu

1. **Pick the source** — the disk/partition you lost files from. On a typical laptop the
   internal Windows drive is the big `ntfs` one (e.g. `/dev/nvme0n1p3`). The `Panacea`
   entries are the stick itself — don't pick those as a source.
2. **Pick a mode:**
   - **Recover ALL deleted files** — bulk first pass.
   - **Browse & pick** — choose from a scan list (names on NTFS, paths on ext).
   - **Carve by file type** — for formatted/corrupted/RAW volumes (content comes back;
     names are lost → `fNNNNNNNN.ext`).
   - **Image drive** — for a failing drive: image it first, recover from the image.
   - **Recover lost partitions** — rebuild a deleted/damaged partition table.
3. **Pick a destination on a DIFFERENT disk** and let it run.

---

## Want a GUI right now?

Dredge itself is a text menu, but SystemRescue ships graphical recovery tools. From the
`root@sysrescue` prompt:

```
startx
```

That opens an XFCE desktop with **qPhotoRec** (a click-driven version of the carving
engine) and **GParted** (partitions). Use those when you'd rather click than type. A
fully clickable Dredge is planned separately (see DREDGE-GUI-PLAN).

---

## When you're done

Quit Dredge with `0`. If you mounted the stick manually: `umount /mnt/usb` (optional), then
reboot.
