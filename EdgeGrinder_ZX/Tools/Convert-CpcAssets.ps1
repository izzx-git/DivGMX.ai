param(
    [string]$SourceDir = "",
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($SourceDir)) {
    $SourceDir = Join-Path $PSScriptRoot "..\..\External\EdgeGrinder\Amstrad CPC source code\Source"
}
if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path $PSScriptRoot "..\build\assets"
}

$SourceDir = [System.IO.Path]::GetFullPath($SourceDir)
$OutputDir = [System.IO.Path]::GetFullPath($OutputDir)
[System.IO.Directory]::CreateDirectory($OutputDir) | Out-Null

function Read-AsmBytes([string]$Path) {
    $bytes = New-Object 'System.Collections.Generic.List[byte]'
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        if ($line -match '^\s*(?i:defb|db)\s+(.+)$') {
            $values = ($Matches[1] -replace ';.*$', '') -split ','
            foreach ($value in $values) {
                $token = $value.Trim()
                if ($token -match '^#([0-9A-Fa-f]+)$') {
                    $n = [Convert]::ToInt32($Matches[1], 16)
                } elseif ($token -match '^&([0-9A-Fa-f]+)$') {
                    $n = [Convert]::ToInt32($Matches[1], 16)
                } elseif ($token -match '^0[xX]([0-9A-Fa-f]+)$') {
                    $n = [Convert]::ToInt32($Matches[1], 16)
                } else {
                    $n = [int]::Parse($token, [Globalization.CultureInfo]::InvariantCulture)
                }
                $bytes.Add([byte]($n -band 0xFF))
            }
        }
    }
    return ,$bytes.ToArray()
}

function Read-PanelBlock([string]$Path, [int]$BlockNumber) {
    $lines = [System.IO.File]::ReadAllLines($Path)
    $start = -1
    for ($i = 0; $i -lt $lines.Length; $i++) {
        if ($lines[$i] -match ("^\s*\.PanelBlock{0}\s*$" -f $BlockNumber)) {
            $start = $i + 1
            break
        }
    }
    if ($start -lt 0) { throw "PanelBlock$BlockNumber label not found in CPC EG_Panel.asm" }
    $bytes = New-Object 'System.Collections.Generic.List[byte]'
    for ($i = $start; $i -lt $lines.Length -and $bytes.Count -lt 320; $i++) {
        if ($lines[$i] -match "^\s*\.PanelBlock\d+\s*$") { break }
        if ($lines[$i] -match '^\s*defb\s+(.+)$') {
            $values = ($Matches[1] -replace ';.*$', '') -split ','
            foreach ($value in $values) {
                if ($bytes.Count -ge 320) { break }
                $bytes.Add([byte]([int]::Parse($value.Trim(), [Globalization.CultureInfo]::InvariantCulture) -band 0xFF))
            }
        }
    }
    if ($bytes.Count -ne 320) { throw "PanelBlock$BlockNumber has $($bytes.Count) data bytes, expected 320" }
    return ,$bytes.ToArray()
}

function Get-CpcMode0Pair([int]$value) {
    # CPC Mode 0 pixel bit order, as used in EGGMX ConvertEG:
    # left index bits 0..3 = source bits 7,3,5,1;
    # right index bits 0..3 = source bits 6,2,4,0. Block_Writer4.asm
    # separately swaps the two pixels on alternating raster rows.
    $left = ((($value -shr 7) -band 1) -bor
             ((($value -shr 3) -band 1) -shl 1) -bor
             ((($value -shr 5) -band 1) -shl 2) -bor
             ((($value -shr 1) -band 1) -shl 3))
    $right = ((($value -shr 6) -band 1) -bor
              ((($value -shr 2) -band 1) -shl 1) -bor
              ((($value -shr 4) -band 1) -shl 2) -bor
              (($value -band 1) -shl 3))
    return @([byte]$left, [byte]$right)
}

