param(
    [string]$AssetDir = ""
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($AssetDir)) {
    $AssetDir = Join-Path $PSScriptRoot "..\build\assets"
}
$AssetDir = [System.IO.Path]::GetFullPath($AssetDir)

Add-Type -AssemblyName System.Drawing
$packed = [System.IO.File]::ReadAllBytes((Join-Path $AssetDir "playfield_160x160_cpc4bpp.bin"))
$palette = [System.IO.File]::ReadAllBytes((Join-Path $AssetDir "game_palette_rrrgggbb.bin"))
if ($packed.Length -ne 12800) { throw "Expected 12800 packed CPC bytes, got $($packed.Length)" }
if ($palette.Length -ne 16) { throw "Expected 16 palette entries, got $($palette.Length)" }

function Expand-3([int]$v) {
    return (($v -shl 5) -bor ($v -shl 2) -bor ($v -shr 1))
}
$blueExpand = @(0,109,182,255)
$rgb = New-Object 'System.Drawing.Color[]' 16
for ($i = 0; $i -lt 16; $i++) {
    $c = [int]$palette[$i]
    $r = Expand-3 (($c -shr 5) -band 7)
    $g = Expand-3 (($c -shr 2) -band 7)
    $b = $blueExpand[$c -band 3]
    $rgb[$i] = [System.Drawing.Color]::FromArgb($r,$g,$b)
}

$bmp = New-Object System.Drawing.Bitmap(320,160)
for ($y = 0; $y -lt 160; $y++) {
    for ($xByte = 0; $xByte -lt 80; $xByte++) {
        $v = [int]$packed[($y * 80) + $xByte]
        $left = ($v -shr 4) -band 15
        $right = $v -band 15
        $x = $xByte * 4
        $bmp.SetPixel($x,   $y, $rgb[$left])
        $bmp.SetPixel($x+1, $y, $rgb[$left])
        $bmp.SetPixel($x+2, $y, $rgb[$right])
        $bmp.SetPixel($x+3, $y, $rgb[$right])
    }
}
$out = Join-Path $AssetDir "playfield_preview.png"
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
