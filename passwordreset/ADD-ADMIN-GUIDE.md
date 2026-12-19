# Panacea — Add an Administrator Account (Offline)

How to gain or grant Windows administrator access on a machine you own or are
authorized to service — fully offline, from the Panacea USB. Pick the method that
fits; read the two caveats first.

---

## Read first — the two hard stops

### BitLocker
If the system drive is BitLocker-encrypted, you must unlock it with the 48-digit
recovery key before any offline change. No method here bypasses that.

- WinPE: `manage-bde -status C:` then `manage-bde -unlock C: -RecoveryPassword <48 digits>`
- SystemRescue: `dislocker` or `cryptsetup bitlkOpen`

### Local account vs Microsoft account
Everything below creates or enables a **local** administrator. That is usually the
goal even on a Microsoft-account PC: sign in with the new local admin, then manage
the Microsoft account from inside Windows. You cannot edit a Microsoft-account
password offline.

---

## Which method?

| Goal | Fastest reliable method |
|---|---|
| Just need admin access now, no new account | **Method A** — enable the built-in Administrator |
| Need a specific named admin account | **Method B** — create a new local admin |
| Prefer a GUI, no command line | NTPWEdit (A) or Lazesoft (B), both in Panacea WinPE |
| Prefer command line / no booting Windows first | chntpw in SystemRescue (A) |

---

## Method A — Enable the built-in Administrator  *(instant, no new account)*

Every Windows install already has a built-in `Administrator` account, disabled by
default. Enabling it offline gives you admin immediately, with nothing new to create
and no need to boot Windows first.

### A1 — SystemRescue + chntpw  (command line, slickest)

1. Boot the USB → **SystemRescue**.
2. Find and mount the Windows partition:
   ```
   lsblk -f
   mkdir -p /mnt/win && ntfs-3g /dev/nvme0n1p3 /mnt/win
   ```
3. Edit the built-in Administrator in the SAM:
   ```
   cd /mnt/win/Windows/System32/config
   chntpw -u Administrator SAM
   ```
4. In the chntpw menu:
   - **2** — unlock and enable the account (clears the "disabled" flag)
   - **1** — clear (blank) its password
   - **q**, then **y** to write changes.
5. Unmount and reboot:
   ```
   cd / && umount /mnt/win && reboot
   ```
6. At the login screen, choose **Administrator** and sign in (blank password → set a
   new one immediately).

### A2 — Panacea WinPE + NTPWEdit  (GUI)

1. Boot **Panacea WinPE** → **Administrator / Password Tools** → **NTPWEdit**.
2. **(Re)open** → `C:\Windows\System32\config\SAM`.
3. Select the **Administrator** account:
   - **Unlock** (enables it), and **Change password** (leave blank to clear).
   - **Save changes**.
4. Reboot into Windows and sign in as Administrator.

> After you're done, disable the built-in Administrator again for security:
> `net user Administrator /active:no` (run it from an elevated prompt in Windows).

### A3 — PWRico  (menu-driven, from Linux)

Panacea's own tool does the enable-and-blank in one step, with a confirmation and a
report. From any Linux rescue environment on the stick:

1. Boot **SystemRescue** (or Ubuntu) and mount the Ventoy data partition.
2. exFAT drops the exec bit, so copy PWRico off and run it:
   ```
   sudo install -m 755 /path/to/usb/tools/passwordreset/pwrico /tmp/pwrico
   sudo /tmp/pwrico
   ```
3. Pick the Windows target → **Restore built-in Administrator (enable + blank)**.
4. Reboot, sign in as **Administrator** (blank password), set a new one immediately.

Same stops as the others: unlock BitLocker first; Microsoft-account passwords can't be
edited offline (this local-admin route is the workaround).

---

## Method B — Create a NEW named local administrator

Use this when you need a specific account, e.g. `TechAdmin`, left in place.

### B1 — Lazesoft (GUI, offline)

1. Boot **Panacea WinPE** → **Administrator / Password Tools** → **Lazesoft**.
2. Open its **Password Recovery** module → it lists the Windows install and accounts.
3. Choose the option to **add a new user / create an administrator**, set the name
   and password, and apply. Lazesoft writes the account offline.
4. Reboot into Windows and sign in with the new account.

### B2 — SYSTEM command prompt (via Panacea WinPE)

Creating a brand-new account can't be done against an offline SAM with `net user`
(that command only works on a running Windows). Panacea bridges this cleanly: it
gives you a SYSTEM command prompt at the login screen, where `net user` *does* work.

1. Boot **Panacea WinPE** → **Password Tools** → **Enable SYSTEM cmd at login**
   (this runs `Create-LocalAdmin.ps1` → `Enable-LoginShell`). Pick the target Windows,
   then option **1** (Ease-of-Access button) or **2** (Sticky Keys).
2. Reboot into **Windows**. At the login screen, open the SYSTEM prompt:
   - option 1 → click the **Ease-of-Access** icon (bottom-right), or
   - option 2 → press **Shift** five times.
3. Create the admin:
   ```
   net user TechAdmin "P@ssw0rd!23" /add
   net localgroup Administrators TechAdmin /add
   ```
   To add an existing standard user to admins instead:
   ```
   net localgroup Administrators <existingUser> /add
   ```
4. Close the prompt and sign in as `TechAdmin`.
5. **Restore the helper** — boot back into Panacea WinPE → **Enable SYSTEM cmd at
   login** → option **3 (Restore)**. Leaving it swapped is a security hole.

---

## Verify it worked

From any admin prompt in Windows:

```
net localgroup Administrators      :: the account should be listed
whoami /groups                     :: look for S-1-5-32-544 (Administrators), "Enabled"
```

---

## Clean up when finished

- Disable the built-in Administrator again (if you enabled it):
  `net user Administrator /active:no`
- Remove a temporary account you created:
  `net user TechAdmin /delete`
- Restore the login helper if you used Method B2 (see step 5).
- Re-lock / re-enable BitLocker if you unlocked it:
  `manage-bde -lock C:` then confirm with `manage-bde -status C:`.

---

## Scope & ethics

These are standard administration and recovery procedures for systems you own or are
authorized to service. The Windows local-account model already assumes physical
access permits local admin recovery — which is exactly why full-disk encryption
(BitLocker) exists and is treated here as the real boundary. Keep BitLocker and the
built-in Administrator disabled on machines in normal use.