function Get-CpcPixelIndex(
    [int]$x,
    [int]$y,
    [byte[]]$characters,
    [byte[]]$tiles,
    [byte[]]$map,
    [int]$mapStart,
    [int[]]$rowMap
) {
    $mapTileX = [int][Math]::Floor($x / 16)
    $mapTileY = [int][Math]::Floor($y / 32)
    $tileId = [int]$map[$mapStart + ($mapTileX * 5) + $mapTileY]

    $tilePixelX = $x % 16
    $tilePixelY = $y % 32
    $charX = [int][Math]::Floor($tilePixelX / 4)
    $charY = [int][Math]::Floor($tilePixelY / 8)
    $charId = [int]$tiles[((($charX * 4) + $charY) * 256) + $tileId]

    $row = $tilePixelY % 8
    $storedRow = $rowMap[$row]
    $byteColumn = [int][Math]::Floor(($tilePixelX % 4) / 2)
    $bytePage = $storedRow + (8 * $byteColumn)
    $packed = [int]$characters[($bytePage * 256) + $charId]
    $pair = Get-CpcMode0Pair $packed
    # Block_Writer4.asm applies RRCA to the second byte of every vertical
    # byte pair ("even bytes stored swapped"). In zero-based raster rows that
    # is rows 1,3,5,7: swap the two CPC pixels on those rows.
    if (($storedRow -band 1) -ne 0) {
        $tmp = $pair[0]
        $pair[0] = $pair[1]
        $pair[1] = $tmp
    }
    return [int]$pair[$tilePixelX % 2]
}

$charPath = Join-Path $SourceDir "Char_Graphic5.ASM"
$tilePath = Join-Path $SourceDir "EG_Tiles_Formatted.asm"
$mapPath = Join-Path $SourceDir "EG_Map_Formatted.asm"
$panelPath = Join-Path $SourceDir "EG_Panel.asm"
$palettePath = Join-Path $PSScriptRoot "..\..\External\EdgeGrinder\EGGMX\ConvertGFX\GamePalette.asm"
$logicalToStoredRow = [int[]]@(0,1,3,2,7,6,4,5)

$charData = Read-AsmBytes $charPath
$tileData = Read-AsmBytes $tilePath
$mapData = Read-AsmBytes $mapPath
$paletteData = Read-AsmBytes $palettePath

if ($charData.Length -ne 4096) { throw "Expected 4096 CPC character bytes, found $($charData.Length)" }
if ($tileData.Length -ne 4096) { throw "Expected 4096 CPC tile-definition bytes, found $($tileData.Length)" }
if ($mapData.Length -lt 90) { throw "CPC map is too short to create the initial 10x5-tile viewport" }
if ($paletteData.Length -ne 16) { throw "Expected exactly 16 CPC hardware palette entries, found $($paletteData.Length)" }

# CPC hardware register value -> CPC firmware colour index.
$cpcHardwareCodes = [byte[]]@(0x54,0x44,0x55,0x5C,0x58,0x5D,0x4C,0x45,0x4D,
    0x56,0x46,0x57,0x5E,0x40,0x5F,0x4E,0x47,0x4F,0x52,0x42,0x53,0x5A,
    0x59,0x5B,0x4A,0x43,0x4B)
# CPC firmware palette RGB levels (0, mid, max), in its standard 27-colour order.
$cpcRgb = @(
    @(0,0,0),       @(0,0,128),     @(0,0,255),
    @(128,0,0),     @(128,0,128),   @(128,0,255),
    @(255,0,0),     @(255,0,128),   @(255,0,255),
    @(0,128,0),     @(0,128,128),   @(0,128,255),
    @(128,128,0),   @(128,128,128), @(128,128,255),
    @(255,128,0),   @(255,128,128), @(255,128,255),
    @(0,255,0),     @(0,255,128),   @(0,255,255),
    @(128,255,0),   @(128,255,128), @(128,255,255),
    @(255,255,0),   @(255,255,128), @(255,255,255)
)
function Get-NearestCode([int]$target, [int[]]$levels) {
    $best = 0
    $bestDistance = [int]::MaxValue
    for ($i = 0; $i -lt $levels.Length; $i++) {
        $distance = [Math]::Abs($target - $levels[$i])
        if ($distance -lt $bestDistance) {
            $best = $i
            $bestDistance = $distance
        }
    }
    return $best
}

