$ErrorActionPreference = 'Stop'

# Generate the tile bitmap for the "MEGA HERO" win message from the original
# CPC MEGAHERO.ASM (112 bytes = two 7-row x 32-block words).  Each CPC
# character block becomes one 8x8 ZX tile drawn with the single mosaic
# pattern (PAT_ZS_MOSAIC), giving the exact original 32x7 letter grid for
# each word.  The two words are stacked (MEGA at tile row 3, HERO at row 11),
# matching the CPC end sequence layout.

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$src = Join-Path $repoRoot 'External/EdgeGrinder/Amstrad CPC source code/Source/MEGAHERO.ASM'
$outDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'build/assets'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$bytes = New-Object 'System.Collections.Generic.List[byte]'
foreach ($line in [IO.File]::ReadAllLines($src)) {
    if ($line -match 'defb\s+(.+)') {
        foreach ($tok in ($matches[1] -split ',')) {
            $bytes.Add([byte][Convert]::ToInt32($tok.Trim(), 10))
        }
    }
}
if ($bytes.Count -ne 112) { throw "MEGAHERO.ASM has $($bytes.Count) bytes, expected 112" }

$out = New-Object 'System.Collections.Generic.List[byte]'
for ($word = 0; $word -lt 2; $word++) {
    $base = $word * 56
    for ($row = 0; $row -lt 7; $row++) {
        $bits = 0
        for ($col = 0; $col -lt 8; $col++) {
            $b = [int]$bytes[$base + $row * 8 + $col]
            # Bits 7,5,3,1 are lit pixels; bits 6,4,2,0 are their shadows.
            # Only lit pixels draw a mosaic tile so the letter shapes stay crisp.
            for ($k = 0; $k -lt 4; $k++) {
                $p = ($b -shr (7 - 2 * $k)) -band 1
                $pos = 31 - ($col * 4 + $k)
                if ($p -ne 0) { $bits = $bits -bor (1 -shl $pos) }
            }
        }
        $out.Add([byte](($bits -shr 24) -band 0xFF))
        $out.Add([byte](($bits -shr 16) -band 0xFF))
        $out.Add([byte](($bits -shr 8) -band 0xFF))
        $out.Add([byte]($bits -band 0xFF))
    }
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('win_megahero:')
for ($i = 0; $i -lt $out.Count; $i += 8) {
    $end = [Math]::Min($i + 7, $out.Count - 1)
    $parts = for ($j = $i; $j -le $end; $j++) { '0x{0:X2}' -f $out[$j] }
    [void]$sb.AppendLine('    defb ' + ($parts -join ','))
}
[IO.File]::WriteAllText((Join-Path $outDir 'title_win_megahero.asmdata'), $sb.ToString())

for ($word = 0; $word -lt 2; $word++) {
    Write-Host ("== {0} ==" -f $(if ($word -eq 0) { 'MEGA' } else { 'HERO' }))
    for ($row = 0; $row -lt 7; $row++) {
        $o = $word * 28 + $row * 4
        $v = ([int]$out[$o] -shl 24) -bor ([int]$out[$o + 1] -shl 16) -bor
             ([int]$out[$o + 2] -shl 8) -bor [int]$out[$o + 3]
        $s = ''
        for ($col = 0; $col -lt 32; $col++) {
            $s += $(if (($v -band (1 -shl (31 - $col))) -ne 0) { '#' } else { ' ' })
        }
        Write-Host $s
    }
}
Write-Host "Wrote title_win_megahero.asmdata ($($out.Count) bytes)"
