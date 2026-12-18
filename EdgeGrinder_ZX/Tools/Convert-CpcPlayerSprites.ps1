$ErrorActionPreference = "Stop"

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$cpcSource = Join-Path $repoRoot "External\EdgeGrinder\Amstrad CPC source code\Source\EG_Sprites_Player.asm"
$assetDir = Join-Path $PSScriptRoot "..\build\assets"
$assetDir = [System.IO.Path]::GetFullPath($assetDir)
[System.IO.Directory]::CreateDirectory($assetDir) | Out-Null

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

$lines = [System.IO.File]::ReadAllLines($cpcSource)
$rawFrames = New-Object byte[] (7 * 22 * 6)
$groupCounts = New-Object int[] 7
$frame = -1
$group = -1
$rowSelect = 1
$xByte = 0

foreach ($line in $lines) {
    if ($line -match '^\s*\.PlayerSprite([0-6])\s*$') {
        $frame = [int]$Matches[1]
        $group = -1
        $rowSelect = 1
        $xByte = 0
        continue
    }
    if ($frame -lt 0) { continue }
    if ($line -match '^\s*\.PlayerSprite\d+\s*$') {
        $frame = -1
        continue
    }
    $code = ($line -replace ';.*$', '').Trim()
    if ($code -match '^ld\s+l,\(ix\+0\)$') {
        $group++
        $groupCounts[$frame]++
        if ($group -ge 11) { throw "Player frame $frame has more than 11 CPC row-pair groups" }
        $rowSelect = 1
        $xByte = 0
        continue
    }
    if ($group -lt 0) { continue }
    if ($code -match '^res\s+3,h$') {
        $rowSelect = 0
    } elseif ($code -match '^set\s+3,h$') {
        $rowSelect = 1
    } elseif ($code -match '^inc\s+hl$') {
        $xByte++
        if ($xByte -gt 6) { throw "Player frame $frame writes beyond six CPC bytes per row" }
    } elseif ($code -match '^ld\s+\(hl\),\s*(\d+)$') {
        $value = [int]$Matches[1]
        if ($xByte -ge 6) { throw "Player frame $frame writes beyond six CPC bytes per row" }
        $rasterY = ($group * 2) + $rowSelect
        if ($rasterY -ge 22) { throw "Player frame $frame writes beyond its 22-row CPC bounds" }
        $rawFrames[($frame * 132) + ($rasterY * 6) + $xByte] = [byte]$value
    }
}

for ($frame = 0; $frame -lt 7; $frame++) {
    if ($groupCounts[$frame] -ne 11) {
        throw "Player frame $frame has $($groupCounts[$frame]) row-pair groups, expected 11"
    }
}

# Each original CPC player frame is 12x22 Mode-0 pixels (six bytes per row).
# The Spectrum image doubles CPC pixels horizontally. Hardware sprites are
# 16x16, so split each frame into 2x2 transparent 16x16 sprite patterns.
$hwFrames = New-Object byte[] (7 * 4 * 128)
for ($frame = 0; $frame -lt 7; $frame++) {
    for ($quadrantY = 0; $quadrantY -lt 2; $quadrantY++) {
        for ($quadrantX = 0; $quadrantX -lt 2; $quadrantX++) {
            $spriteIndex = ($frame * 4) + ($quadrantY * 2) + $quadrantX
            for ($row = 0; $row -lt 16; $row++) {
                $sourceY = ($quadrantY * 16) + $row
                for ($byteX = 0; $byteX -lt 8; $byteX++) {
                    $pixels = New-Object byte[] 2
                    for ($nibble = 0; $nibble -lt 2; $nibble++) {
                        $outputX = ($byteX * 2) + $nibble
                        $sourceX = ($quadrantX * 8) + [int][Math]::Floor($outputX / 2)
                        if ($sourceX -lt 12 -and $sourceY -lt 22) {
                            $packed = [int]$rawFrames[($frame * 132) + ($sourceY * 6) + [int][Math]::Floor($sourceX / 2)]
                            $pair = Get-CpcMode0Pair $packed
                            $pixels[$nibble] = [byte]$pair[$sourceX % 2]
                        }
                    }
                    $hwFrames[($spriteIndex * 128) + ($row * 8) + $byteX] =
                        [byte](($pixels[0] -shl 4) -bor $pixels[1])
                }
            }
        }
    }
}