# Convert CPC RGB levels to the card's RRRGGGBB encoding.  The 3:3:2 output
# cannot represent every CPC mid-blue exactly, so choose the nearest value.
$rgb332 = New-Object byte[] 16
$rgbLevels = [int[]]@(0,36,73,109,146,182,219,255)
$blueLevels = [int[]]@(0,109,182,255)
for ($i = 0; $i -lt 16; $i++) {
    $firmwareIndex = [Array]::IndexOf($cpcHardwareCodes, $paletteData[$i])
    if ($firmwareIndex -lt 0) { throw ("Unknown CPC hardware palette code 0x{0:X2} at slot {1}" -f $paletteData[$i], $i) }
    $rgb = $cpcRgb[$firmwareIndex]
    $r = Get-NearestCode $rgb[0] $rgbLevels
    $g = Get-NearestCode $rgb[1] $rgbLevels
    $b = Get-NearestCode $rgb[2] $blueLevels
    $rgb332[$i] = [byte](($r -shl 5) -bor ($g -shl 2) -bor $b)
}

# Keep both the original CPC codes and the closest RRRGGGBB values.
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "cpc_palette_codes.bin"), $paletteData)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "game_palette_rrrgggbb.bin"), $rgb332)

# One CPC 4x8 character (16 bytes: two CPC Mode 0 bytes per row) becomes one
# 8x8 logical tile by duplicating each source pixel horizontally.
$patterns = New-Object byte[] (256 * 32)
for ($char = 0; $char -lt 256; $char++) {
    for ($row = 0; $row -lt 8; $row++) {
        $storedRow = $logicalToStoredRow[$row]
        $firstByte = $charData[($storedRow * 256) + $char]
        $secondByte = $charData[((8 + $storedRow) * 256) + $char]
        $p0 = Get-CpcMode0Pair $firstByte
        $p1 = Get-CpcMode0Pair $secondByte
        if (($storedRow -band 1) -ne 0) {
            $tmp = $p0[0]; $p0[0] = $p0[1]; $p0[1] = $tmp
            $tmp = $p1[0]; $p1[0] = $p1[1]; $p1[1] = $tmp
        }
        $pixels = @($p0[0], $p0[0], $p0[1], $p0[1],
                    $p1[0], $p1[0], $p1[1], $p1[1])
        $outBase = ($char * 32) + ($row * 4)
        for ($byte = 0; $byte -lt 4; $byte++) {
            $patterns[$outBase + $byte] =
                [byte](($pixels[$byte * 2] -shl 4) -bor $pixels[$byte * 2 + 1])
        }
    }
}
# CPC character 255 is not referenced by the CPC tile table; reserve it as a
# transparent/black blank for the not-yet-converted panel and unused map rows.
[Array]::Clear($patterns, 255 * 32, 32)

# Initial viewport: source map starts at Map+40 (the CPC game pointer), then
# ten source tile columns by five tile rows. Each CPC tile is 4x4 characters;
# each character maps directly to one hardware tile pattern.
$hardwareMap = New-Object byte[] 1200
# Blank placeholder panel and rows outside the 200-line CPC frame.
for ($i = 800; $i -lt 1200; $i++) {
    $hardwareMap[$i] = 255
}
$mapOrigin = 40
for ($sourceX = 0; $sourceX -lt 10; $sourceX++) {
    for ($sourceY = 0; $sourceY -lt 5; $sourceY++) {
        $sourceMapIndex = $mapOrigin + ($sourceX * 5) + $sourceY
        $sourceTile = [int]$mapData[$sourceMapIndex]
        if ($sourceTile -eq 255) {
            throw "Map end marker encountered in initial viewport at source offset $sourceMapIndex"
        }
        for ($charX = 0; $charX -lt 4; $charX++) {
            for ($charY = 0; $charY -lt 4; $charY++) {
                $tilePage = ($charX * 4) + $charY
                $charIndex = [int]$tileData[($tilePage * 256) + $sourceTile]
                $dstX = ($sourceX * 4) + $charX
                $dstY = ($sourceY * 4) + $charY
                $hardwareMap[($dstY * 40) + $dstX] = [byte]$charIndex
            }
        }
    }
}

