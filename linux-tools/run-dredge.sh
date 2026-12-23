#!/usr/bin/env bash
# run-dredge.sh — launch Dredge from a live Linux environment (SystemRescue / Ubuntu).
#
# Why a launcher? Dredge ships on an exFAT USB, which cannot store the Unix exec
# bit, so the binary can't be run in place. This copies it to a writable tmp dir,
# marks it executable, and runs it there. It also checks that the external CLI
# tools Dredge drives are present (SystemRescue ships them all).
#
# Usage:   bash run-dredge.sh            # from the folder on the stick, or:
#          sudo bash /path/to/run-dredge.sh
# Root is recommended — raw whole-disk access needs it.

set -euo pipefail

# Folder this script lives in (next to the 'dredge' binary on the stick).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HERE/dredge"

if [ ! -f "$BIN" ]; then
    echo "ERROR: 'dredge' binary not found next to this script:" >&2
    echo "       $BIN" >&2
    exit 1
fi

# Warn (do not block) if any tool Dredge shells out to is missing from PATH.
missing=()
for t in ddrescue photorec ntfsundelete lsblk; do
    command -v "$t" >/dev/null 2>&1 || missing+=("$t")
done
if [ "${#missing[@]}" -gt 0 ]; then
    echo "NOTE: tools Dredge uses are not on PATH: ${missing[*]}" >&2
    echo "      SystemRescue ships them all; on a minimal live env install them first" >&2
    echo "      (e.g. apt install gddrescue testdisk ntfs-3g util-linux)." >&2
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "NOTE: not running as root — raw disk access will be limited." >&2
    echo "      Re-run with sudo for full recovery." >&2
fi

# Copy to tmp, make executable, run. Clean up the tmp copy on exit.
TMP="$(mktemp -d /tmp/dredge.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
cp "$BIN" "$TMP/dredge"
chmod +x "$TMP/dredge"

echo "Launching Dredge..."
"$TMP/dredge" "$@"
