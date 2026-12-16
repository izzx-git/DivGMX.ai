param(
    [string]$AssetDir = ""
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($AssetDir)) {
    $AssetDir = Join-Path $PSScriptRoot "..\build\assets"
}
$AssetDir = [System.IO.Path]::GetFullPath($AssetDir)

Add-Type -AssemblyName System.Drawing
$patterns = [System.IO.File]::ReadAllBytes((Join-Path $AssetDir "tile_patterns_4bpp.bin"))
$palette = [System.IO.File]::ReadAllBytes((Join-Path $AssetDir "game_palette_rrrgggbb.bin"))
if ($patterns.Length -ne 8192) { throw "Expected 8192 pattern bytes, got $($patterns.Length)" }
if ($palette.Length -ne 16) { throw "Expected 16 palette entries, got $($palette.Length)" }

function Expand-3([int]$v) {
    return (($v -shl 5) -bor ($v -shl 2) -bor ($v -shr 1))
}
$blueExpand = @(0,109,182,255)
$rgb = New-Object 'System.Drawing.Color[]' 16
for ($i = 0; $i -lt 16; $i++) {
    $c = [int]$palette[$i]
    $rgb[$i] = [System.Drawing.Color]::FromArgb(
        (Expand-3 (($c -shr 5) -band 7)),
        (Expand-3 (($c -shr 2) -band 7)),
        $blueExpand[$c -band 3])
}

$scale = 4
$bmp = New-Object System.Drawing.Bitmap((16 * 8 * $scale),(16 * 8 * $scale))
for ($tile = 0; $tile -lt 256; $tile++) {
    $tileX = $tile % 16
    $tileY = [int][Math]::Floor($tile / 16)
    for ($y = 0; $y -lt 8; $y++) {
        for ($x = 0; $x -lt 8; $x++) {
            $b = [int]$patterns[($tile * 32) + ($y * 4) + [int][Math]::Floor($x / 2)]
            if (($x -band 1) -eq 0) { $pen = ($b -shr 4) -band 15 }
            else { $pen = $b -band 15 }
            $color = $rgb[$pen]
            for ($dy = 0; $dy -lt $scale; $dy++) {
                for ($dx = 0; $dx -lt $scale; $dx++) {
                    $bmp.SetPixel((($tileX * 8 + $x) * $scale + $dx),
                                  (($tileY * 8 + $y) * $scale + $dy),
                                  $color)
                }
            }
        }
    }
}
$out = Join-Path $AssetDir "character_atlas.png"
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