# Convert the original CPC grinding animation separately. It is swapped into
# the player's existing 28 pattern slots only while the player is sliding.
$grindSource = Join-Path $repoRoot "External\EdgeGrinder\Amstrad CPC source code\Source\EG_Sprites_Player_Grind.asm"
$grindLines = [System.IO.File]::ReadAllLines($grindSource)
$grindRaw = New-Object byte[] (7 * 22 * 6)
$grindGroups = New-Object int[] 7
$grindFrame = -1
$grindGroup = -1
$grindRowSelect = 1
$grindXByte = 0
foreach ($line in $grindLines) {
    if ($line -match '^\s*\.PlayerSpriteGrind([0-6])\s*$') {
        $grindFrame = [int]$Matches[1]
        $grindGroup = -1
        $grindRowSelect = 1
        $grindXByte = 0
        continue
    }
    if ($grindFrame -lt 0) { continue }
    if ($line -match '^\s*\.PlayerSpriteGrind\d+\s*$') {
        $grindFrame = -1
        continue
    }
    $code = ($line -replace ';.*$', '').Trim()
    if ($code -match '^ld\s+l,\(ix\+0\)$') {
        $grindGroup++
        $grindGroups[$grindFrame]++
        if ($grindGroup -ge 11) { throw "Grind frame $grindFrame has more than 11 row-pair groups" }
        $grindRowSelect = 1
        $grindXByte = 0
        continue
    }
    if ($grindGroup -lt 0) { continue }
    if ($code -match '^res\s+3,h$') {
        $grindRowSelect = 0
    } elseif ($code -match '^set\s+3,h$') {
        $grindRowSelect = 1
    } elseif ($code -match '^inc\s+hl$') {
        $grindXByte++
        if ($grindXByte -gt 6) { throw "Grind frame $grindFrame writes beyond six CPC bytes per row" }
    } elseif ($code -match '^ld\s+\(hl\),\s*(\d+)$') {
        $value = [int]$Matches[1]
        if ($grindXByte -ge 6) { throw "Grind frame $grindFrame writes beyond six CPC bytes per row" }
        $rasterY = ($grindGroup * 2) + $grindRowSelect
        if ($rasterY -ge 22) { throw "Grind frame $grindFrame writes beyond its 22-row CPC bounds" }
        $grindRaw[($grindFrame * 132) + ($rasterY * 6) + $grindXByte] = [byte]$value
    }
}
for ($frame = 0; $frame -lt 7; $frame++) {
    if ($grindGroups[$frame] -ne 11) {
        throw "Grind frame $frame has $($grindGroups[$frame]) row-pair groups, expected 11"
    }
}

$grindHw = New-Object byte[] (7 * 4 * 128)
for ($frame = 0; $frame -lt 7; $frame++) {
    for ($quadrantY = 0; $quadrantY -lt 2; $quadrantY++) {
        for ($quadrantX = 0; $quadrantX -lt 2; $quadrantX++) {
            $spriteIndex = ($frame * 4) + ($quadrantY * 2) + $quadrantX
            for ($row = 0; $row -lt 16; $row++) {
                $sourceY = ($quadrantY * 16) + $row
                for ($byteX = 0; $byteX -lt 8; $byteX++) {
                    $pixels = New-Object byte[] 2
                    for ($nibble = 0; $nibble -lt 2; $nibble++) {
                        $outputX = ($byteX * 2) + $nibble
                        $sourceX = ($quadrantX * 8) + [int][Math]::Floor($outputX / 2)
                        if ($sourceX -lt 12 -and $sourceY -lt 22) {
                            $packed = [int]$grindRaw[($frame * 132) + ($sourceY * 6) + [int][Math]::Floor($sourceX / 2)]
                            $pair = Get-CpcMode0Pair $packed
                            $pixels[$nibble] = [byte]$pair[$sourceX % 2]
                        }
                    }
                    $grindHw[($spriteIndex * 128) + ($row * 8) + $byteX] =
                        [byte](($pixels[0] -shl 4) -bor $pixels[1])
                }
            }
        }
    }
}

