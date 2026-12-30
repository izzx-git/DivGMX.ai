param(
    [string]$Bin = "assets_demo.bin",
    [string]$Tap = "assets_demo.tap",
    [string]$SplashStub = "",
    [string]$Splash0 = "",
    [string]$Splash1 = "",
    [string]$Splash2 = "",
    [string]$Splash3 = "",
    [string]$Splash4 = "",
    [int]$SplashAddr = 0xC000,
    [int]$SplashStubAddr = 0x8000,
    [int]$SplashStubPage = 18,
    [int]$SplashWaitAddr = 0x8100,
    [string]$Bin2 = "",
    [int]$Addr2 = 0xC000,
    [int]$Page2 = 17,
    [string]$Bin3 = "",
    [int]$Addr3 = 0xC000,
    [int]$Page3 = 19,
    [string]$Bin4 = "",
    [int]$Addr4 = 0xC000,
    [int]$Page4 = 21,
    [string]$Bin5 = "",
    [int]$Addr5 = 0x6000,
    [int]$Page5 = 21,
    [string]$Bin6 = "",
    [int]$Addr6 = 0xC000,
    [int]$Page6 = 23,
    [int]$MainAddr = 0x8000,
    [int]$MainPage = 16,
    [int]$FinalPage = 16,
    [int]$ClearTop = 24575
)

