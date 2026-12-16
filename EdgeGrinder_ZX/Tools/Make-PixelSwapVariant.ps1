$ErrorActionPreference = "Stop"
$assetDir = Join-Path $PSScriptRoot "..\build\assets"
$assetDir = [System.IO.Path]::GetFullPath($assetDir)
$src = [System.IO.File]::ReadAllBytes((Join-Path $assetDir "playfield_160x160_cpc4bpp.bin"))
$dst = New-Object byte[] $src.Length
for ($i = 0; $i -lt $src.Length; $i++) {
    $v = [int]$src[$i]
    $dst[$i] = [byte]((($v -band 0x0F) -shl 4) -bor (($v -shr 4) -band 0x0F))
}
[System.IO.File]::WriteAllBytes((Join-Path $assetDir "playfield_160x160_pair_swap.bin"), $dst)
Write-Host "Wrote pair-swapped CPC pixel stream ($($dst.Length) bytes)"