[byte[]]$firstFrame = New-Object byte[] (4 * 128)
[Array]::Copy($hwFrames, 0, $firstFrame, 0, $firstFrame.Length)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "player_frames_cpc_mode0.bin"), $rawFrames)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "player_frames_hw_4sprite.bin"), $hwFrames)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "player_grind_frames_hw_4sprite.bin"), $grindHw)
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "player_frame0_hw_4sprite.bin"), $firstFrame)
Write-Host "Wrote player_frames_cpc_mode0.bin ($($rawFrames.Length) bytes, 7 x 12x22)"
Write-Host "Wrote player_frames_hw_4sprite.bin ($($hwFrames.Length) bytes, 7 frames x 4 sprite quadrants)"
Write-Host "Wrote player_grind_frames_hw_4sprite.bin ($($grindHw.Length) bytes, 7 grind frames x 4 quadrants)"
Write-Host "Wrote player_frame0_hw_4sprite.bin ($($firstFrame.Length) bytes)"

Add-Type -AssemblyName System.Drawing
$gamePalette = [System.IO.File]::ReadAllBytes((Join-Path $assetDir "game_palette_rrrgggbb.bin"))
$levels3 = @(0,36,73,109,146,182,219,255)
$levels2 = @(0,109,182,255)
$rgb = New-Object 'System.Drawing.Color[]' 16
for ($i = 0; $i -lt 16; $i++) {
    $c = [int]$gamePalette[$i]
    $rgb[$i] = [System.Drawing.Color]::FromArgb(
        $levels3[($c -shr 5) -band 7],
        $levels3[($c -shr 2) -band 7],
        $levels2[$c -band 3])
}
$scale = 4
$preview = New-Object System.Drawing.Bitmap((7 * 24 * $scale), (22 * $scale))
for ($frame = 0; $frame -lt 7; $frame++) {
    for ($y = 0; $y -lt 22; $y++) {
        for ($x = 0; $x -lt 24; $x++) {
            $quadrantX = [int][Math]::Floor($x / 16)
            $quadrantY = [int][Math]::Floor($y / 16)
            $spriteIndex = ($frame * 4) + ($quadrantY * 2) + $quadrantX
            $localX = $x % 16
            $localY = $y % 16
            $packed = [int]$hwFrames[($spriteIndex * 128) + ($localY * 8) + [int][Math]::Floor($localX / 2)]
            if (($localX % 2) -eq 0) { $pen = ($packed -shr 4) -band 15 }
            else { $pen = $packed -band 15 }
            $colour = if ($pen -eq 0) { [System.Drawing.Color]::Black } else { $rgb[$pen] }
            for ($dy = 0; $dy -lt $scale; $dy++) {
                for ($dx = 0; $dx -lt $scale; $dx++) {
                    $preview.SetPixel((($frame * 24 + $x) * $scale) + $dx, ($y * $scale) + $dy, $colour)
                }
            }
        }
    }
}
$previewPath = Join-Path $assetDir "player_frames_preview.png"
$preview.Save($previewPath, [System.Drawing.Imaging.ImageFormat]::Png)
$preview.Dispose()
Write-Host "Wrote player_frames_preview.png"

# LaserFrame0 is the complete shot. The other routines clip its right edge.
# Count actual IX advances: one blank pair skips both loads, and the first
# commented defb has no corresponding address in the bullet's 8-pair list.
$laser = New-Object byte[] 256
$ix = 0
$writes = 0
foreach ($line in [IO.File]::ReadAllLines((Join-Path (Split-Path $cpcSource) "EG_Sprites_Laser.asm"))) {
    $code = ($line -replace ';.*$', '').Trim()
    if ($code -eq 'jp (iy)') { break }
    if ($code -eq 'inc ixl') { $ix++ }
    elseif ($code -eq 'ld l,(ix+0)') { $x = 0; $y = $ix + 1 }
    elseif ($code -eq 'inc hl') { $x++ }
    elseif ($code -eq 'res 3,h') { $y = $y -band 0xfe }
    elseif ($code -eq 'set 3,h') { $y = $y -bor 1 }
    elseif ($code -match '^ld \(hl\),(\d+)$') {
        if ($x -ge 6 -or $y -ge 16) { throw "Laser pixel outside 24x16" }
        $pair = Get-CpcMode0Pair ([int]$Matches[1])
        $offset = ($x -shr 2)*128 + $y*8 + ($x % 4)*2
        $laser[$offset] = 17 * $pair[0]
        $laser[$offset+1] = 17 * $pair[1]
        $writes++
    }
}
if ($ix -ne 16 -or $writes -ne 40) { throw "Unexpected LaserFrame0: IX=$ix, writes=$writes" }
[IO.File]::WriteAllBytes((Join-Path $assetDir "laser_hw.bin"), $laser)