# CPC gameplay map is column-major: five 16x32 CPC tiles per source column.
# MapPointer starts at Map+40 and advances by five bytes for each new column.
$levelMapBytes = $mapData.Length - $mapOrigin
if (($levelMapBytes % 5) -ne 0) {
    throw "Map+40 contains $levelMapBytes bytes, not a whole number of 5-tile columns"
}
$levelColumnCount = [int]($levelMapBytes / 5)
$levelColumns = New-Object byte[] $levelMapBytes
[Array]::Copy($mapData, $mapOrigin, $levelColumns, 0, $levelMapBytes)

# Resolve each map column into its 80 CPC character IDs. Layout is
# [column][20 hardware tile rows][4 character columns]. The 4x4 source tile
# expansion matches the converter's initial 40x20 viewport and can be consumed
# by a future Layer-2 ring-buffer streamer.
$levelColumnCharIds = New-Object byte[] ($levelColumnCount * 80)
for ($column = 0; $column -lt $levelColumnCount; $column++) {
    for ($tileY = 0; $tileY -lt 5; $tileY++) {
        $sourceTile = [int]$levelColumns[($column * 5) + $tileY]
        for ($charY = 0; $charY -lt 4; $charY++) {
            for ($charX = 0; $charX -lt 4; $charX++) {
                $charIndex = [int]$tileData[((($charX * 4) + $charY) * 256) + $sourceTile]
                $outIndex = ($column * 80) + (($tileY * 4 + $charY) * 4) + $charX
                $levelColumnCharIds[$outIndex] = [byte]$charIndex
            }
        }
    }
}

# CPC original panel art: eight 320-byte blocks = 160x32 Mode-0 pixels.
# CPC screen RAM interleaves scanlines: each block is one scanline modulo 8,
# with four rows spaced eight scanlines apart. Unlike the character blitter,
# the panel blocks are copied directly, so do not apply its alternating-byte
# pixel swap.
# Tileize it to 40 columns x 4 rows of 8x8 hardware tiles. In CPC geometry,
# the fixed panel is addressed from tilemap rows 1..4: wrapped game Y=0..7
# remains a one-tile blank spacer, and panel game Y=168..199 wraps to 8..39.
$panelBitmap = New-Object 'System.Collections.Generic.List[byte]'
for ($block = 0; $block -lt 8; $block++) {
    $panelBitmap.AddRange((Read-PanelBlock $panelPath $block))
}
$panelPatterns = New-Object byte[] (160 * 32)
$panelMap = New-Object byte[] 1200
for ($i = 0; $i -lt $panelMap.Length; $i++) { $panelMap[$i] = 255 }
for ($panelY = 0; $panelY -lt 4; $panelY++) {
    for ($panelX = 0; $panelX -lt 40; $panelX++) {
        $tileId = ($panelY * 40) + $panelX
        $mapY = 1 + $panelY
        $panelMap[($mapY * 40) + $panelX] = [byte]$tileId
        for ($row = 0; $row -lt 8; $row++) {
            $sourceY = ($panelY * 8) + $row
            $sourceBlock = $sourceY % 8
            $sourceRowInBlock = [int][Math]::Floor($sourceY / 8)
            for ($byteX = 0; $byteX -lt 4; $byteX++) {
                # Each destination byte encodes two doubled hardware pixels,
                # so it represents exactly one source CPC pixel.
                $sourceCpcX = ($panelX * 4) + $byteX
                $sourceByteX = [int][Math]::Floor($sourceCpcX / 2)
                $sourceOffset = ($sourceBlock * 320) + ($sourceRowInBlock * 80) + $sourceByteX
                $packed = [int]$panelBitmap[$sourceOffset]
                $pair = Get-CpcMode0Pair $packed
                $pen = [int]$pair[$sourceCpcX % 2]
                $panelPatterns[($tileId * 32) + ($row * 4) + $byteX] =
                    [byte](($pen -shl 4) -bor $pen)
            }
        }
    }
}

