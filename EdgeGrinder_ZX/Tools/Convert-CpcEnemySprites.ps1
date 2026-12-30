$ErrorActionPreference = "Stop"

# Extract the original CPC enemy sprite banks from the game disk and convert
# them to DivGMX hardware-sprite patterns.
#
# Source: External/EdgeGrinder/Amstrad CPC source code/Work Disks/edge_build.dsk
#   SPRITES.BIN  - normal enemy frames (128 frames x 128 bytes)
#   SPRITESS.BIN - strobed/hit versions of the same frames
#
# The CPC files are stored as raw AMSDOS binary files: a 128-byte AMSDOS
# header followed by the payload.  Payload length is the little-endian word at
# header offset 0x18.  The first payload byte is CPC sprite frame 0.
#
# A CPC frame is 12x21 Mode-0 pixels (six bytes per raster row).  The game
# stores ten row pairs with the bottom row of each pair first:
#   byte 12*p + 2*c     = bottom row (2*p+1), byte column c
#   byte 12*p + 2*c + 1 = top row    (2*p),   byte column c
# followed by the last (21st) row at bytes 120..125.
#
# Each Mode-0 byte contains two 4-bit pixels:
#   left  = b7 | b3<<1 | b5<<2 | b1<<3
#   right = b6 | b2<<1 | b4<<2 | b0<<3
# CPC Mode-0 pixels are twice as wide as ZX pixels, so every CPC pixel is
# duplicated horizontally.  The resulting 24x21 image is split into four
# transparent 16x16 hardware sprite quadrants (TL, TR, BL, BR), two pixels per
# byte, high nibble first.  Index 0 is transparent.

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$dskPath = Join-Path $repoRoot "External\EdgeGrinder\Amstrad CPC source code\Work Disks\edge_build.dsk"
$assetDir = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\build\assets"))
[System.IO.Directory]::CreateDirectory($assetDir) | Out-Null

function Read-ExtendedDskFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Extension
    )

    $disk = [System.IO.File]::ReadAllBytes($Path)
    if ($disk.Length -lt 256 -or [System.Text.Encoding]::ASCII.GetString($disk, 0, 8) -ne "EXTENDED") {
        throw "Not an extended CPC DSK file: $Path"
    }

    $trackCount = [int]$disk[0x30] * [int]$disk[0x31]
    $trackOffsets = New-Object int[] $trackCount
    $offset = 0x100
    for ($track = 0; $track -lt $trackCount; $track++) {
        $trackOffsets[$track] = $offset
        $offset += [int]$disk[0x34 + $track] * 256
    }
    if ($offset -ne $disk.Length) {
        throw "DSK size mismatch: table says $offset bytes, file has $($disk.Length)"
    }

    # Build the logical sector stream: track 0 sectors C1..C9, track 1 C1..C9,
    # and so on.  Physical sectors on the track may be interleaved; the
    # Track-Info table gives where each logical ID is stored.
    $sectors = New-Object System.Collections.Generic.List[byte[]]
    for ($track = 0; $track -lt $trackCount; $track++) {
        $trackOffset = $trackOffsets[$track]
        $sectorCount = [int]$disk[$trackOffset + 0x15]
        $byId = @{}
        for ($sector = 0; $sector -lt $sectorCount; $sector++) {
            $entry = $trackOffset + 0x18 + ($sector * 8)
            $id = [int]$disk[$entry + 2]
            $length = [int]$disk[$entry + 6] -bor ([int]$disk[$entry + 7] -shl 8)
            if ($length -eq 0) { $length = 512 }
            $data = New-Object byte[] $length
            [Array]::Copy($disk, $trackOffset + 0x100 + ($sector * 512), $data, 0, $length)
            $byId[$id] = $data
        }
        for ($id = 0xC1; $id -le 0xC9; $id++) {
            if (-not $byId.ContainsKey($id)) {
                throw "Track $track is missing sector 0x$($id.ToString('X2'))"
            }
            $sectors.Add($byId[$id])
        }
    }

    function Get-DskBlock([int]$block) {
        $result = New-Object byte[] 1024
        [Array]::Copy($sectors[$block * 2], 0, $result, 0, 512)
        [Array]::Copy($sectors[($block * 2) + 1], 0, $result, 512, 512)
        return ,$result
    }

    # The directory occupies track 0 sectors C1..C4 (2 KB = 64 entries).
    $directory = New-Object byte[] 2048
    for ($sector = 0; $sector -lt 4; $sector++) {
        [Array]::Copy($sectors[$sector], 0, $directory, $sector * 512, 512)
    }

    $wantedName = $Name.ToUpperInvariant().PadRight(8).Substring(0, 8)
    $wantedExt = $Extension.ToUpperInvariant().PadRight(3).Substring(0, 3)
    $blocks = New-Object System.Collections.Generic.List[int]
    for ($entryIndex = 0; $entryIndex -lt 64; $entryIndex++) {
        $entry = $entryIndex * 32
        if ($directory[$entry] -gt 0x10) { continue }
        $entryName = [System.Text.Encoding]::ASCII.GetString($directory, $entry + 1, 8)
        $entryExt = [System.Text.Encoding]::ASCII.GetString($directory, $entry + 9, 3)
        if ($entryName -ne $wantedName -or $entryExt -ne $wantedExt) { continue }
        for ($i = 0; $i -lt 16; $i++) {
            $block = [int]$directory[$entry + 16 + $i]
            if ($block -ne 0) { $blocks.Add($block) }
        }
    }
    if ($blocks.Count -eq 0) {
        throw "File '$Name.$Extension' not found in the DSK directory"
    }

    $raw = New-Object System.IO.MemoryStream
    foreach ($block in $blocks) {
        $data = Get-DskBlock $block
        $raw.Write($data, 0, $data.Length)
    }
    $rawBytes = $raw.ToArray()
    if ($rawBytes.Length -lt 128) { throw "File '$Name.$Extension' is shorter than its AMSDOS header" }

    $headerName = [System.Text.Encoding]::ASCII.GetString($rawBytes, 1, 8)
    $headerExt = [System.Text.Encoding]::ASCII.GetString($rawBytes, 9, 3)
    if ($headerName -ne $wantedName -or $headerExt -ne $wantedExt) {
        throw "AMSDOS header mismatch for '$Name.$Extension': got '$headerName.$headerExt'"
    }

    $payloadLength = [int]$rawBytes[0x18] -bor ([int]$rawBytes[0x19] -shl 8)
    if ($payloadLength -le 0 -or 128 + $payloadLength -gt $rawBytes.Length) {
        throw "Invalid payload length $payloadLength for '$Name.$Extension'"
    }
    $payload = New-Object byte[] $payloadLength
    [Array]::Copy($rawBytes, 128, $payload, 0, $payloadLength)
    return ,$payload
}

