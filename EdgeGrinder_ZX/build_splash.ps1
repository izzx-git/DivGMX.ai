$ErrorActionPreference="Stop"
# Raw Amstrad CPC Mode-0 loading screen (8 interleaved blocks x 2048 bytes,
# 200 raster lines x 80 bytes), depacked to &C000 by Loader128k.asm and
# converted by ConvertEG in ConvertGFX/_ConvertEG.bat.
$src="C:/Users/Admin/Documents/GitHub/DivGMX.ai/External/EdgeGrinder/EGGMX/ConvertGFX/LOADSCR.bin"
$palPath="C:/Users/Admin/Documents/GitHub/DivGMX.ai/External/EdgeGrinder/EGGMX/ConvertGFX/LoaderPalette.bin"
$dst="C:/Users/Admin/Documents/GitHub/DivGMX.ai/EdgeGrinder_ZX/build/assets/splash_l2"
New-Item -ItemType Directory -Force -Path $dst | Out-Null
$srcB=[IO.File]::ReadAllBytes($src)
if ($srcB.Length -ne 16384) { throw "Expected 16384-byte CPC screen, found $($srcB.Length)" }
# LoaderPalette.bin is the pen 0..15 order of Loader128k.asm .LoadScrCols
# (SetColours assigns A=15..0 from .LoadScrCols, so pen 0..15 is its reverse).
# Values are CPC *firmware* colour numbers 0..26, not GA hardware codes.
$pens=[IO.File]::ReadAllBytes($palPath)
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
function Get-Nearest([int]$target,[int[]]$levels){
    $best=0; $bd=[int]::MaxValue
    for($i=0;$i -lt $levels.Length;$i++){ $d=[Math]::Abs($target-$levels[$i]); if($d -lt $bd){$best=$i;$bd=$d} }
    return $best
}
$rgbLevels=[int[]]@(0,36,73,109,146,182,219,255)
$blueLevels=[int[]]@(0,109,182,255)
$zxPal=New-Object byte[] 16
for($i=0;$i -lt 16;$i++){
    $rgb=$cpcRgb[[int]$pens[$i]]
    $r=Get-Nearest $rgb[0] $rgbLevels
    $g=Get-Nearest $rgb[1] $rgbLevels
    $b=Get-Nearest $rgb[2] $blueLevels
    $zxPal[$i]=[byte](($r -shl 5) -bor ($g -shl 2) -bor $b)
}
$w=320;$h=240
$out=New-Object byte[] ($w*$h)
for($i=0;$i -lt $out.Length;$i++){ $out[$i]=0 }
for($y=0;$y -lt 200;$y++){
  # CPC screen RAM interleaves scanlines modulo 8:
  # raster row y lives at (y mod 8)*2048 + floor(y/8)*80.
  $rowOff=(($y % 8) * 2048) + ([int][Math]::Floor($y / 8) * 80)
  for($bx=0;$bx -lt 80;$bx++){
    $b=[int]$srcB[$rowOff+$bx]
    # CPC Mode 0 stores two 4-bit pen indices per byte (same as ConvertEG):
    #   left  = bit7*1 + bit3*2 + bit5*4 + bit1*8  (ConvertEG "paper")
    #   right = bit6*1 + bit2*2 + bit4*4 + bit0*8  (ConvertEG "ink")
    $left = ((($b -shr 7) -band 1) -shl 0) -bor ((($b -shr 3) -band 1) -shl 1) -bor ((($b -shr 5) -band 1) -shl 2) -bor ((($b -shr 1) -band 1) -shl 3)
    $right= ((($b -shr 6) -band 1) -shl 0) -bor ((($b -shr 2) -band 1) -shl 1) -bor ((($b -shr 4) -band 1) -shl 2) -bor (($b -band 1) -shl 3)
    $x=$bx*4; $yy=$y+20
    $lc=$zxPal[$left]; $rc=$zxPal[$right]
    $out[$yy*$w+$x]=$lc;   $out[$yy*$w+$x+1]=$lc
    $out[$yy*$w+$x+2]=$rc; $out[$yy*$w+$x+3]=$rc
  }
}
[IO.File]::WriteAllBytes((Join-Path $dst "splash_320x240.bin"),$out)
# Chunks 16K each (320x240 8bpp = 76800 bytes -> 5 L2 pages).
for($i=0;$i -lt 5;$i++){ $len=16384; if($i -eq 4){$len=76800-16384*4}; $chunk=New-Object byte[] $len; [Array]::Copy($out,$i*16384,$chunk,0,$len); [IO.File]::WriteAllBytes((Join-Path $dst ("splash_{0}.bin" -f $i)),$chunk); "chunk $i $len" }
# Palette file (16 bytes RRRGGGBB).
[IO.File]::WriteAllBytes((Join-Path $dst "splash_palette.bin"),$zxPal)
"pal="+(($zxPal|%{'{0:X2}' -f $_}) -join ' ')
