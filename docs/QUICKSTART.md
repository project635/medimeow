# Panacea — Quick Start (finish the build)

The end-to-end runbook to turn this repo into a working USB. Everything runs on a
**Windows** machine. ~1–3 hours, mostly downloading (~22 GB).

---

## Before you touch a script

- A **64 GB+ USB 3.x** drive (its contents will be erased).
- ~**60 GB free** disk space for downloads + the WinPE build tree.
- **Turn off / exclude** the repo folder and the USB in your antivirus. Technician
  tools (NirSoft, the password tools) trip AV heuristics — this is expected, and AV
  will silently quarantine them mid-download otherwise.

> None of these steps reboot your PC. (The Windows ADK installer in step 2 may ask
> to restart only if your system already had a pending reboot.)

---

## The seven steps

**1. Open an elevated PowerShell** and go to the scripts folder:
```powershell
cd <path>\medimeow\scripts
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass    # if scripts are blocked
```

**2. Install the toolchain** (Ventoy, aria2, 7-Zip, Windows ADK + WinPE add-on):
```powershell
.\00-prereqs.ps1
```
Confirm it ends with “ADK WinPE tooling found.” (Add `-SkipADK` if you'll use Hiren's
PE instead of building your own.)

**3. Flash Ventoy to the USB** — this ERASES the USB:
```powershell
.\01-flash-ventoy.ps1 -GPT
```
It lists removable disks only, refuses the system disk, and makes you type the
disk's size+model, then `YES`, before writing.

**4. Download the ISOs + tools** (resumable — safe to re-run):
```powershell
.\02-download-isos.ps1
```
Checksums are verified against each project's published sums. If one is unverifiable,
it tells you and skips it unless you add `-AcceptUnverified`.

**5. Build your custom WinPE** (the only step that needs the ADK):
```powershell
.\03-build-winpe.ps1
```
Produces `PanaceaPE.iso`. Run it *after* step 4 so the tools exist to inject.

**6. Deploy everything onto the USB:**
```powershell
.\04-deploy-payload.ps1
```

**7. Verify integrity**, then safely eject:
```powershell
.\05-verify.ps1
```

### Or one command for all seven (step-gated with confirmations):
```powershell
.\build-all.ps1
```

---

## Optional extras

- **Add an official Windows install ISO** to the drive:
  ```powershell
  .\06-fetch-windows.ps1              # Win 11 x64, or -Interactive for a picker
  .\04-deploy-payload.ps1             # copies it into ISO\90-Windows\
  ```
- **Make a single-file image** (one `.iso` or `.img` you write with Rufus):
  see `single-image/SINGLE-IMAGE-GUIDE`.

---

## Boot it

1. Insert the USB, power on, open the firmware boot menu (**F12 / F10 / F9 / Esc**).
2. Pick the USB — the **UEFI** entry on modern machines.
3. The Panacea menu appears. **Enter** boots an entry; **F6** opens Boot Tools
   (reboot, firmware settings, password-reset launcher hints).

For password reset and adding an admin, see `docs/RESET-GUIDE` and
`passwordreset/ADD-ADMIN-GUIDE`.

---

## If something goes wrong

- **WinPE boots to a bare `X:\>`** → PowerShell packages didn't add or `winpeshl.ini`
  didn't take. Rebuild PE (step 5) and confirm no skips for `WinPE-PowerShell`.
- **A tool shows “not on this build”** in the PE menu → it wasn't downloaded before PE
  was built. Run `.\02-download-isos.ps1 -Only <id>` then `.\03-build-winpe.ps1`.
- **Secure Boot blocks boot** → enable Ventoy's secure-boot support (step 3
  `-SecureBoot`) and accept the one-time MOK enrollment, or disable Secure Boot for
  the service session.
- **A stale download URL 404s** → update that item's `version`/`url` in the manifest
  from its `source_page`, then re-run step 4 with `-Only <id>`.

Full detail: `docs/BUILD-GUIDE`.