function Get-CpcMode0Pair([int]$value) {
    $left = ((($value -shr 7) -band 1) -bor
             ((($value -shr 3) -band 1) -shl 1) -bor
             ((($value -shr 5) -band 1) -shl 2) -bor
             ((($value -shr 1) -band 1) -shl 3))
    $right = ((($value -shr 6) -band 1) -bor
              ((($value -shr 2) -band 1) -shl 1) -bor
              ((($value -shr 4) -band 1) -shl 2) -bor
              (($value -band 1) -shl 3))
    return ,@([byte]$left, [byte]$right)
}

function Convert-CpcFramesToHw {
    param([byte[]]$CpcFrames, [int]$FrameCount)

    $hw = New-Object byte[] ($FrameCount * 4 * 128)
    for ($frame = 0; $frame -lt $FrameCount; $frame++) {
        $frameBase = $frame * 128

        # Reconstruct the 21x6 CPC raster in normal top-to-bottom order.
        $rows = New-Object 'byte[][]' 21
        for ($y = 0; $y -lt 21; $y++) { $rows[$y] = New-Object byte[] 6 }
        for ($pair = 0; $pair -lt 10; $pair++) {
            for ($column = 0; $column -lt 6; $column++) {
                $rows[($pair * 2) + 0][$column] = $CpcFrames[$frameBase + ($pair * 12) + ($column * 2) + 1] # top
                $rows[($pair * 2) + 1][$column] = $CpcFrames[$frameBase + ($pair * 12) + ($column * 2) + 0] # bottom
            }
        }
        for ($column = 0; $column -lt 6; $column++) {
            $rows[20][$column] = $CpcFrames[$frameBase + 120 + $column]
        }

        # Decode to 24x21 4-bit pixels (each CPC pixel doubled horizontally).
        $pixels = New-Object 'byte[][]' 21
        for ($y = 0; $y -lt 21; $y++) { $pixels[$y] = New-Object byte[] 24 }
        for ($y = 0; $y -lt 21; $y++) {
            for ($cpcX = 0; $cpcX -lt 12; $cpcX++) {
                $packed = [int]$rows[$y][[int][Math]::Floor($cpcX / 2)]
                $pair = Get-CpcMode0Pair $packed
                $pen = [byte]$pair[$cpcX % 2]
                $pixels[$y][($cpcX * 2) + 0] = $pen
                $pixels[$y][($cpcX * 2) + 1] = $pen
            }
        }

        # Four 16x16 quadrants: TL, TR, BL, BR.
        for ($quadrantY = 0; $quadrantY -lt 2; $quadrantY++) {
            for ($quadrantX = 0; $quadrantX -lt 2; $quadrantX++) {
                $spriteIndex = ($frame * 4) + ($quadrantY * 2) + $quadrantX
                for ($row = 0; $row -lt 16; $row++) {
                    $sourceY = ($quadrantY * 16) + $row
                    for ($byteX = 0; $byteX -lt 8; $byteX++) {
                        $high = 0
                        $low = 0
                        if ($sourceY -lt 21) {
                            $sourceX = ($quadrantX * 16) + ($byteX * 2)
                            if ($sourceX -lt 24) { $high = [int]$pixels[$sourceY][$sourceX] }
                            if (($sourceX + 1) -lt 24) { $low = [int]$pixels[$sourceY][($sourceX + 1)] }
                        }
                        $hw[($spriteIndex * 128) + ($row * 8) + $byteX] = [byte](($high -shl 4) -bor $low)
                    }
                }
            }
        }
    }
    return ,$hw
}

