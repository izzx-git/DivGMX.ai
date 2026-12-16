$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = "C:\Users\Admin\Documents\GitHub\DivGMX.ai\External\EdgeGrinder\EGGMX\ConvertGFX"
$codes = [byte[]]@(0x54,0x44,0x55,0x5C,0x58,0x5D,0x4C,0x45,0x4D,
    0x56,0x46,0x57,0x5E,0x40,0x5F,0x4E,0x47,0x4F,0x52,0x42,0x53,0x5A,
    0x59,0x5B,0x4A,0x43,0x4B)
$cpcRgb = @(
    @(0,0,0),@(0,0,128),@(0,0,255),@(128,0,0),@(128,0,128),@(128,0,255),
    @(255,0,0),@(255,0,128),@(255,0,255),@(0,128,0),@(0,128,128),
    @(0,128,255),@(128,128,0),@(128,128,128),@(128,128,255),@(255,128,0),
    @(255,128,128),@(255,128,255),@(0,255,0),@(0,255,128),@(0,255,255),
    @(128,255,0),@(128,255,128),@(128,255,255),@(255,255,0),@(255,255,128),
    @(255,255,255)
)
function Get-Mode0Pair([int]$v) {
    $left = ((($v -shr 7) -band 1) -bor ((($v -shr 3) -band 1) -shl 1) -bor
             ((($v -shr 5) -band 1) -shl 2) -bor ((($v -shr 1) -band 1) -shl 3))
    $right = ((($v -shr 6) -band 1) -bor ((($v -shr 2) -band 1) -shl 1) -bor
              ((($v -shr 4) -band 1) -shl 2) -bor (($v -band 1) -shl 3))
    return ,@($left,$right)
}
$paletteCodes = [IO.File]::ReadAllBytes((Join-Path $root "GamePalette.bin"))
$colors = New-Object 'System.Drawing.Color[]' 16
$levels3 = @(0,36,73,109,146,182,219,255)
$levels2 = @(0,109,182,255)
for($i=0;$i -lt 16;$i++){
    $idx=[Array]::IndexOf($codes,$paletteCodes[$i])
    $c=$cpcRgb[$idx]
    $r=0; $g=0; $b=0
    for($n=1;$n -lt 8;$n++){if([Math]::Abs($c[0]-$levels3[$n]) -lt [Math]::Abs($c[0]-$levels3[$r])){$r=$n}}
    for($n=1;$n -lt 8;$n++){if([Math]::Abs($c[1]-$levels3[$n]) -lt [Math]::Abs($c[1]-$levels3[$g])){$g=$n}}
    for($n=1;$n -lt 4;$n++){if([Math]::Abs($c[2]-$levels2[$n]) -lt [Math]::Abs($c[2]-$levels2[$b])){$b=$n}}
    $colors[$i]=[Drawing.Color]::FromArgb($levels3[$r],$levels3[$g],$levels2[$b])
}

# Simulate EG_Panel.asm's PanelBlockPrn: each 320-byte block writes four
# 80-byte raster rows, with the original screen-address stepping.
$screen = New-Object byte[] (80*200)
$dest = 21*8*80
for($block=0;$block -lt 8;$block++){
    $data=[IO.File]::ReadAllBytes((Join-Path $root ("PanelBlock{0}.bin" -f $block)))
    for($row=0;$row -lt 4;$row++){
        $offset=$dest
        for($i=0;$i -lt 80;$i++){$screen[$offset+$i]=$data[$row*80+$i]}
        $dest += 8*80
    }
    $dest -= 31*80
}

$scale=3
$bmp=New-Object Drawing.Bitmap((320*$scale),(200*$scale))
for($y=0;$y -lt 200;$y++){
    for($xb=0;$xb -lt 80;$xb++){
        $pair=Get-Mode0Pair ([int]$screen[$y*80+$xb])
        for($p=0;$p -lt 2;$p++){
            $color=$colors[$pair[$p]]
            for($dx=0;$dx -lt 2;$dx++){
                for($dy=0;$dy -lt $scale;$dy++){
                    $bmp.SetPixel((($xb*4)+($p*2)+$dx)*$scale,($y*$scale)+$dy,$color)
                }
            }
        }
    }
}
$out="C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\build\assets\scorpion_panel_preview.png"
$bmp.Save($out,[Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
