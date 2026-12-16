# Builds l2spr.tap from l2spr.bin.
# Tape layout:
#   BASIC header + "10 CLEAR 32767 / 20 LOAD "" CODE / 30 RANDOMIZE USR 32768"
#   Code header + the assembled binary (loads at 0x8000)
param(
    [string]$Bin = "l2spr.bin",
    [string]$Tap = "l2spr.tap"
)

$binData = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin))
$out = New-Object System.Collections.Generic.List[byte]

function Add-Block([byte[]]$payload) {
    # payload starts with the flag byte (0x00 header, 0xFF data).
    $len = $payload.Length + 1          # payload + checksum
    $out.Add([byte]($len -band 0xFF))
    $out.Add([byte](($len -shr 8) -band 0xFF))
    $x = 0
    foreach ($b in $payload) {
        $out.Add($b)
        $x = $x -bxor $b
    }
    $out.Add([byte]$x)
}

function Add-Header([byte]$type, [string]$name, [int]$length, [int]$p1, [int]$p2) {
    $h = New-Object System.Collections.Generic.List[byte]
    $h.Add(0)
    $h.Add($type)
    $h.AddRange([System.Text.Encoding]::ASCII.GetBytes($name.PadRight(10).Substring(0, 10)))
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
    $len = $body.Length + 1
    $out.Add([byte]($len -band 0xFF))
    $out.Add([byte](($len -shr 8) -band 0xFF))
    $out.AddRange($body)
    $out.Add(0x0D)
}

# 10 CLEAR 32767
$l = New-Object System.Collections.Generic.List[byte]
$l.Add(0xFD); $l.Add(0x20); Add-Number $l 32767
Add-Line 10 $l.ToArray()

# 20 LOAD "" CODE
$l = New-Object System.Collections.Generic.List[byte]
$l.Add(0xEF); $l.Add(0x20); $l.Add(0x22); $l.Add(0x22); $l.Add(0x20); $l.Add(0xAF)
Add-Line 20 $l.ToArray()

# 30 RANDOMIZE USR 32768
$l = New-Object System.Collections.Generic.List[byte]
$l.Add(0xF9); $l.Add(0x20); $l.Add(0xC0); $l.Add(0x20); Add-Number $l 32768
Add-Line 30 $l.ToArray()

$progLen = $out.Count
$progData = $out.ToArray()
$out.Clear()

Add-Header 0 "LOADER" $progLen 10 $progLen
Add-Data $progData
Add-Header 3 "L2SPR" $binData.Length 0x8000 0x8000
Add-Data $binData

[System.IO.File]::WriteAllBytes((Join-Path $PSScriptRoot $Tap), $out.ToArray())
Write-Host ("wrote {0}: {1} bytes (code {2} bytes)" -f $Tap, $out.Count, $binData.Length)