$enemyFrames = Read-ExtendedDskFile -Path $dskPath -Name "SPRITES" -Extension "BIN"
$strobedFrames = Read-ExtendedDskFile -Path $dskPath -Name "SPRITESS" -Extension "BIN"
if ($enemyFrames.Length -ne 16384) { throw "Expected 16384 bytes in SPRITES.BIN, got $($enemyFrames.Length)" }
if ($strobedFrames.Length -ne 16384) { throw "Expected 16384 bytes in SPRITESS.BIN, got $($strobedFrames.Length)" }

$frameCount = $enemyFrames.Length / 128
$enemyHw = Convert-CpcFramesToHw -CpcFrames $enemyFrames -FrameCount $frameCount
$strobedHw = Convert-CpcFramesToHw -CpcFrames $strobedFrames -FrameCount $frameCount

[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_frames_cpc_mode0.bin"), $enemyFrames)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_frames_strobed_cpc_mode0.bin"), $strobedFrames)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_frames_hw_4sprite.bin"), $enemyHw)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_frames_strobed_hw_4sprite.bin"), $strobedHw)
Write-Host "Wrote enemy_frames_cpc_mode0.bin ($($enemyFrames.Length) bytes, $frameCount frames)"
Write-Host "Wrote enemy_frames_strobed_cpc_mode0.bin ($($strobedFrames.Length) bytes)"
Write-Host "Wrote enemy_frames_hw_4sprite.bin ($($enemyHw.Length) bytes, $frameCount x 4 quadrants)"
Write-Host "Wrote enemy_frames_strobed_hw_4sprite.bin ($($strobedHw.Length) bytes)"

# The first demo uses sprite IDs 1 and 3: frames 19..23 (5-frame yo-yo) and
# 30..33 (a complete 4-frame cycle).  Uploading these into sprite patterns
# 28..63 fills the 64-pattern hardware memory exactly.
$demoFrames = @(19, 20, 21, 22, 23, 30, 31, 32, 33)
$demoPatterns = New-Object byte[] ($demoFrames.Count * 4 * 128)
for ($i = 0; $i -lt $demoFrames.Count; $i++) {
    [Array]::Copy($enemyHw, $demoFrames[$i] * 4 * 128, $demoPatterns, $i * 4 * 128, 4 * 128)
}
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_demo_patterns.bin"), $demoPatterns)
Write-Host "Wrote enemy_demo_patterns.bin ($($demoPatterns.Length) bytes, frames $($demoFrames -join ', '))"

# Wave engine: one base frame per sprite ID used by waves 1..4 (IDs 1, 2, 4, 5
# and 9).  Sprite IDs absent from this list keep a spare slot but no art.  Each
# frame is 512 bytes = four 128-byte quadrants (TL, TR, BL, BR), so the whole
# bank is 2560 bytes and lives in the second tape block (page 5, #6000).
$waveIdFrames = [ordered]@{ 1 = 19; 2 = 24; 4 = 34; 5 = 40; 9 = 65 }
$waveFrames = New-Object byte[] ($waveIdFrames.Count * 4 * 128)
$i = 0
foreach ($frame in $waveIdFrames.Values) {
    [Array]::Copy($enemyHw, $frame * 4 * 128, $waveFrames, $i * 4 * 128, 4 * 128)
    $i++
}
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_wave_frames.bin"), $waveFrames)
Write-Host "Wrote enemy_wave_frames.bin ($($waveFrames.Length) bytes, frames $($waveIdFrames.Values -join ', '))"

