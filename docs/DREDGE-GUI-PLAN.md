# Dredge - Clickable GUI Overhaul (Design & Implementation Plan)

Status: **planned, not yet built.** This is the blueprint to implement later. It keeps
Dredge's recovery engines and safety model exactly as they are and adds a clickable
front-end on top.

---

## Goal

A point-and-click GUI for Dredge that:

- reuses the existing recovery engines unchanged (ddrescue, ntfsundelete, extundelete,
  photorec) and the same safety model (never writes to the source),
- runs from SystemRescue's graphical environment, launchable from a desktop icon,
- defaults to dark mode and keeps common actions one click away,
- keeps the current text menu (TUI) as a fallback for no-desktop environments.

Scope is **Linux only**, same as the TUI - the engines are Linux tools, so a Windows GUI
would lose ddrescue + named NTFS undelete (established earlier). Not in scope here.

---

## What we're building on (current architecture)

Dredge is already cleanly layered, which makes a GUI straightforward:

- `dredge/engines/` - thin wrappers over the CLI tools (`ddrescue.py`, `ntfsundelete.py`,
  `extfs.py`, `photorec.py`), each a small class with pure-function output parsers.
- `dredge/recovery/` - `detect.py` (enumerate disks via `lsblk`, map filesystem -> engine
  plan), `partitions.py`, `safety.py`.
- `dredge/ui/menu.py` - the current text menu. **UI-agnostic core beneath it.**
- `dredge/util.py` - `Runner` (subprocess wrapper, swappable for tests).

The GUI is a **new front-end** calling the same `recovery` + `engines` APIs the TUI calls.
No engine rewrites.

---

## Design principles

1. **Reuse, don't rewrite** - `engines/` and `recovery/` stay untouched; the GUI is a new
   `gui/` package.
2. **Keep the TUI** - ship both; auto-pick GUI when a display is present, else TUI
   (`--gui` / `--tui` to force).
3. **Dark mode by default.**
4. **Safety is visible and enforced** - source vs destination are clearly separated; the
   source disk is disabled in the destination picker and hard-blocked.
5. **One click for the common path** - "Recover all deleted" and "Image this drive" are
   primary buttons.

---

## Tech choice (options + recommendation)

| Option | Pros | Cons |
|---|---|---|
| **A. PySide6 / Qt** | Native desktop feel, first-class dark mode, mature widgets, clean background-thread progress | Heaviest PyInstaller bundle (~60-100 MB added) |
| **B. Tkinter** | Bundled with Python, lightest, no extra deps | Dated look, weak dark mode, clumsy threading |
| **C. Local web UI (Flask + system browser)** | Plays to web-dev strengths, easy dark/responsive UI, HTML/CSS/JS | Needs a browser + local server running; progress via SSE/websocket |

**Recommendation: A (PySide6)** for a true desktop app with proper dark mode and threaded
progress - or **C (local web UI)** if you'd rather build the interface in HTML/CSS/JS.
This is your call to make before phase 1.

---

## Architecture

- New `dredge/gui/` package: `app.py` (entry), `widgets/` (disk picker, mode panel,
  destination picker, progress, results, log).
- A thin **controller** maps GUI actions to `recovery.detect` + the engines - the same
  calls `menu.py` already makes.
- Long operations (ddrescue, photorec, ntfsundelete) run on a **background worker thread**;
  the UI stays responsive and shows live progress. Reuse the existing output parsers
  (e.g. the ddrescue percent/mapfile parser already exists).
- Entry routing: if `$DISPLAY` is set -> GUI, else TUI; `--gui`/`--tui` override.

---

## UI flows

1. **Pick source** - disk/partition list from `detect.py`; each row shows size, filesystem,
   label, and a badge for whether named undelete is reliable (NTFS) vs carve-only.
2. **Pick mode** - Recover all deleted / Browse & pick / Carve by type / Image drive /
   Recover lost partitions. Modes grey out per filesystem using the same `EnginePlan` logic.
3. **Pick destination** - a different disk; the source disk is disabled here and
   hard-blocked, with a confirm dialog on anything risky.
4. **Run** - live progress (imaging %, files-recovered count, elapsed/ETA) with a Cancel
   button.
5. **Results** - recovered count, "open destination folder", and a log view.
6. **Encryption** - if a volume is encrypted, show a warning banner and block until unlocked
   (same detection the engines already do).

---

## Safety (carried over, non-negotiable)

- Source disk cannot be selected as a destination (disabled in the picker **and** a hard
  block).
- Image-first prompt for a drive flagged failing.
- Read-only on the source; the only disk-modifying action (lost-partition rewrite) still
  backs up the current table and asks first.

---

## Packaging & launch

- **PyInstaller** build, **onedir** recommended for a GUI (faster start, easier to debug) -
  Linux ELF for SystemRescue.
- **exFAT exec-bit:** keep `run-dredge.sh` behavior (copy to tmp + `chmod +x`), and add a
  `.desktop` entry so SystemRescue's XFCE shows a clickable **Dredge** icon.
- **CI:** add a GUI build job (mirrors the Fathom release pattern) producing the GUI ELF as
  a release asset. Keep the TUI build too (or ship one binary exposing both front-ends).

---

## Phases / milestones

1. Scaffold `gui/`, lock the tech decision, dark-theme skeleton, `--gui`/`--tui` routing.
2. Disk picker wired to `recovery/detect`; source selection.
3. Mode panel + destination picker with safety enforcement.
4. Engine integration with background progress (ddrescue %, photorec, ntfsundelete).
5. Results + log views; encryption banner.
6. Packaging (PyInstaller GUI + `.desktop` launcher + CI job) + exFAT launcher update.
7. Test matrix: NTFS named undelete, ext carve, exFAT carve, image-first on a simulated
   failing drive, encryption detection, and destination-blocked-on-source.

---

## Risks & open decisions

Risks:
- Qt bundle size on the minimal SystemRescue target - mitigate with onedir + strip.
- Running X in SystemRescue (`startx`) - document, and consider a desktop entry that
  auto-launches.
- Progress-parsing fragility from CLI tools - reuse the parsers the engines already have.
- Keeping TUI and GUI at feature parity.

Open decisions for you, before phase 1:
1. **Qt vs local web UI** (A vs C above).
2. **onefile vs onedir** packaging.
3. **One combined binary** (GUI+TUI) vs **separate** GUI/TUI binaries.
4. **Auto-launch into the GUI** on SystemRescue boot vs manual (`startx` then icon).
