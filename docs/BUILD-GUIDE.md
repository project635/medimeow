# Panacea — Build Guide

Complete, step-by-step build on a Windows machine. Budget **1–3 hours** mostly
spent downloading (~22 GB of ISOs/tools; ~28 GB if you add a Windows ISO), plus
~15 min building WinPE.

---

## 0. Before you start

**Hardware**
- A **64 GB or larger USB 3.x** flash drive. (32 GB only fits a lean subset.) The
  whole drive is erased.
- The build PC needs ~60 GB free scratch space for downloads + the WinPE build tree.

**Software** (installed for you by `00-prereqs.ps1`)
- **Ventoy** — boot engine
- **aria2** — resumable parallel downloader
- **7-Zip** — archive extraction
- **Windows ADK + WinPE add-on** — to build your custom PE

**One-time antivirus note.** A technician toolkit contains password and system tools
that AV flags by heuristic (NirSoft especially). Before building, **exclude the repo
folder and the USB** in your AV, or downloads will be silently quarantined. This is
expected for this class of tool.

> **Heads-up — no restarts required.** None of these scripts reboot your machine.
> The ADK installer *may* ask to restart if a reboot is pending from another update;
> if so, that's Windows, not Panacea.

---

## 1. Get an elevated PowerShell

Right-click **Windows PowerShell → Run as administrator**. Everything runs from the
`scripts` folder:

```powershell
cd <path>\panacea\scripts
```

If scripts are blocked, allow them for this session only:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

---

## 2. Prerequisites

```powershell
.\00-prereqs.ps1
```

Installs the toolchain via winget. If you'll use **Hiren's PE instead of building
your own**, skip the multi-GB ADK:

```powershell
.\00-prereqs.ps1 -SkipADK
```

Confirm at the end it reports the **ADK WinPE tooling found**. If not, install the
*Windows PE add-on for the ADK* manually from Microsoft and re-run.

---

## 3. Flash Ventoy to the USB  *(erases the USB)*

```powershell
.\01-flash-ventoy.ps1 -GPT
```

- It lists **only removable disks** and refuses your system disk.
- Enter the disk number, then **type the exact size+model** to confirm, then type
  `YES` to run.
- `-GPT` is right for modern UEFI machines. Omit it only if you must support very old
  BIOS-only hardware (MBR).
- **Secure Boot:** add `-SecureBoot` to request Ventoy's secure-boot support. The
  exact CLI flag varies by Ventoy version, so the script prints `VentoyCLI /?` and
  shows you the final command before running. If in doubt, flash without it and later
  toggle **Secure Boot Support** in the `Ventoy2Disk.exe` GUI (Option menu).

After this, the USB has two partitions: a small EFI one and a large exFAT data
partition **labeled `Ventoy`**. Everything else lands on that data partition.

---

## 4. Download ISOs + tools

```powershell
.\02-download-isos.ps1
```

- Downloads everything in `manifest/isos.json` and `manifest/tools.json` into
  `.staging/`, resumable (safe to Ctrl-C and re-run).
- **Checksums are verified** against each project's published sums file. Items that
  publish no machine-readable checksum are skipped unless you pass
  `-AcceptUnverified` (after you eyeball the hash on the project's page shown in the
  output).
- Scope it while testing:
  ```powershell
  .\02-download-isos.ps1 -Only systemrescue,ntpwedit
  .\02-download-isos.ps1 -IsoOnly
  .\02-download-isos.ps1 -ToolsOnly
  ```
- A `panacea.lock.json` records the verified hashes for later integrity checks.

**If a URL has gone stale** (projects move files on every release): the download fails
loudly rather than installing the wrong file. Open the manifest, update that item's
`version`/`url` from its `source_page`, and re-run with `-Only <id>`.

---

## 5. Build your custom WinPE

```powershell
.\03-build-winpe.ps1
```

What it does, in order: `copype` → mount `boot.wim` → add feature packages (WMI, .NET,
PowerShell, storage, HTA, **SecureStartup** for BitLocker unlock) → inject the Panacea
launcher + the `in_winpe` tools from `.staging` → commit → `MakeWinPEMedia` →
`PanaceaPE.iso` in `.staging/00-WinPE/`.

Notes:
- Run it **after** step 4 so the tools exist to inject. If you build PE first, the
  menu will show "not on this build" for missing tools — just re-run after downloading.
- It wipes its own scratch tree (`C:\PanaceaPE_build`) each run. Pass `-KeepWork` to
  inspect the mounted image.
- If a run dies mid-mount, the next run auto-discards the stale mount. To clean up
  manually: `Dism /Cleanup-Wim`.

---

## 6. Deploy to the USB

```powershell
.\04-deploy-payload.ps1
```