# Full wave engine: CPC wave-data sprite IDs 0..15 index SpriteLookup
# directly. Keep the original base frame plus the next CPC frame for each ID;
# phase 0 stays in bank 4 at #D400 and phase 1 is staged in bank 6 at #C000.
$waveAllIdFrames = @(19, 24, 30, 34, 40, 46, 52, 58, 65, 71, 77, 85, 93, 101, 107, 113)
$waveAllFrames = New-Object byte[] (16 * 4 * 128)
$wavePhase0 = New-Object byte[] (16 * 4 * 128)
$wavePhase1 = New-Object byte[] (16 * 4 * 128)
for ($id = 0; $id -lt 16; $id++) {
    [Array]::Copy($enemyHw, $waveAllIdFrames[$id] * 4 * 128,
        $waveAllFrames, $id * 4 * 128, 4 * 128)
    [Array]::Copy($enemyHw, $waveAllIdFrames[$id] * 4 * 128,
        $wavePhase0, $id * 4 * 128, 4 * 128)
    [Array]::Copy($enemyHw, ($waveAllIdFrames[$id] + 1) * 4 * 128,
        $wavePhase1, $id * 4 * 128, 4 * 128)
}
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_wave_frames_all.bin"), $waveAllFrames)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_wave_phase0.bin"), $wavePhase0)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "enemy_wave_phase1.bin"), $wavePhase1)
Write-Host "Wrote enemy_wave_frames_all.bin ($($waveAllFrames.Length) bytes, ID order 0..15)"
Write-Host "Wrote enemy_wave_phase0.bin / enemy_wave_phase1.bin ($($wavePhase0.Length) bytes each)"

# Preview sheet for visual comparison with the original CPC bank.
Add-Type -AssemblyName System.Drawing
$gamePalette = [System.IO.File]::ReadAllBytes((Join-Path $assetDir "game_palette_rrrgggbb.bin"))
$levels3 = @(0, 36, 73, 109, 146, 182, 219, 255)
$levels2 = @(0, 109, 182, 255)
$rgb = New-Object 'System.Drawing.Color[]' 16
for ($i = 0; $i -lt 16; $i++) {
    $c = [int]$gamePalette[$i]
    $rgb[$i] = [System.Drawing.Color]::FromArgb(
        $levels3[($c -shr 5) -band 7],
        $levels3[($c -shr 2) -band 7],
        $levels2[$c -band 3])
}

$scale = 4
$frameWidth = 24
$frameHeight = 21
$columns = 16
$rows = [int][Math]::Ceiling($frameCount / $columns)
$labelHeight = 14
$cellWidth = ($frameWidth * $scale) + 6
$cellHeight = ($frameHeight * $scale) + $labelHeight + 6
$preview = New-Object System.Drawing.Bitmap(($columns * $cellWidth), ($rows * $cellHeight))
$graphics = [System.Drawing.Graphics]::FromImage($preview)
$graphics.Clear([System.Drawing.Color]::FromArgb(20, 20, 20))
$font = New-Object System.Drawing.Font("Consolas", 9)
for ($frame = 0; $frame -lt $frameCount; $frame++) {
    $cellX = $frame % $columns
    $cellY = [int][Math]::Floor($frame / $columns)
    $originX = $cellX * $cellWidth
    $originY = $cellY * $cellHeight
    $graphics.DrawString([string]$frame, $font, [System.Drawing.Brushes]::White, $originX, $originY)
    for ($y = 0; $y -lt $frameHeight; $y++) {
        for ($x = 0; $x -lt $frameWidth; $x++) {
            $quadrantX = [int][Math]::Floor($x / 16)
            $quadrantY = [int][Math]::Floor($y / 16)
            $spriteIndex = ($frame * 4) + ($quadrantY * 2) + $quadrantX
            $localX = $x % 16
            $localY = $y % 16
            $packed = [int]$enemyHw[($spriteIndex * 128) + ($localY * 8) + [int][Math]::Floor($localX / 2)]
            if (($localX % 2) -eq 0) { $pen = ($packed -shr 4) -band 15 }
            else { $pen = $packed -band 15 }
            if ($pen -eq 0) { continue }
            $colour = $rgb[$pen]
            $brush = New-Object System.Drawing.SolidBrush($colour)
            $graphics.FillRectangle($brush,
                $originX + ($x * $scale) + 1,
                $originY + $labelHeight + ($y * $scale) + 1,
                $scale, $scale)
            $brush.Dispose()
        }
    }
}
$graphics.Dispose()
$previewPath = Join-Path $assetDir "enemy_frames_preview.png"
$preview.Save($previewPath, [System.Drawing.Imaging.ImageFormat]::Png)
$preview.Dispose()
Write-Host "Wrote enemy_frames_preview.png"
