#!/usr/bin/env bash
#
# build-grub-iso.sh — Panacea single-ISO variant.
# Builds ONE hybrid (BIOS + UEFI) bootable .iso that loopback-boots the Linux
# rescue tools, using GRUB2's standard loopback.cfg mechanism. Write the result
# to a USB with Rufus (DD/Image mode), balenaEtcher, or `dd`.
#
# SCOPE / HONEST LIMITS:
#   * Includes the loopback-capable Linux ISOs only (SystemRescue, GParted,
#     Clonezilla, Rescuezilla, Ubuntu, Kali, Super Grub2, Boot-Repair).
#   * Does NOT include WinPE (Windows can't be redistributed and does not
#     loopback-boot cleanly) — use the Ventoy .img variant for the full toolkit,
#     or keep a separate WinPE stick.
#   * The output .iso is as large as the ISOs you include (~15-18 GB).
#
# REQUIREMENTS: grub-mkrescue + xorriso + mtools (Linux, or Windows via WSL).
#   Debian/Ubuntu:  sudo apt-get install grub-pc-bin grub-efi-amd64-bin xorriso mtools
#
# USAGE:
#   ./build-grub-iso.sh [--src <staged-iso-dir>] [--out <path.iso>]
#   Default --src is ../.staging (where 02-download-isos.ps1 placed them),
#   default --out is ./Panacea-Single.iso
set -euo pipefail

SRC="../.staging"
OUT="./Panacea-Single.iso"
while [ $# -gt 0 ]; do
  case "$1" in
    --src) SRC="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

for bin in grub-mkrescue xorriso; do
  command -v "$bin" >/dev/null || { echo "ERROR: '$bin' not found. Install grub-pc-bin grub-efi-amd64-bin xorriso mtools." >&2; exit 1; }
done
[ -d "$SRC" ] || { echo "ERROR: source dir not found: $SRC" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/boot/grub" "$WORK/ISO"

# ISOs that are known to support GRUB loopback booting (via loopback.cfg).
# Matched by filename stem against what 02-download placed in the category folders.
# name|relative-source-glob|menu label
ENTRIES=(
  "systemrescue|10-Rescue/systemrescue.iso|SystemRescue  (chntpw password reset)"
  "gparted|20-Disk/gparted-live.iso|GParted Live"
  "clonezilla|20-Disk/clonezilla.iso|Clonezilla"
  "rescuezilla|20-Disk/rescuezilla.iso|Rescuezilla"
  "ubuntu|40-Linux/ubuntu-desktop.iso|Ubuntu Desktop"
  "kali|40-Linux/kali-live.iso|Kali Linux Live"
  "supergrub2|70-Boot/supergrub2.iso|Super Grub2 Disk"
  "bootrepair|70-Boot/boot-repair-disk.iso|Boot-Repair-Disk"
)

CFG="$WORK/boot/grub/grub.cfg"
cat > "$CFG" <<'HEADER'
# Panacea single-ISO — GRUB2 multiboot menu (loopback)
insmod all_video
insmod loopback
insmod iso9660
insmod part_gpt
insmod part_msdos
set timeout=30
set default=0
set menu_color_normal=cyan/black
set menu_color_highlight=black/cyan

HEADER

count=0
for e in "${ENTRIES[@]}"; do
  IFS='|' read -r id glob label <<< "$e"
  srcfile="$SRC/$glob"
  if [ ! -f "$srcfile" ]; then
    echo "  skip (not downloaded): $label"
    continue
  fi
  cp "$srcfile" "$WORK/ISO/$id.iso"
  echo "  added: $label"
  # Generic, low-maintenance loopback entry: source the ISO's own loopback.cfg.
  # This avoids hard-coding per-distro kernel/initrd paths (what Ventoy avoids too).
  cat >> "$CFG" <<ENTRY
menuentry "$label" {
    set isofile="/ISO/$id.iso"
    loopback loop \$isofile
    if [ -e (loop)/boot/grub/loopback.cfg ]; then
        root=(loop)
        configfile /boot/grub/loopback.cfg
    elif [ -e (loop)/boot/grub/grub.cfg ]; then
        root=(loop)
        configfile /boot/grub/grub.cfg
    else
        echo "This ISO has no loopback.cfg; it may not boot this way."
        echo "Use the Ventoy .img variant for it. Press any key..."
        read
    fi
    loopback --delete loop
}

ENTRY
  count=$((count+1))
done

cat >> "$CFG" <<'FOOTER'
menuentry "Reboot"   { reboot }
menuentry "Shutdown" { halt }
FOOTER

if [ "$count" -eq 0 ]; then
  echo "ERROR: no usable ISOs found under $SRC. Run 02-download-isos.ps1 first." >&2
  exit 1
fi

echo "==> Building hybrid ISO ($count entries) -> $OUT"
grub-mkrescue --compress=xz -o "$OUT" "$WORK" \
  -- -volid "PANACEA" 2>/dev/null

echo "==> Done: $OUT  ($(du -h "$OUT" | cut -f1))"
echo "    Write to USB with Rufus (DD/Image mode), balenaEtcher, or:"
echo "      sudo dd if=$OUT of=/dev/sdX bs=4M status=progress oflag=sync"