Finds the `Ventoy` volume automatically (or pass `-Drive X`), builds the `ISO/` tree,
and copies ISOs, tools, the Ventoy config/theme, and the docs onto the stick. Re-runnable.

---

## 7. Verify

```powershell
.\05-verify.ps1
```

Re-hashes each ISO on the USB against `panacea.lock.json` and reports any
missing/changed files. Then **safely eject**.

---

## Optional — add a Windows install ISO

Panacea ships no Windows media, but it boots a Windows setup ISO natively, so the
stick can install or repair Windows too.

**Fetch an official ISO (recommended):**

```powershell
.\06-fetch-windows.ps1                      # Windows 11, latest, English x64
.\06-fetch-windows.ps1 -Win 10 -Language "English International"
.\06-fetch-windows.ps1 -Interactive         # pick version/edition/language in a GUI
```

This uses Fido (the same official-ISO resolver Rufus uses) to download **your own**
copy straight from Microsoft's servers into the staging `90-Windows` slot. Microsoft's
links are time-limited (~24 h), so let it finish in one go. Then run
`.\04-deploy-payload.ps1`, which copies it to `<USB>\ISO\90-Windows\`.

Prefer to do it by hand? Just drop any Windows 10/11 `.iso` into
`<USB>\ISO\90-Windows\` — Ventoy lists it automatically, no rebuild.

**Unsupported hardware (no TPM 2.0 / Secure Boot):** Panacea's `config/ventoy.json`
turns on Ventoy's Windows 11 bypass, so these are enabled by default:

- `VTOY_WIN11_BYPASS_CHECK` — skips the TPM, Secure Boot, RAM, and CPU checks during
  setup (it writes the `LabConfig` registry keys for you; works with a standard Win11 ISO).
- `VTOY_WIN11_BYPASS_NRO` — lets you finish setup offline and create a **local** account
  instead of being forced into a Microsoft account.

To *require* the hardware checks instead, set both to `"0"` in `config/ventoy.json`.

> **BitLocker note:** a clean install is unaffected, but repairing or accessing an
> existing *encrypted* install still needs its recovery key — the bypass only skips
> setup's hardware checks, not disk encryption.

---

## One-shot build

All of the above, step-gated with confirmations:

```powershell
.\build-all.ps1
```

Rebuild just the payload later (USB already flashed, ISOs already downloaded):

```powershell
.\build-all.ps1 -SkipPrereqs -SkipFlash -SkipDownload -SkipWinPE
```

---

## Booting the stick

1. Insert the USB, power on, open the firmware boot menu (commonly **F12 / F10 / F9 /
   Esc**; on some systems **F2/Del** → Boot).
2. Pick the USB (often shown twice — pick the **UEFI** entry on modern machines).
3. The Panacea (Ventoy) menu appears. **Enter** boots an entry; **F6** opens Boot Tools
   (reboot, firmware settings, the password-reset launcher hints).

---

## Troubleshooting

**"Secure Boot" blocks boot.** Either enable Ventoy secure-boot support (step 3) and
accept its one-time MOK enrollment on first boot, or disable Secure Boot in firmware
for the service session. Some payload ISOs are unsigned and need one or the other.

**A Linux ISO boots to a black screen / hangs.** From the Ventoy menu press the
checksum/boot-mode key and try the ISO in **grub2 mode** or with **nomodeset** (Ventoy
exposes these per-ISO).

**WinPE boots to a bare `X:\>` prompt instead of the menu.** `winpeshl.ini` didn't take,
or PowerShell packages weren't added. Rebuild PE (step 5) and confirm the package-add
step reported no skips for `WinPE-PowerShell`.

**A tool says "not on this build" in the PE menu.** It wasn't downloaded before PE was
built. Run `.\02-download-isos.ps1 -Only <id>` then `.\03-build-winpe.ps1` again.

**AV deletes files during the build.** Exclude the repo + USB (see §0). NirSoft and
password tools trip heuristics by nature.

**Downloads crawl or 403.** aria2 is resumable — just re-run step 4. A persistent 403
usually means a stale URL; update the manifest item.

---

## Extending Panacea

- **Add an ISO:** drop it into the right `ISO/NN-*/` folder on the stick. Optionally add
  `menu_alias` + `menu_tip` entries in `config/ventoy.json` for a clean label and tip.
- **Add a portable tool:** add an entry to `manifest/tools.json` (`in_winpe: true` to
  bake it into PE), re-download, re-deploy, and rebuild PE if needed.
- **Rebrand:** change `$Panacea.Name` in `scripts/Panacea.Config.ps1` and the wordmark
  in `scripts/_gen_background.py` (re-run it to regenerate the theme background).
