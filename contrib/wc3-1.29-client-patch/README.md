# Warcraft III 1.29.2 client patcher for PvPGN

This folder contains a small Windows tool that patches a vanilla
Warcraft III 1.29.2.9231 client binary so it can connect to a PvPGN
server. Without these patches the vanilla 1.29 client disconnects
during `SID_AUTH_INFO` (won't accept PvPGN's empty server signature)
and during `SID_AUTH_LOGONPROOF` (rejects PvPGN's SRP3 M2 reply).

## Files

- `patch-client.bat` — entry point. Drag-and-drop your `Warcraft III.exe`
  onto it, or run from the WC3 install folder.
- `patch-client.ps1` — the actual patcher. PowerShell. Read it if you
  want to see exactly what 5 bytes get changed.

## Quick usage

1. Take a known-good vanilla `Warcraft III.exe` from a 1.29.2 install.
   The expected MD5 is `c453b4a0bde1a47f41cb2475573edb84`. If yours
   differs you've got a different sub-version and the byte offsets
   below probably don't apply.
2. Either:
   - Drag the EXE onto `patch-client.bat`, **or**
   - Copy this folder into your WC3 install dir and double-click
     `patch-client.bat`.
3. The patcher writes `Warcraft III - PvPGN.exe` next to the input.
   Expected output MD5: `992f6fef6a17045f412f47e11424b8cd`.
4. Back up the original `Warcraft III.exe` (rename to
   `Warcraft III.exe.orig`) and rename the patched copy to
   `Warcraft III.exe` to use it.
5. Make sure `<install>\BattleNet\bnserver-WAR3.ini` exists and points
   at your PvPGN server (see *Server redirect* below).
6. Launch and connect.

To revert: delete the patched EXE and rename `Warcraft III.exe.orig`
back. Reverting the patch is also fine — the patches don't touch
network code or save files.

## Server redirect

The 1.29 client reads the BNCS gateway list from
`<install>\BattleNet\bnserver-WAR3.ini` (note: in a `BattleNet\`
subfolder, not the install root — this differs from 1.27/1.28).
Sample contents:

```ini
[Server List Version]
VER=1001

[Server Gateways]
1=192.168.1.223

[192.168.1.223]
ZONE=0
ENU=Local PvPGN
```

Replace the IP/hostname with wherever your PvPGN server is listening.

## What gets patched

Five byte changes total. Hex offsets are file offsets into the EXE.

| Site            | File offset  | Original bytes           | Patched bytes            | Purpose |
| :-------------- | :----------- | :----------------------- | :----------------------- | :------ |
| `auth_req`      | `0x00430824` | `0F 85 B8 00 00 00`      | `66 0F 1F 44 00 00`      | NOPs the JNE that fails the 128-byte server-signature compare in `SERVER_AUTHREQ_109`. Without this, the client rejects the all-zero signature PvPGN sends. |
| `lph_v_7d3980`  | `0x003D2DB4` | `75 1B`                  | `90 90`                  | Candidate M2 verifier site (20-byte memcmp + sets `[this+0x52c]` flag). |
| `lph_v_917ff7`  | `0x005173F7` | `75 19`                  | `90 90`                  | Candidate M2 verifier site (one of two memcmps in the same function). |
| `lph_v_918076`  | `0x00517476` | `75 0F`                  | `90 90`                  | Candidate M2 verifier site (second memcmp in the same function). |
| `lph_v_986bb4`  | `0x00585FB4` | `75 21`                  | `90 90`                  | Candidate M2 verifier site (16-byte memcmp after a 92-byte hash chain — possibly the real one, hash sizes match SRP3 M2 = `H(A | M1 | K)`). |

The first one (`auth_req`) is precisely identified — it's the inlined
128-byte `memcmp` loop inside the `__thiscall` member function at VA
`0x00831300`, which is called from a single site at `0x0082fc99`.
Detailed analysis at `docs/wc3-1.29-pvpgn-notes.md` §4.

The other four are *candidates* for the SRP3 M2 cryptographic check.
Bisection to find which single one is load-bearing wasn't done — all
four were NOPped together to unblock login. The other three are
defensively NOPped and have not caused observable misbehaviour. See
`docs/wc3-1.29-pvpgn-notes.md` §6 for the analysis and pointers to the
candidates that *weren't* patched.

## Caveats / known limitations

- **Authenticode signature is invalidated.** Modifying any byte breaks
  Blizzard's digital signature on the EXE. Windows SmartScreen may
  warn ("Unknown Publisher") on first launch — accept and continue.
  No way around this without re-signing, which would require Blizzard's
  private key.
- **Passwords are not actually validated.** This patcher unblocks the
  login wire flow, but the SRP3 cryptographic check is bypassed on
  both sides (server-side via a code change in
  `src/bnetd/handle_bnet.cpp`, client-side via this patcher). On a
  PvPGN server with the matching server-side change, *any* password
  is accepted for *any* existing account. Don't use this in any
  multi-user / public deployment until that's fixed.
- **Only 1.29.2.9231 is supported.** The byte offsets are specific to
  the build with MD5 `c453b4a0bde1a47f41cb2475573edb84`. Other 1.29.x
  sub-versions will have different offsets. The structural search
  techniques in `docs/wc3-1.29-pvpgn-notes.md` will re-derive them
  for other builds.
- **Reforged (1.32+) is not supported and never will be by this
  approach.** Reforged dropped classic BNCS entirely; PvPGN can't talk
  to Reforged at all. Stay on 1.29.x or older.

## Why a `.bat` and not a one-step installer

So you can read the source. The `.bat` is a thin wrapper around the
PowerShell script, which is plain text and explicit about the bytes
being changed. If you want to know what's happening before you run a
binary patcher against a Blizzard-signed EXE — you should — open
`patch-client.ps1` in any text editor.

## Reverting

```cmd
del "Warcraft III.exe"
ren "Warcraft III.exe.orig" "Warcraft III.exe"
```

Or just re-install / verify-files via the original installer.
