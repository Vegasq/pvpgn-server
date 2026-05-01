<#
    Warcraft III 1.29.2.9231 client patcher for PvPGN.

    Applies 5 byte patches that let the vanilla 1.29 client connect to a
    PvPGN server. Specifically:

      auth_req      - bypass the 128-byte server-signature compare
      lph_v_7d3980  ) one of these is the actual SRP3 M2 verifier; the
      lph_v_917ff7  ) other three are NOPped harmlessly. Bisecting which
      lph_v_918076  ) single one is load-bearing is left as future work.
      lph_v_986bb4  )

    See docs/wc3-1.29-pvpgn-notes.md in the pvpgn-server repo for the
    full background.

    Usage:
        powershell -ExecutionPolicy Bypass -File patch-client.ps1 [-In <path>] [-Out <path>] [-Force]

    Without -In / -Out, defaults to:
        In  = .\Warcraft III.exe
        Out = .\Warcraft III - PvPGN.exe

    Verifies the input MD5 matches the known 1.29.2.9231 hash before
    patching, and verifies each patch site contains the expected
    original bytes. Refuses to write the output if anything looks off,
    unless -Force is passed.
#>

[CmdletBinding()]
param(
    [string]$In = "Warcraft III.exe",
    [string]$Out = "Warcraft III - PvPGN.exe",
    [switch]$Force
)

$ErrorActionPreference = "Stop"

# (offset, original-bytes-hex, patched-bytes-hex, name)
$patches = @(
    @{ Offset = 0x00430824; Orig = "0F85B8000000"; New = "660F1F440000"; Name = "auth_req"      },
    @{ Offset = 0x003D2DB4; Orig = "751B";         New = "9090";         Name = "lph_v_7d3980" },
    @{ Offset = 0x005173F7; Orig = "7519";         New = "9090";         Name = "lph_v_917ff7" },
    @{ Offset = 0x00517476; Orig = "750F";         New = "9090";         Name = "lph_v_918076" },
    @{ Offset = 0x00585FB4; Orig = "7521";         New = "9090";         Name = "lph_v_986bb4" }
)

$ExpectedInputMd5  = "C453B4A0BDE1A47F41CB2475573EDB84"  # vanilla 1.29.2.9231
$ExpectedOutputMd5 = "992F6FEF6A17045F412F47E11424B8CD"  # all 5 patches applied

function HexToBytes([string]$hex) {
    $bytes = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        $bytes[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16)
    }
    return ,$bytes
}

function FileMd5([string]$path) {
    $hasher = [System.Security.Cryptography.MD5]::Create()
    try {
        $stream = [System.IO.File]::OpenRead($path)
        try {
            $hashBytes = $hasher.ComputeHash($stream)
        } finally { $stream.Close() }
    } finally { $hasher.Dispose() }
    return ([System.BitConverter]::ToString($hashBytes)).Replace("-", "")
}

if (-not (Test-Path $In)) {
    Write-Host "ERROR: Input file '$In' not found." -ForegroundColor Red
    Write-Host "Run this script from your Warcraft III install folder, or pass -In <path>."
    exit 1
}

$inFull = (Resolve-Path $In).Path
Write-Host "Input:  $inFull"

# Verify input MD5
$inMd5 = FileMd5 $inFull
Write-Host "Input MD5: $inMd5"
if ($inMd5 -ne $ExpectedInputMd5) {
    Write-Host ""
    Write-Host "WARNING: input MD5 does not match the expected vanilla 1.29.2.9231 hash" -ForegroundColor Yellow
    Write-Host "  expected: $ExpectedInputMd5"
    Write-Host "  got:      $inMd5"
    Write-Host "This patcher was developed against 1.29.2.9231 (build 9d2368a59e)."
    if (-not $Force) {
        Write-Host "Re-run with -Force to patch anyway (likely won't work — different builds have different offsets)." -ForegroundColor Yellow
        exit 2
    }
    Write-Host "-Force passed; continuing despite mismatch." -ForegroundColor Yellow
}

# Read input bytes
$bytes = [System.IO.File]::ReadAllBytes($inFull)
Write-Host "Read $($bytes.Length) bytes."

# Verify each patch site contains the expected ORIGINAL bytes before
# touching anything. Avoids producing a half-patched mess.
foreach ($p in $patches) {
    $orig = HexToBytes $p.Orig
    for ($i = 0; $i -lt $orig.Length; $i++) {
        $cur = $bytes[$p.Offset + $i]
        if ($cur -ne $orig[$i]) {
            $name = $p.Name
            $off = "0x{0:X8}" -f $p.Offset
            Write-Host "ERROR: patch $name site at file offset $off does not match expected bytes." -ForegroundColor Red
            Write-Host "  expected: $($p.Orig)"
            $found = ""
            for ($j = 0; $j -lt $orig.Length; $j++) {
                $found += "{0:X2}" -f $bytes[$p.Offset + $j]
            }
            Write-Host "  got:      $found"
            if (-not $Force) {
                Write-Host "Aborting. Re-run with -Force to override (output likely broken)." -ForegroundColor Yellow
                exit 3
            }
            Write-Host "-Force passed; continuing despite mismatch." -ForegroundColor Yellow
            break
        }
    }
}

# Apply patches
foreach ($p in $patches) {
    $new = HexToBytes $p.New
    for ($i = 0; $i -lt $new.Length; $i++) {
        $bytes[$p.Offset + $i] = $new[$i]
    }
    $off = "0x{0:X8}" -f $p.Offset
    Write-Host "  patched $($p.Name)  off=$off  $($p.Orig) -> $($p.New)"
}

# Write output
$outFull = if ([System.IO.Path]::IsPathRooted($Out)) { $Out } else { Join-Path (Split-Path -Parent $inFull) $Out }
[System.IO.File]::WriteAllBytes($outFull, $bytes)
Write-Host "Wrote:  $outFull"

# Verify output MD5
$outMd5 = FileMd5 $outFull
Write-Host "Output MD5: $outMd5"
if ($outMd5 -ne $ExpectedOutputMd5) {
    Write-Host "NOTE: output MD5 differs from the reference build hash." -ForegroundColor Yellow
    Write-Host "  expected: $ExpectedOutputMd5"
    Write-Host "  got:      $outMd5"
    Write-Host "This is fine if you patched a non-canonical input or used -Force."
} else {
    Write-Host "Output MD5 matches the reference build. Patch successful." -ForegroundColor Green
}

Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Back up your original 'Warcraft III.exe' (rename to 'Warcraft III.exe.orig' or similar)."
Write-Host "  2. Rename '$Out' to 'Warcraft III.exe'."
Write-Host "  3. Make sure <install>\BattleNet\bnserver-WAR3.ini points at your PvPGN server."
Write-Host "  4. Launch the game and connect."
