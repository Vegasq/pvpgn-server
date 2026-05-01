# 1.29 PvPGN — current state

## Done

- Server: builds, runs from `build/stage/`, listens `:6112`/`:6200`.
- Versioncheck row for `0x1d`/`W3XP_1292` in `conf/versioncheck.json.in`,
  hash `0x3cc7eaf6`, version `1.29.2.15`.
- Client EXE patched with `auth_req` (server signature compare bypass) and
  4 candidate `lph_verify` NOPs (one of which is the real M2 verifier).
- Pre-existing PvPGN bug fixed: `"{}" + '\n'` pointer arithmetic at
  `handle_bnet.cpp:2951` was crashing bnetd the first time a 1.29 client
  loaded the W3 MOTD.
- 1.29.2.9231 client logs in end-to-end and joins
  `Warcraft 3 Frozen Throne` channel.

Patched client EXE: `/home/vegasq/ftp/Warcraft III - PvPGN.exe`, md5
`992f6fef6a17045f412f47e11424b8cd`. Goes in
`<install>\Warcraft III.exe` (replacing the original; the original keeps
a copy at `<install>\Warcraft III.exe.orig` recommended).

`bnserver-WAR3.ini` goes in `<install>\BattleNet\` (subfolder, **not**
the install root — 1.29 changed this from earlier versions).

## Still in tree, must clean up before merge

| File / line | What | Why temporary |
|---|---|---|
| `src/bnetd/handle_bnet.cpp` ~700 | Diagnostic eventlog dumping createaccount salt/verifier | Debug only |
| `src/bnetd/handle_bnet.cpp` ~2225 | Diagnostic eventlog dumping `client_sent` / `server_expected` proofs | Debug only |
| `src/bnetd/handle_bnet.cpp` ~2240 | M1 bypass `if (conn_get_client_proof(c))` | Passwords not actually validated; needs to be guarded behind a flag or fixed properly via §2 below |
| `src/bnetd/handle_bnet.cpp` ~2249 | Forced `RESPONSE_OK` instead of `RESPONSE_EMAIL` | Was a debug experiment; works fine without it now |

## Open work

1. **Bisect lph_verify candidates** to find the single load-bearing one
   (currently NOPping 4: `0x007d39b4`, `0x00917ff7`, `0x00918076`,
   `0x00986bb4`). 5-min job, ~4 EXE rebuilds + 4 retries.
2. **Solve SRP3 properly.** Strongest hypothesis: 1.29 uses MD5 (16 bytes)
   for proofs, PvPGN uses SHA-1 (20 bytes). Confirm by checking whether
   `0x00986b40` (the candidate with a hash chain producing 16 bytes) is
   the load-bearing one in step 1.
3. **Port to `dll_29/applyPatches`** so the EXE on disk stays unmodified.
   Depends on (1) so we know the exact byte to patch.
4. **Other 1.29.x sub-versions** — 1.29.0/1.29.1 will have different
   CheckRevision hashes and probably different patch offsets.

Full technical writeup at `docs/wc3-1.29-pvpgn-notes.md`.