$binPath = Join-Path $PSScriptRoot $Bin
$tapPath = Join-Path $PSScriptRoot $Tap
$binData = [System.IO.File]::ReadAllBytes($binPath)
$splashStubData = $null
if ($SplashStub -ne "") { $splashStubData = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $SplashStub)) }
if ($null -ne $splashStubData) {
    $stubEnd = $SplashStubAddr + $splashStubData.Length
    if ($SplashWaitAddr -lt $SplashStubAddr -or $SplashWaitAddr -ge $stubEnd) { throw "Splash wait entry point is outside the loaded stub" }
}
$splash0Data = $null; if ($Splash0 -ne "") { $splash0Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Splash0)) }
$splash1Data = $null; if ($Splash1 -ne "") { $splash1Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Splash1)) }
$splash2Data = $null; if ($Splash2 -ne "") { $splash2Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Splash2)) }
$splash3Data = $null; if ($Splash3 -ne "") { $splash3Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Splash3)) }
$splash4Data = $null; if ($Splash4 -ne "") { $splash4Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Splash4)) }
$bin2Data = $null
if ($Bin2 -ne "") { $bin2Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin2)) }
$bin3Data = $null
if ($Bin3 -ne "") { $bin3Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin3)) }
$bin4Data = $null
if ($Bin4 -ne "") { $bin4Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin4)) }
$bin5Data = $null
if ($Bin5 -ne "") { $bin5Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin5)) }
$bin6Data = $null
if ($Bin6 -ne "") { $bin6Data = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $Bin6)) }
if ($ClearTop -lt 0 -or $ClearTop -gt 24575) { throw "CLEAR value must be in range 0..24575" }
function Assert-CodeBlock([byte[]]$data, [int]$address, [int]$pageValue) {
    if ($null -eq $data) { return }
    if ($address -lt 24576 -or $address -gt 65535) { throw "Additional CODE blocks must load at addresses >= 24576" }
    if (($address + $data.Length) -gt 65536) { throw "CODE block exceeds the 64K address space" }
    if ($pageValue -lt 16 -or $pageValue -gt 31 -or ($pageValue -band 32) -ne 0) {
        throw "BASIC paging values must select the 128K ROM (bit 4 set) without locking paging"
    }
}
if ($null -ne $splash0Data -and ($SplashAddr -lt 24576 -or ($SplashAddr + $splash0Data.Length) -gt 65536)) { throw "Splash chunk 0 load address is invalid" }
if ($null -ne $splash1Data -and ($SplashAddr -lt 24576 -or ($SplashAddr + $splash1Data.Length) -gt 65536)) { throw "Splash chunk 1 load address is invalid" }
if ($null -ne $splash2Data -and ($SplashAddr -lt 24576 -or ($SplashAddr + $splash2Data.Length) -gt 65536)) { throw "Splash chunk 2 load address is invalid" }
if ($null -ne $splash3Data -and ($SplashAddr -lt 24576 -or ($SplashAddr + $splash3Data.Length) -gt 65536)) { throw "Splash chunk 3 load address is invalid" }
if ($null -ne $splash4Data -and ($SplashAddr -lt 24576 -or ($SplashAddr + $splash4Data.Length) -gt 65536)) { throw "Splash chunk 4 load address is invalid" }
Assert-CodeBlock $bin2Data $Addr2 $Page2
Assert-CodeBlock $bin3Data $Addr3 $Page3
Assert-CodeBlock $bin4Data $Addr4 $Page4
Assert-CodeBlock $bin5Data $Addr5 $Page5
Assert-CodeBlock $bin6Data $Addr6 $Page6
if ($null -ne $splashStubData) {
    if ($SplashStubAddr -lt 24576 -or $SplashStubAddr -gt 65535) { throw "Splash stub address must be in range 24576..65535" }
    if (($SplashStubAddr + $splashStubData.Length) -gt 65536) { throw "Splash stub exceeds 64K address space" }
}
if ($MainAddr -lt 24576 -or $MainAddr -gt 65535) { throw "Main CODE address must be in range 24576..65535" }
if (($MainAddr + $binData.Length) -gt 65536) { throw "Main CODE block exceeds the 64K address space" }
if ($MainPage -lt 16 -or $MainPage -gt 31 -or ($MainPage -band 32) -ne 0) {
    throw "Main paging value must select the 128K ROM without locking paging"
}
if ($FinalPage -lt 16 -or $FinalPage -gt 31 -or ($FinalPage -band 32) -ne 0) {
    throw "Final paging value must select the 128K ROM without locking paging"
}
$mainEnd = $MainAddr + $binData.Length
$overwrittenBanks = New-Object 'System.Collections.Generic.HashSet[int]'
if ($MainAddr -lt 0x8000 -and $mainEnd -gt 0x4000) { [void]$overwrittenBanks.Add(5) }
if ($MainAddr -lt 0xC000 -and $mainEnd -gt 0x8000) { [void]$overwrittenBanks.Add(2) }
if ($MainAddr -ge 0xC000) {
    [void]$overwrittenBanks.Add($MainPage -band 7)
} elseif ($mainEnd -gt 0xC000) {
    [void]$overwrittenBanks.Add($FinalPage -band 7)
}
function Assert-StagingPage([byte[]]$data, [int]$pageValue) {
    if ($null -eq $data) { return }
    if ($overwrittenBanks.Contains($pageValue -band 7)) {
        throw "Staging RAM bank $($pageValue -band 7) is overwritten by the main CODE block; choose another page"
    }
}
Assert-StagingPage $bin2Data $Page2
Assert-StagingPage $bin3Data $Page3
Assert-StagingPage $bin4Data $Page4
Assert-StagingPage $bin5Data $Page5
Assert-StagingPage $bin6Data $Page6
$out = New-Object System.Collections.Generic.List[byte]
function Add-Block([byte[]]$payload) {
    $length = $payload.Length + 1
    $out.Add([byte]($length -band 0xFF)); $out.Add([byte](($length -shr 8) -band 0xFF))
    $checksum = 0; foreach ($b in $payload) { $out.Add($b); $checksum = $checksum -bxor $b }; $out.Add([byte]$checksum)
}
function Add-Header([byte]$type, [string]$name, [int]$length, [int]$p1, [int]$p2) {
    $h = New-Object System.Collections.Generic.List[byte]; $h.Add(0); $h.Add($type)
    $h.AddRange([System.Text.Encoding]::ASCII.GetBytes($name.PadRight(10).Substring(0,10)))
    $h.Add([byte]($length -band 0xFF)); $h.Add([byte](($length -shr 8) -band 0xFF))
    $h.Add([byte]($p1 -band 0xFF)); $h.Add([byte](($p1 -shr 8) -band 0xFF))
    $h.Add([byte]($p2 -band 0xFF)); $h.Add([byte](($p2 -shr 8) -band 0xFF)); Add-Block $h.ToArray()
}
function Add-Data([byte[]]$data) { $d = New-Object System.Collections.Generic.List[byte]; $d.Add(0xFF); $d.AddRange($data); Add-Block $d.ToArray() }
function Add-Number([System.Collections.Generic.List[byte]]$line, [int]$value) {
    foreach ($ch in "$value".ToCharArray()) { $line.Add([byte][char]$ch) }
    $line.Add(0x0E); $line.Add(0); $line.Add(0); $line.Add([byte]($value -band 0xFF)); $line.Add([byte](($value -shr 8) -band 0xFF)); $line.Add(0)
}
function Add-Line([int]$number, [byte[]]$body) {
    $out.Add([byte](($number -shr 8) -band 0xFF)); $out.Add([byte]($number -band 0xFF))
    $length = $body.Length + 1; $out.Add([byte]($length -band 0xFF)); $out.Add([byte](($length -shr 8) -band 0xFF))
    $out.AddRange($body); $out.Add(0x0D)
}
function Add-OutPage([int]$number, [int]$pageValue) {
    $line = New-Object System.Collections.Generic.List[byte]
    $line.Add(0xDF); $line.Add(0x20); Add-Number $line 32765
    $line.Add(0x2C); Add-Number $line $pageValue
    Add-Line $number $line.ToArray()
}
function Add-OutVal([int]$number, [int]$port, [int]$value) {
    $line = New-Object System.Collections.Generic.List[byte]
    $line.Add(0xDF); $line.Add(0x20); Add-Number $line $port
    $line.Add(0x2C); Add-Number $line $value
    Add-Line $number $line.ToArray()
}
function Add-LoadCode([int]$number, [int]$address) {
    $line = New-Object System.Collections.Generic.List[byte]
    $line.Add(0xEF); $line.Add(0x20); $line.Add(0x22); $line.Add(0x22)
    $line.Add(0x20); $line.Add(0xAF); $line.Add(0x20)
    Add-Number $line $address
    Add-Line $number $line.ToArray()
}
function Add-Usr([int]$number, [int]$address) {
    $line = New-Object System.Collections.Generic.List[byte]
    $line.Add(0xF9); $line.Add(0x20); $line.Add(0xC0); $line.Add(0x20)
    Add-Number $line $address
    Add-Line $number $line.ToArray()
}
$ln = 10
$line = New-Object System.Collections.Generic.List[byte]; $line.Add(0xFD); $line.Add(0x20); Add-Number $line $ClearTop; Add-Line $ln $line.ToArray(); $ln += 10
# All Layer-2 setup, palette and key-wait code lives in a tiny CODE block at
# #8000 (fixed bank 2). BASIC loads it there, then loads splash image chunks
# to #C000 while bank 0 is paged in. L2 capture snoops #C000 writes, so image
# bytes go to video RAM; bank 0 RAM is just scratch and is overwritten.
# IMPORTANT: do NOT page bank 2 at #C000 during splash loads, because bank 2 is
# also the fixed #8000-#BFFF window where this stub lives.
if ($null -ne $splashStubData) {
    Add-OutPage $ln 16; $ln += 10
    Add-LoadCode $ln $SplashStubAddr; $ln += 10
    Add-Usr $ln $SplashStubAddr; $ln += 10
}
# Page bits in #105B are 0,0x20,0x40,0x60,0x80 for capture pages 0..4.
if ($null -ne $splash0Data) { Add-OutVal $ln 4187 13;  $ln += 10; Add-LoadCode $ln $SplashAddr; $ln += 10 }
if ($null -ne $splash1Data) { Add-OutVal $ln 4187 45;  $ln += 10; Add-LoadCode $ln $SplashAddr; $ln += 10 }
if ($null -ne $splash2Data) { Add-OutVal $ln 4187 77;  $ln += 10; Add-LoadCode $ln $SplashAddr; $ln += 10 }
if ($null -ne $splash3Data) { Add-OutVal $ln 4187 109; $ln += 10; Add-LoadCode $ln $SplashAddr; $ln += 10 }
if ($null -ne $splash4Data) { Add-OutVal $ln 4187 141; $ln += 10; Add-LoadCode $ln $SplashAddr; $ln += 10 }
# splash_wait hides Layer-2 after the key press, so BASIC loads the game
# modules with only the ULA layer visible; startup re-enables Layer-2 at game start.
if ($null -ne $splashStubData) { Add-Usr $ln $SplashWaitAddr; $ln += 10 }
if ($null -ne $bin2Data) { Add-OutPage $ln $Page2; $ln += 10; Add-LoadCode $ln $Addr2; $ln += 10 }
if ($null -ne $bin3Data) { Add-OutPage $ln $Page3; $ln += 10; Add-LoadCode $ln $Addr3; $ln += 10 }
if ($null -ne $bin4Data) { Add-OutPage $ln $Page4; $ln += 10; Add-LoadCode $ln $Addr4; $ln += 10 }
if ($null -ne $bin5Data) {
    if ($null -eq $bin4Data -or $Page5 -ne $Page4) { Add-OutPage $ln $Page5; $ln += 10; Add-LoadCode $ln $Addr5; $ln += 10 }
    else { Add-LoadCode $ln $Addr5; $ln += 10 }
}
if ($null -ne $bin6Data) { Add-OutPage $ln $Page6; $ln += 10; Add-LoadCode $ln $Addr6; $ln += 10 }
Add-OutPage $ln $MainPage; $ln += 10
Add-LoadCode $ln $MainAddr; $ln += 10
Add-OutPage $ln $FinalPage; $ln += 10
Add-Usr $ln 32768; $ln += 10
$basicLength = $out.Count; $basicData = $out.ToArray(); $out.Clear()
Add-Header 0 "EDGEGFX" $basicLength 10 $basicLength; Add-Data $basicData
if ($null -ne $splashStubData) { Add-Header 3 "EDGEGFX" $splashStubData.Length $SplashStubAddr $SplashStubAddr; Add-Data $splashStubData }
# When loading splash directly into L2 capture, no CODE block for palette is needed.
if ($null -ne $splash0Data) { Add-Header 3 "EDGEGFX" $splash0Data.Length $SplashAddr $SplashAddr; Add-Data $splash0Data }
if ($null -ne $splash1Data) { Add-Header 3 "EDGEGFX" $splash1Data.Length $SplashAddr $SplashAddr; Add-Data $splash1Data }
if ($null -ne $splash2Data) { Add-Header 3 "EDGEGFX" $splash2Data.Length $SplashAddr $SplashAddr; Add-Data $splash2Data }
if ($null -ne $splash3Data) { Add-Header 3 "EDGEGFX" $splash3Data.Length $SplashAddr $SplashAddr; Add-Data $splash3Data }
if ($null -ne $splash4Data) { Add-Header 3 "EDGEGFX" $splash4Data.Length $SplashAddr $SplashAddr; Add-Data $splash4Data }
if ($null -ne $bin2Data) { Add-Header 3 "EDGEGFX" $bin2Data.Length $Addr2 $Addr2; Add-Data $bin2Data }
if ($null -ne $bin3Data) { Add-Header 3 "EDGEGFX" $bin3Data.Length $Addr3 $Addr3; Add-Data $bin3Data }
if ($null -ne $bin4Data) { Add-Header 3 "EDGEGFX" $bin4Data.Length $Addr4 $Addr4; Add-Data $bin4Data }
if ($null -ne $bin5Data) { Add-Header 3 "EDGEGFX" $bin5Data.Length $Addr5 $Addr5; Add-Data $bin5Data }
if ($null -ne $bin6Data) { Add-Header 3 "EDGEGFX" $bin6Data.Length $Addr6 $Addr6; Add-Data $bin6Data }
Add-Header 3 "EDGEGFX" $binData.Length $MainAddr $MainAddr; Add-Data $binData
[System.IO.File]::WriteAllBytes($tapPath, $out.ToArray())
Write-Host ("wrote $Tap $($out.Count) bytes (code $($binData.Length))")
