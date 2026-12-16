param(
    [string]$Bin = "assets_demo.bin",
    [string]$Tap = "assets_demo.tap",
    [string]$Bin2 = "",
    [int]$Addr2 = 0x6000
)

$binPath = Join-Path $PSScriptRoot $Bin
$tapPath = Join-Path $PSScriptRoot $Tap
$binData = [System.IO.File]::ReadAllBytes($binPath)
$bin2Data = $null
if ($Bin2 -ne "") {
    $bin2Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin2))
}
$out = New-Object System.Collections.Generic.List[byte]

function Add-Block([byte[]]$payload) {
    $length = $payload.Length + 1
    $out.Add([byte]($length -band 0xFF))
    $out.Add([byte](($length -shr 8) -band 0xFF))
    $checksum = 0
    foreach ($b in $payload) {
        $out.Add($b)
        $checksum = $checksum -bxor $b
    }
    $out.Add([byte]$checksum)
}

function Add-Header([byte]$type, [string]$name, [int]$length, [int]$p1, [int]$p2) {
    $h = New-Object System.Collections.Generic.List[byte]
    $h.Add(0)
    $h.Add($type)
    $h.AddRange([System.Text.Encoding]::ASCII.GetBytes($name.PadRight(10).Substring(0,10)))
    $h.Add([byte]($length -band 0xFF))
    $h.Add([byte](($length -shr 8) -band 0xFF))
    $h.Add([byte]($p1 -band 0xFF))
    $h.Add([byte](($p1 -shr 8) -band 0xFF))
    $h.Add([byte]($p2 -band 0xFF))
    $h.Add([byte](($p2 -shr 8) -band 0xFF))
    Add-Block $h.ToArray()
}

function Add-Data([byte[]]$data) {
    $d = New-Object System.Collections.Generic.List[byte]
    $d.Add(0xFF)
    $d.AddRange($data)
    Add-Block $d.ToArray()
}

function Add-Number([System.Collections.Generic.List[byte]]$line, [int]$value) {
    foreach ($ch in "$value".ToCharArray()) { $line.Add([byte][char]$ch) }
    # Spectrum BASIC numeric marker: 0E, 00, 00, low, high, 00.
    $line.Add(0x0E)
    $line.Add(0)
    $line.Add(0)
    $line.Add([byte]($value -band 0xFF))
    $line.Add([byte](($value -shr 8) -band 0xFF))
    $line.Add(0)
}

function Add-Line([int]$number, [byte[]]$body) {
    $out.Add([byte](($number -shr 8) -band 0xFF))
    $out.Add([byte]($number -band 0xFF))
    $length = $body.Length + 1
    $out.Add([byte]($length -band 0xFF))
    $out.Add([byte](($length -shr 8) -band 0xFF))
    $out.AddRange($body)
    $out.Add(0x0D)
}

# 10 CLEAR 32767 (or 24575 when a second block lives at #6000)
$clearTop = 32767
if ($null -ne $bin2Data) { $clearTop = 24575 }
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xFD); $line.Add(0x20); Add-Number $line $clearTop
Add-Line 10 $line.ToArray()

# 20 LOAD "" CODE
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xEF); $line.Add(0x20); $line.Add(0x22); $line.Add(0x22); $line.Add(0x20); $line.Add(0xAF)
Add-Line 20 $line.ToArray()

# 25 LOAD "" CODE (page-5 data block, when present)
if ($null -ne $bin2Data) {
    $line = New-Object System.Collections.Generic.List[byte]
    $line.Add(0xEF); $line.Add(0x20); $line.Add(0x22); $line.Add(0x22); $line.Add(0x20); $line.Add(0xAF)
    Add-Line 25 $line.ToArray()
}

# 30 RANDOMIZE USR 32768
$line = New-Object System.Collections.Generic.List[byte]
$line.Add(0xF9); $line.Add(0x20); $line.Add(0xC0); $line.Add(0x20); Add-Number $line 32768
Add-Line 30 $line.ToArray()

$basicLength = $out.Count
$basicData = $out.ToArray()
$out.Clear()
Add-Header 0 "EDGEGFX" $basicLength 10 $basicLength
Add-Data $basicData
Add-Header 3 "EDGEGFX" $binData.Length 0x8000 0x8000
Add-Data $binData
if ($null -ne $bin2Data) {
    Add-Header 3 "EDGEGFX" $bin2Data.Length $Addr2 $Addr2
    Add-Data $bin2Data
}
[System.IO.File]::WriteAllBytes($tapPath, $out.ToArray())
Write-Host ("wrote {0}: {1} bytes (code {2} bytes{3})" -f $Tap, $out.Count, $binData.Length, $(if ($null -ne $bin2Data) { ", data $($bin2Data.Length) bytes at $('{0:X4}' -f $Addr2)" } else { "" }))
