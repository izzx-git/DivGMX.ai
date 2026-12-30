param(
  [string]$Out = "EdgeGrinder.trd"
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$sample = Join-Path $root "..\External\Sample.TRD"
$img = [IO.File]::ReadAllBytes($sample)
if ($img.Length -ne 655360) { throw "Unexpected Sample.TRD size" }

function Set-System([byte[]]$buf, [int]$firstFreeSec, [int]$firstFreeTrk, [int]$files) {
  $sys = 8*256
  $buf[$sys + 225] = [byte]$firstFreeSec
  $buf[$sys + 226] = [byte]$firstFreeTrk
  $buf[$sys + 227] = 22
  $buf[$sys + 228] = [byte]$files
  $free = 2544 - ($firstFreeTrk*16 + $firstFreeSec)
  $buf[$sys + 229] = [byte]($free -band 0xFF)
  $buf[$sys + 230] = [byte](($free -shr 8) -band 0xFF)
  $buf[$sys + 231] = 16
  $title = [Text.Encoding]::ASCII.GetBytes("EDGEGRND")
  [Array]::Copy($title,0,$buf,$sys+245,8)
  $buf[$sys+244] = 32
}

function Add-File([byte[]]$buf, [ref]$fileIndex, [ref]$nextSec, [ref]$nextTrk, [string]$name, [string]$ext, [byte[]]$data, [int]$startAddr) {
  $dirOff = $fileIndex.Value * 16
  $n = [Text.Encoding]::ASCII.GetBytes($name.PadRight(8).Substring(0,8))
  [Array]::Copy($n,0,$buf,$dirOff,8)
  $buf[$dirOff+8] = [byte][char]$ext
  $lenBytes = $data.Length
  $buf[$dirOff+9] = [byte]($startAddr -band 0xFF)
  $buf[$dirOff+10] = [byte](($startAddr -shr 8) -band 0xFF)
  $buf[$dirOff+11] = [byte]($lenBytes -band 0xFF)
  $buf[$dirOff+12] = [byte](($lenBytes -shr 8) -band 0xFF)
  $sectors = [int][Math]::Ceiling($lenBytes / 256.0)
  if ($sectors -gt 255) { throw "File too large for one TRD entry" }
  $buf[$dirOff+13] = [byte]$sectors
  $buf[$dirOff+14] = [byte]$nextSec.Value
  $buf[$dirOff+15] = [byte]$nextTrk.Value
  $dst = ($nextTrk.Value * 16 + $nextSec.Value) * 256
  [Array]::Copy($data,0,$buf,$dst,$lenBytes)
  $fileIndex.Value++
  $total = $nextTrk.Value * 16 + $nextSec.Value + $sectors
  $nextTrk.Value = [int][Math]::Floor($total / 16)
  $nextSec.Value = $total % 16
}

$boot = New-Object System.Collections.Generic.List[byte]
function AddLine([int]$num, [byte[]]$body) {
  $boot.Add([byte](($num -shr 8) -band 0xFF))
  $boot.Add([byte]($num -band 0xFF))
  $len = $body.Length + 1
  $boot.Add([byte]($len -band 0xFF))
  $boot.Add([byte](($len -shr 8) -band 0xFF))
  $boot.AddRange([byte[]]$body)
  $boot.Add([byte]0x0D)
}
function AddNum([System.Collections.Generic.List[byte]]$line, [int]$value) {
  $s = $value.ToString()
  foreach ($ch in $s.ToCharArray()) { $line.Add([byte][char]$ch) }
  $line.Add(0x0E); $line.Add(0); $line.Add(0); $line.Add([byte]($value -band 0xFF)); $line.Add([byte](($value -shr 8) -band 0xFF)); $line.Add(0)
}

# 10 CLEAR 24575
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xFD); $line.Add([byte][char]' '); AddNum $line 24575
AddLine 10 $line.ToArray()
# 20 RANDOMIZE USR 15619:REM: LOAD "edge" CODE 24576
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xF9); $line.Add(0xC0); AddNum $line 15619
$line.Add([byte][char]':')
$line.Add(0xEA) # REM
$line.Add([byte][char]':')
$line.AddRange([Text.Encoding]::ASCII.GetBytes('LOAD "'))
$line.AddRange([Text.Encoding]::ASCII.GetBytes('edge'))
$line.AddRange([Text.Encoding]::ASCII.GetBytes('" CODE 24576'))
AddLine 20 $line.ToArray()
# 30 RANDOMIZE USR 24576
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xF9); $line.Add(0xC0); AddNum $line 24576
AddLine 30 $line.ToArray()
$bootBytes = $boot.ToArray()

$fileIndex = 0
$nextSec = 0
$nextTrk = 1

$loader = [IO.File]::ReadAllBytes((Join-Path $root 'build\loader_trd.bin'))
$s0=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets\splash_l2\splash_0.bin'))
$s1=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets\splash_l2\splash_1.bin'))
$s2=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets\splash_l2\splash_2.bin'))
$s3=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets\splash_l2\splash_3.bin'))
$s4=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets\splash_l2\splash_4.bin'))
$tables=[IO.File]::ReadAllBytes((Join-Path $root 'build\game_tables.bin'))
$uploads=[IO.File]::ReadAllBytes((Join-Path $root 'build\game_uploads.bin'))
$art=[IO.File]::ReadAllBytes((Join-Path $root 'build\game_art_stage.bin'))
$enemy1=[IO.File]::ReadAllBytes((Join-Path $root 'build\game_enemy_phase1.bin'))
$title=[IO.File]::ReadAllBytes((Join-Path $root 'build\title_bank7.bin'))
$main=[IO.File]::ReadAllBytes((Join-Path $root 'build\assets_demo_game.bin'))
$music=[IO.File]::ReadAllBytes((Join-Path $root 'build\music.bin'))

Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'boot' 'B' $bootBytes $bootBytes.Length
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'edge' 'C' $loader 24576
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'splash0' 'C' $s0 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'splash1' 'C' $s1 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'splash2' 'C' $s2 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'splash3' 'C' $s3 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'splash4' 'C' $s4 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'tables' 'C' $tables 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'uploads' 'C' $uploads 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'artstg' 'C' $art 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'enemy1' 'C' $enemy1 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'title7' 'C' $title 49152
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'main' 'C' $main 32768
Add-File $img ([ref]$fileIndex) ([ref]$nextSec) ([ref]$nextTrk) 'music' 'C' $music 25344

Set-System $img  $nextSec $nextTrk $fileIndex

$outPath = Join-Path $root $Out
[IO.File]::WriteAllBytes($outPath, $img)
Write-Host ("wrote " + $outPath + " files=" + $fileIndex + " next=" + $nextTrk + ":" + $nextSec)