# Packed CPC Mode 0 viewport for the Layer-2 8bpp renderer:
# 160x160 CPC pixels, two palette indices per byte, row-major.
$playfieldPacked = New-Object byte[] (80 * 160)
for ($y = 0; $y -lt 160; $y++) {
    for ($xByte = 0; $xByte -lt 80; $xByte++) {
        $x = $xByte * 2
        $left = Get-CpcPixelIndex $x $y $charData $tileData $mapData 40 $logicalToStoredRow
        $right = Get-CpcPixelIndex ($x + 1) $y $charData $tileData $mapData 40 $logicalToStoredRow
        $playfieldPacked[($y * 80) + $xByte] = [byte](($left -shl 4) -bor $right)
    }
}

# Runtime streaming tables for the Layer-2 column streamer.
# tile_char_ids.bin: 256 tiles x 16 character IDs, layout [tile][charY*4+charX]
# over the 4x4 character grid of each CPC tile.
$tileCharIds = New-Object byte[] (256 * 16)
for ($tile = 0; $tile -lt 256; $tile++) {
    for ($charY = 0; $charY -lt 4; $charY++) {
        for ($charX = 0; $charX -lt 4; $charX++) {
            $tileCharIds[($tile * 16) + ($charY * 4) + $charX] =
                [byte]$tileData[((($charX * 4) + $charY) * 256) + $tile]
        }
    }
}

# char_pixels_8bpp.bin: 256 characters x 4 CPC pixel columns x 8 raster rows,
# already converted to RRRGGGBB palette bytes: offset = char*32 + pixel*8 + row.
$charPixels8 = New-Object byte[] (256 * 32)
for ($char = 0; $char -lt 256; $char++) {
    for ($pixel = 0; $pixel -lt 4; $pixel++) {
        for ($row = 0; $row -lt 8; $row++) {
            $packed = [int]$patterns[($char * 32) + ($row * 4) + $pixel]
            $index = ($packed -shr 4) -band 15
            $charPixels8[($char * 32) + ($pixel * 8) + $row] = $rgb332[$index]
        }
    }
}

# Self-check: rebuild the initial 320x160 viewport from the streaming tables
# and compare every pixel with the packed CPC viewport used by earlier demos.
for ($y = 0; $y -lt 160; $y++) {
    $charRow = [int][Math]::Floor($y / 8)
    $tileY = [int][Math]::Floor($charRow / 4)
    $charY = $charRow % 4
    $rowInChar = $y % 8
    for ($x = 0; $x -lt 320; $x++) {
        $cpcX = [int][Math]::Floor($x / 2)
        $mapCol = [int][Math]::Floor($cpcX / 16)
        $c = $cpcX % 16
        $charX = [int][Math]::Floor($c / 4)
        $pixel = $c % 4
        $tileId = [int]$levelColumns[($mapCol * 5) + $tileY]
        $charId = [int]$tileCharIds[($tileId * 16) + ($charY * 4) + $charX]
        $streamed = [int]$charPixels8[($charId * 32) + ($pixel * 8) + $rowInChar]
        $src = [int]$playfieldPacked[($y * 80) + [int][Math]::Floor($cpcX / 2)]
        if (($cpcX % 2) -eq 0) { $nibble = ($src -shr 4) -band 15 } else { $nibble = $src -band 15 }
        $expected = [int]$rgb332[$nibble]
        if ($streamed -ne $expected) {
            throw "Streaming table mismatch at ZX x=$x y=$y (got $streamed, expected $expected)"
        }
    }
}

