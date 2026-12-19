# Panacea — Windows Password Reset Guide

Reset or recover access to a **local** Windows account on a machine you own or are
authorized to service. Four methods, easiest first. Read the two caveats before you start.

> **Prefer a guided menu?** **Method D — PWRico** is Panacea's own tool: it does the
> same offline edit as Method A but with a scan-and-pick list and one-key actions. If
> you like point-and-click, jump to it.

> **Need to add or enable an administrator instead of resetting a password?**
> See **ADD-ADMIN-GUIDE** — it covers enabling the built-in Administrator offline
> (instant, no new account) and creating a new named local admin.

---

## Read first — the two things that actually stop you

### 1. BitLocker (disk encryption)
If the system drive is **BitLocker-encrypted**, no offline tool can read or change the
account database until the drive is unlocked. This is by design — it's the whole point
of encryption. You need the **48-digit recovery key** (from the owner, their Microsoft
account at `account.microsoft.com/devices/recoverykey`, or an organization's AD/Intune).

Check and unlock from WinPE or SystemRescue:

- **WinPE:**
  ```
  manage-bde -status C:
  manage-bde -unlock C: -RecoveryPassword 123456-123456-...(48 digits)
  ```
- **SystemRescue (Linux):**
  ```
  cryptsetup bitlkOpen /dev/nvme0n1p3 win     # or dislocker
  ```

If you don't have the key, stop — you cannot proceed, and that's the correct outcome.

### 2. Microsoft accounts vs local accounts
If the person signs in with a **Microsoft account** (email login), the password lives
online and **cannot be reset offline**. Options:
- Reset it online at `account.live.com/password/reset` from any device, **or**
- Use any method below to **create a new local administrator**, sign in with it, then
  help them re-link or switch the account in Settings.

Local accounts (the classic username/password stored on the PC) can be reset by every
method here.

---

## Method A — SystemRescue + chntpw  *(fastest, command line)*

1. Boot the stick → choose **SystemRescue**.
2. At the prompt, find the Windows partition:
   ```
   lsblk -f
   ```
   Look for the big NTFS partition (often the one after a small EFI/MSR). Say it's `/dev/nvme0n1p3`.
3. Mount it read-write:
   ```
   mkdir -p /mnt/win
   ntfs-3g /dev/nvme0n1p3 /mnt/win
   ```
   If this refuses with a "hibernated/dirty" or BitLocker error, see the caveats above
   (unlock BitLocker, or clear hibernation with `ntfsfix` / boot Windows once).
4. Go to the registry config folder and run chntpw:
   ```
   cd /mnt/win/Windows/System32/config
   chntpw -l SAM                 # list accounts
   chntpw -u "Owner" SAM         # edit the account named Owner
   ```
5. In the chntpw menu choose:
   - **1** — clear (blank) the password  ← recommended; the user sets a new one at next login
   - **2** — unlock/enable a disabled account
   - **3** — promote the user to administrator
   - **q**, then **y** to write changes back.
6. Unmount and reboot:
   ```
   cd /
   umount /mnt/win
   reboot
   ```
7. At Windows, log in with a blank password and set a new one.

> Tip: blanking is safer than setting a new password with chntpw, which can occasionally
> leave EFS/DPAPI-encrypted data unreadable. Blank → user sets their own = cleanest.

---

## Method B — Panacea WinPE, GUI tools  *(point-and-click)*

1. Boot the stick → **Panacea WinPE 11**.
2. In the launcher: **Password Tools**.
3. **NTPWEdit:**
   - Click **(Re)open**, browse to `C:\Windows\System32\config\SAM`.
   - Select the account → **Change password** (leave blank to clear) → **Save changes**.
4. **Lazesoft** (alternative): its Password Recovery module lists accounts and can blank a
   password or create/enable a local admin — follow its on-screen steps.
5. Reboot into Windows and log in.

(If `C:` isn't visible, use the menu's **List disks / volumes**, or unlock BitLocker first.)

---

## Method C — Panacea WinPE, tool-free SYSTEM prompt  *(most flexible)*

This swaps the login-screen accessibility button for a SYSTEM command prompt — ideal when
you need to **create a new local admin** (e.g. Microsoft-account PCs).

1. Boot **Panacea WinPE 11** → **Password Tools** → **Enable SYSTEM cmd at login**.
   (This runs `Create-LocalAdmin.ps1`.)
2. Pick the target Windows install. Choose option **1** (Ease-of-Access) or **2** (Sticky Keys).
   The script backs up the original and swaps in `cmd.exe`.
3. Reboot into **Windows** normally. At the login screen:
   - Option 1: click the **Ease-of-Access** icon (bottom-right), **or**
   - Option 2: press **Shift five times**.
   A **SYSTEM** command prompt opens.
4. In that prompt:
   ```
   net user                                   :: list local accounts
   net user "Owner" NewPass123!               :: reset a known account
   :: --- or create a fresh local admin ---
   net user PanaceaAdmin P@ssw0rd!23 /add
   net localgroup Administrators PanaceaAdmin /add
   ```
5. Close the prompt and log in.
6. **IMPORTANT — restore the helper.** Boot back into Panacea WinPE →
   **Enable SYSTEM cmd at login** → option **3 (Restore)**. Leaving the swap in place is a
   permanent security hole.

---

## Method D — PWRico  *(portable, menu-driven; Windows / Linux / macOS)*

PWRico is Panacea's own cross-platform recovery tool — a guided front-end over the same
offline account-database editing as Method A (chntpw for Windows, `/etc/shadow` for
Linux), with a scan-and-pick list, one-key actions, built-in-Administrator restore, and
the same safety model. It runs from any Linux rescue environment on the stick.

1. Boot the stick → **SystemRescue** (or **Ubuntu**).
2. Mount the Ventoy data partition if it isn't already — SystemRescue usually auto-mounts
   removable media under `/run/media/...`; otherwise `mkdir -p /mnt/usb && mount /dev/sdX1 /mnt/usb`.
3. exFAT doesn't keep the Linux executable bit, so copy PWRico off the stick and make it
   runnable:
   ```
   sudo install -m 755 /path/to/usb/tools/passwordreset/pwrico /tmp/pwrico
   sudo /tmp/pwrico --check     # confirm the engines it needs (ntfs-3g, etc.) are present
   sudo /tmp/pwrico             # run
   ```
4. Pick the detected Windows install, then the action:
   - **Clear (blank) a password** — recommended; user sets a new one at next login
   - **Unlock + enable** a disabled/locked account
   - **Promote** a user to administrator
   - **Restore the built-in Administrator** (enable + blank) — the way back in on
     Microsoft-account PCs
   PWRico confirms before writing and reports exactly what changed.

Same caveats as Method A apply: **BitLocker** must be unlocked first, and **Microsoft
accounts** can't be reset offline — restore the built-in Administrator instead.

---

## After any reset

- Have the owner set a password they control, and reconnect their Microsoft account if used.
- If you created a temporary admin, remove it when done:
  `net user PanaceaAdmin /delete`.
- If you changed BitLocker state to work, re-lock/re-enable it:
  `manage-bde -lock C:` (and confirm protection is on with `manage-bde -status`).
- Confirm the accessibility helper was restored (Method C).

---

## Scope & ethics

These are standard recovery procedures for systems you own or are authorized to service.
The Windows local-account model already assumes that physical access permits local
password reset — which is exactly why BitLocker exists and why this guide treats an
encrypted, key-protected drive as a hard stop rather than something to bypass.
