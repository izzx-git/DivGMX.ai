$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$cpcSource = "C:\Users\Admin\Documents\GitHub\DivGMX.ai\External\EdgeGrinder\Amstrad CPC source code\Source"
$gmxSource = "C:\Users\Admin\Documents\GitHub\DivGMX.ai\External\EdgeGrinder\EGGMX\ConvertGFX"

function Read-DefbBlock([string]$Path, [int]$BlockNumber) {
    $lines = [IO.File]::ReadAllLines($Path)
    $start = -1
    for ($i=0; $i -lt $lines.Length; $i++) {
        if ($lines[$i] -match ("^\s*\.PanelBlock{0}\s*$" -f $BlockNumber)) { $start=$i+1; break }
    }
    if ($start -lt 0) { throw "PanelBlock$BlockNumber label not found" }
    $list = New-Object 'System.Collections.Generic.List[byte]'
    for ($i=$start; $i -lt $lines.Length -and $list.Count -lt 320; $i++) {
        if ($lines[$i] -match "^\s*\.PanelBlock\d+\s*$") { break }
        if ($lines[$i] -match "^\s*defb\s+(.+)$") {
            $rhs = $Matches[1] -replace ';.*$',''
            foreach ($token in ($rhs -split ',')) {
                if ($list.Count -ge 320) { break }
                $list.Add([byte]([int]$token.Trim() -band 255))
            }
        }
    }
    if ($list.Count -ne 320) { throw "PanelBlock$BlockNumber has $($list.Count) bytes, expected 320" }
    return ,$list.ToArray()
}

function Get-CpcMode0Pair([int]$v) {
    $left = ((($v -shr 7) -band 1) -bor ((($v -shr 3) -band 1) -shl 1) -bor
             ((($v -shr 5) -band 1) -shl 2) -bor ((($v -shr 1) -band 1) -shl 3))
    $right = ((($v -shr 6) -band 1) -bor ((($v -shr 2) -band 1) -shl 1) -bor
              ((($v -shr 4) -band 1) -shl 2) -bor (($v -band 1) -shl 3))
    return ,@($left,$right)
}

$panelSource = Join-Path $cpcSource "EG_Panel.asm"
$panelBytes = New-Object 'System.Collections.Generic.List[byte]'
for ($block=0; $block -lt 8; $block++) { $panelBytes.AddRange((Read-DefbBlock $panelSource $block)) }

$hardwareCodes = [byte[]]@(0x54,0x44,0x55,0x5C,0x58,0x5D,0x4C,0x45,0x4D,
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
$paletteCodes=[IO.File]::ReadAllBytes((Join-Path $gmxSource "GamePalette.bin"))
$levels3=@(0,36,73,109,146,182,219,255);$levels2=@(0,109,182,255)
$colors=New-Object 'System.Drawing.Color[]' 16
for($i=0;$i -lt 16;$i++){
    $ci=[Array]::IndexOf($hardwareCodes,$paletteCodes[$i]);$rgb=$cpcRgb[$ci]
    $ri=0;$gi=0;$bi=0
    for($n=1;$n -lt 8;$n++){if([Math]::Abs($rgb[0]-$levels3[$n]) -lt [Math]::Abs($rgb[0]-$levels3[$ri])){$ri=$n}}
    for($n=1;$n -lt 8;$n++){if([Math]::Abs($rgb[1]-$levels3[$n]) -lt [Math]::Abs($rgb[1]-$levels3[$gi])){$gi=$n}}
    for($n=1;$n -lt 4;$n++){if([Math]::Abs($rgb[2]-$levels2[$n]) -lt [Math]::Abs($rgb[2]-$levels2[$bi])){$bi=$n}}
    $colors[$i]=[Drawing.Color]::FromArgb($levels3[$ri],$levels3[$gi],$levels2[$bi])
}

$scale=4
$bmp=New-Object Drawing.Bitmap((320*$scale),(40*$scale))
for($y=0;$y -lt 32;$y++){
    $sourceBlock=$y % 8
    $sourceRowInBlock=[int][Math]::Floor($y/8)
    for($xb=0;$xb -lt 80;$xb++){
        $v=[int]$panelBytes[($sourceBlock*320)+($sourceRowInBlock*80)+$xb]
        $pair=Get-CpcMode0Pair $v
        for($p=0;$p -lt 2;$p++){
            $c=$colors[$pair[$p]]
            for($dx=0;$dx -lt 2;$dx++){
                for($dy=0;$dy -lt $scale;$dy++){
                    $bmp.SetPixel((($xb*4)+($p*2)+$dx)*$scale,(($y+8)*$scale)+$dy,$c)
                }
            }
        }
    }
}
$out="C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\build\assets\cpc_panel_blocks_preview.png"
$bmp.Save($out,[Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
