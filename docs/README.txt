Panacea — Bootable Technician Toolkit

A modern, Ventoy-based multiboot USB in the spirit of Medicat: one stick
that boots a custom Windows PE, Linux rescue environments, disk/imaging
tools, hardware diagnostics, offline antivirus, and offline Windows
password reset — built entirely from official sources with a one-command
build.

  Working name. Rename the whole project by changing $Panacea.Name in
  scripts/Panacea.Config.ps1.

------------------------------------------------------------------------

What makes this different from classic Medicat

  ------------------------------------------------------------------------
                          Classic Medicat          Panacea
  ----------------------- ------------------------ -----------------------
  Boot engine             Large prebuilt WinPE     Ventoy — drop-in ISOs,
                          image                    themed menu, trivial
                                                   updates

  Contents                Bundled                  Downloaded from
                          (redistribution-murky)   official sources at
                                                   build time — nothing
                                                   copyrighted is shipped

  WinPE                   Prebuilt by a third      You build your own from
                          party                    Microsoft ADK (clean,
                                                   trusted, current)

  Updates                 Re-download the whole    Bump one line in a
                          pack                     manifest, re-run one
                                                   script

  Password reset          chntpw only              chntpw (Linux) + WinPE
                                                   GUI tools + tool-free
                                                   SYSTEM-shell method

  Verification            Trust the pack           SHA256 verified against
                                                   each project’s
                                                   published sums at
                                                   download
  ------------------------------------------------------------------------

------------------------------------------------------------------------

What’s on the stick

-   Panacea WinPE 11 — your custom PE with NTPWEdit, Lazesoft,
    partition/SMART/diagnostic tools, Sysinternals, file managers.
-   Hiren’s BootCD PE — a second, independent Windows PE as a fallback.
-   SystemRescue — Linux rescue; the fast chntpw password-reset path.
-   GParted / Clonezilla / Rescuezilla — partitioning, cloning, imaging.
-   Memtest86+ / MemTest86 — RAM testing.
-   Ubuntu / Kali Live — full Linux environments for data recovery and
    security work.
-   Kaspersky Rescue / ESET SysRescue — offline malware removal.
-   Boot-Repair-Disk / Super Grub2 Disk — bootloader and UEFI repair.
-   FreeDOS — BIOS/firmware flashing.
-   ShredOS — secure disk wiping (clearly labeled; destructive).
-   Drop-in slot for your own Windows 10/11 install ISO.
-   tools/ — a payload of portable Windows utilities reachable from any
    booted environment.

Full list and sources: manifest/isos.json, manifest/tools.json.

------------------------------------------------------------------------

Quick start

From an elevated PowerShell, with a blank 64GB+ USB 3.x drive inserted:

    cd panacea\scripts
    .\build-all.ps1

It walks you through: prerequisites → flash Ventoy (erases the USB) →
download everything → build your WinPE → deploy → verify. Each phase
pauses for confirmation. See docs/QUICKSTART for the seven-step runbook,
or docs/BUILD-GUIDE for full detail and running phases individually.

Prefer one file to write with Rufus instead of an assembled stick? See
single-image/SINGLE-IMAGE-GUIDE — a single .iso (Linux rescue tools) or
a single .img (the full toolkit, WinPE included).

------------------------------------------------------------------------

Password reset

Two paths, both documented step-by-step in RESET-GUIDE:

1.  SystemRescue + chntpw — boot Linux, clear/unlock a local account
    from the command line. Fastest.
2.  Panacea WinPE — GUI tools (NTPWEdit, Lazesoft) or the tool-free
    “SYSTEM prompt at the login screen” method (Create-LocalAdmin.ps1),
    which also creates a fresh local administrator.

Two real-world caveats, covered in the guide: - BitLocker: an encrypted
drive must be unlocked with its recovery key before any offline edit. No
tool gets around this by design. - Microsoft accounts: can’t be reset
offline (they live online). The workaround is creating/enabling a local
admin and signing in with that.

  Authorized use only. These are standard recovery functions for
  machines you own or are authorized to service. Physical access already
  implies local-account reset under the Windows security model — that’s
  why full-disk encryption (BitLocker) exists and why the guide treats
  it as the real boundary.

------------------------------------------------------------------------

USB layout after a build

    <USB> (Ventoy)
    ├─ ISO/
    │  ├─ 00-WinPE/      PanaceaPE.iso, HBCD_PE_x64.iso
    │  ├─ 10-Rescue/     systemrescue.iso
    │  ├─ 20-Disk/       gparted, clonezilla, rescuezilla
    │  ├─ 30-Diag/       memtest86+, memtest86
    │  ├─ 40-Linux/      ubuntu, kali
    │  ├─ 50-Wipe/       shredos        (destructive)
    │  ├─ 60-AV/         kaspersky, eset
    │  ├─ 70-Boot/       boot-repair, super grub2
    │  ├─ 80-DOS/        freedos
    │  └─ 90-Windows/    (your own Windows install ISO — drop it here)
    ├─ tools/            portable Windows utilities by category
    ├─ docs/             these guides
    └─ ventoy/           ventoy.json, ventoy_grub.cfg, theme/

------------------------------------------------------------------------

Maintenance

-   Update a tool/ISO: bump version/url in the manifest, then
    .\02-download-isos.ps1 -Only <id> and .\04-deploy-payload.ps1.
-   Rebuild WinPE after changing the launcher or PE tools:
    .\03-build-winpe.ps1.
-   Add a new ISO: drop it in the right ISO/ subfolder — Ventoy picks it
    up with no rebuild. Add a menu_alias/menu_tip entry in
    config/ventoy.json for a nice label.
-   Manual-download ISOs: a few sources (SourceForge, version-pinned
    distros) can’t be scripted reliably; the download script skips them
    and prints where to get each one. See docs/MANUAL-DOWNLOADS for the
    full list, pages, and target folders.

------------------------------------------------------------------------

Legal & redistribution

Panacea ships no copyrighted ISOs or Windows components. The build
scripts download each item from its official source on your machine, and
you build WinPE from Microsoft’s ADK yourself. Respect each tool’s
license. Don’t redistribute a populated stick.
