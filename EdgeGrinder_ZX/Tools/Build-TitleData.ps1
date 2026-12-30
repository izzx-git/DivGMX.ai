$ErrorActionPreference = "Stop"

# Generate original CPC title data for the bank-7 title screen module.
# Sources: ZSFONT.ASM (zoom scroll cubes), EG_Panel.asm (ZoomScrollMsg and
# CreditText). Credit lines use the standard ZX 8x8 A-Z glyphs embedded here
# so the title works regardless of which ROM is paged at #0000.

$projectRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent $projectRoot
$srcDir = Join-Path $repoRoot "External/EdgeGrinder/Amstrad CPC source code/Source"
$outDir = Join-Path $projectRoot "build/assets"
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

function Read-AsmDefb([string]$path, [string]$startLabel, [string]$endLabel) {
    $lines = [System.IO.File]::ReadAllLines($path)
    $active = $false
    $bytes = New-Object 'System.Collections.Generic.List[byte]'
    foreach ($line in $lines) {
        if ($startLabel -ne "" -and $line -match ("^\s*\." + [regex]::Escape($startLabel) + "\s*$")) {
            $active = $true
            continue
        }
        if (-not $active) { continue }
        if ($endLabel -ne "" -and $line -match ("^\s*\." + [regex]::Escape($endLabel) + "\s*$")) { break }
        if ($line -match "^\s*\.") { break }
        if ($line -match "^\s*(?:defb|db)\s+(.+)$") {
            $rhs = $Matches[1] -replace ';.*$', ''
            foreach ($token in ($rhs -split ',')) {
                $t = $token.Trim()
                if ($t -eq "") { continue }
                if ($t -match '^&([0-9A-Fa-f]+)$') {
                    $bytes.Add([byte][Convert]::ToInt32($Matches[1], 16))
                } elseif ($t -match '^[0-9]+$') {
                    $bytes.Add([byte][Convert]::ToInt32($t, 10))
                } else {
                    throw "Unsupported defb token '$t' in $path"
                }
            }
        }
    }
    return ,$bytes.ToArray()
}

function Read-AsmText([string]$path, [string]$label, [byte]$terminator) {
    $lines = [System.IO.File]::ReadAllLines($path)
    $active = $false
    $text = ""
    foreach ($line in $lines) {
        if ($line -match ("^\s*\." + [regex]::Escape($label) + "\s*$")) { $active = $true; continue }
        if (-not $active) { continue }
        if ($line -match "^\s*defs\b" -or $line -match "^\s*align\b") { break }
        if ($line -match '^\s*text\s+"(.*)"') { $text += $Matches[1]; continue }
        if ($line -match '^\s*defb\s+(\d+)\s*$') {
            $v = [byte][Convert]::ToInt32($Matches[1], 10)
            if ($v -eq $terminator) { break }
            $text += [char]$v
            continue
        }
        if ($line -match "^\s*\.") { break }
    }
    return $text
}

function Format-AsmData([string]$name, [byte[]]$data, [int]$perLine = 16) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("${name}:")
    for ($i = 0; $i -lt $data.Length; $i += $perLine) {
        $end = [Math]::Min($i + $perLine, $data.Length) - 1
        $parts = for ($j = $i; $j -le $end; $j++) { "0x{0:X2}" -f $data[$j] }
        [void]$sb.AppendLine("    defb " + ($parts -join ","))
    }
    return $sb.ToString()
}

$zsFont = Read-AsmDefb (Join-Path $srcDir "ZSFONT.ASM") "ZoomScrollFont" ""
if ($zsFont.Length -lt 224 -or ($zsFont.Length -band 7) -ne 0) { throw "ZoomScrollFont has $($zsFont.Length) bytes, expected a multiple of 8 >= 224" }

$zsMsgText = Read-AsmText (Join-Path $srcDir "EG_Panel.asm") "ZoomScrollMsg" 255
$zsMsgBytes = New-Object 'System.Collections.Generic.List[byte]'
foreach ($c in $zsMsgText.ToCharArray()) { $zsMsgBytes.Add([byte][char]$c) }
$zsMsgBytes.Add(255)

# Credit rows from EG_Panel.asm CreditText. Control codes select ink and insert
# a blank line after line 1, so the CPC title has six 8-raster-row credit rows:
#   0: "EDGE GRINDER      BY      COSINE SYSTEMS"  (raster-cycled pen 14/15)
#   1: (blank, inserted by control code 1)
#   2: "CODING                     PAUL KOOISTRA"  (pen 8)
#   3: "GRAPHICS             TREVOR SMILA STOREY"  (pen 12)
#   4: "MUSIC                          TOM[JERRY"  (pen 10)
#   5: "       RELEASED  BY  FORMAT  WAR        "  (raster-cycled pen 14/15)
$creditLines = @(
    "EDGE GRINDER      BY      COSINE SYSTEMS",
    "                                        ",
    "CODING                     PAUL KOOISTRA",
    "GRAPHICS             TREVOR SMILA STOREY",
    "MUSIC                          TOM[JERRY",
    "       RELEASED  BY  FORMAT  WAR        "
)
foreach ($line in $creditLines) {
    if ($line.Length -ne 40) { throw "Credit line length is $($line.Length), expected 40: '$line'" }
}
$creditBytes = New-Object 'System.Collections.Generic.List[byte]'
foreach ($line in $creditLines) {
    foreach ($c in $line.ToCharArray()) {
        $u = [char]::ToUpperInvariant($c)
        if ($u -ge 'A' -and $u -le 'Z') {
            $creditBytes.Add([byte]([int][char]$u - 65))
        } else {
            $creditBytes.Add(26)    # blank / unmapped punctuation ([)
        }
    }
}

$zxRom = [System.IO.File]::ReadAllBytes((Join-Path $repoRoot "External/DivGMX/divgmx_basic/rom/82.rom"))
if ($zxRom.Length -ne 16384) { throw "Unexpected 48K ROM size: $($zxRom.Length)" }
$zxFont = New-Object byte[] (26 * 8)
[Array]::Copy($zxRom, 0x3E08, $zxFont, 0, $zxFont.Length)

[System.IO.File]::WriteAllText((Join-Path $outDir "title_zsfont.asmdata"), (Format-AsmData "title_zs_font" $zsFont))
[System.IO.File]::WriteAllText((Join-Path $outDir "title_zsmsg.asmdata"), (Format-AsmData "title_zs_msg" $zsMsgBytes.ToArray()))
[System.IO.File]::WriteAllText((Join-Path $outDir "title_credits.asmdata"), (Format-AsmData "title_credits" $creditBytes.ToArray()))
[System.IO.File]::WriteAllText((Join-Path $outDir "title_zxfont.asmdata"), (Format-AsmData "title_zx_font" $zxFont))
Write-Host "Wrote title data: zoom font $($zsFont.Length), msg $($zsMsgBytes.Count), credits $($creditBytes.Count), ZX font $($zxFont.Length) bytes"