[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "tile_patterns_4bpp.bin"), $patterns)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "initial_map_40x30.bin"), $hardwareMap)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "panel_patterns_4bpp.bin"), $panelPatterns)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "panel_map_40x30.bin"), $panelMap)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "level_map_columns_5tiles.bin"), $levelColumns)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "level_column_char_ids.bin"), $levelColumnCharIds)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "playfield_160x160_cpc4bpp.bin"), $playfieldPacked)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "tile_char_ids.bin"), $tileCharIds)
[System.IO.File]::WriteAllBytes((Join-Path $OutputDir "char_pixels_8bpp.bin"), $charPixels8)

$manifest = @(
    "Generated by Convert-CpcAssets.ps1",
    "CPC character patterns: 256 x 4x8 pixels; storage row order 1,2,4,3,7,8,6,5 is restored, alternate stored rows have CPC pair order swapped, expanded to 256 x 8x8 hardware tiles.",
    "Hardware patterns: 8192 bytes (256 x 32), 4bpp, left pixel in high nibble.",
    "CPC tile: 4x4 character IDs; converted to a 4x4 block of hardware tile IDs.",
    "Initial map: 40x30 entries; rows 0..19 contain the first 10x5 CPC map tiles from Map+40.",
    "Rows 20..29 use reserved blank pattern 255; panel conversion is a separate step.",
    "Original CPC panel: eight 320-byte blocks are CPC screen-interleaved (source block = raster row mod 8); direct Mode-0 pixel order, no character-writer alternating-byte swap. Converted to 160 panel tile patterns; map rows 1..4, row 0 is the fixed-panel spacer after CPC-geometry wrapping.",
    "Scrolling map: Map+40 contains $levelColumnCount column-major groups of 5 tile IDs; level_map_columns_5tiles.bin preserves them, and level_column_char_ids.bin resolves each group to 80 CPC character IDs (20 rows x 4 chars).",
    "Packed Layer-2 source: 160x160 CPC pixels, 2 palette indices/byte, 12800 bytes; source row order is restored and alternating stored rows have pair order swapped.",
    "Streaming tables: tile_char_ids.bin is 256 tiles x 16 character IDs ([tile][charY*4+charX]); char_pixels_8bpp.bin is 256 characters x 4 CPC pixel columns x 8 rows of RRRGGGBB bytes ([char][pixel][row]). Verified against the packed initial viewport (all 51200 pixels match).",
    "CPC gameplay palette: 16 hardware colour codes in GamePalette order.",
    "RRRGGGBB palette uses nearest 3:3:2 values; CPC mid-blue is not exactly representable.",
    "Next: validate decoded character samples and add scrolling-column update data."
)
[System.IO.File]::WriteAllLines((Join-Path $OutputDir "manifest.txt"), $manifest)

Write-Host "Wrote tile_patterns_4bpp.bin ($($patterns.Length) bytes)"
Write-Host "Wrote initial_map_40x30.bin ($($hardwareMap.Length) bytes)"
Write-Host "Wrote panel_patterns_4bpp.bin ($($panelPatterns.Length) bytes)"
Write-Host "Wrote panel_map_40x30.bin ($($panelMap.Length) bytes)"
Write-Host "Wrote level_map_columns_5tiles.bin ($($levelColumns.Length) bytes, $levelColumnCount columns)"
Write-Host "Wrote level_column_char_ids.bin ($($levelColumnCharIds.Length) bytes)"
Write-Host "Wrote playfield_160x160_cpc4bpp.bin ($($playfieldPacked.Length) bytes)"
Write-Host "Wrote tile_char_ids.bin ($($tileCharIds.Length) bytes)"
Write-Host "Wrote char_pixels_8bpp.bin ($($charPixels8.Length) bytes)"
Write-Host "Wrote cpc_palette_codes.bin ($($paletteData.Length) bytes)"
Write-Host "Output: $OutputDir"
