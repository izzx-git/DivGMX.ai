$p='C:/Users/Admin/Documents/GitHub/DivGMX.ai/EdgeGrinder_ZX/Combat.asm'
$t=[IO.File]::ReadAllText($p)
$start=$t.IndexOf("hit_test_ship:")
$end=$t.IndexOf("call overlap",$start)+("call overlap".Length)
$old=$t.Substring($start,$end-$start)
$new="hit_test_ship:`r`n`tld a,(ship_x)`r`n`tadd a,1`r`n`tld e,a`r`n`tld a,(ship_y)`r`n`tsub 8`r`n`tld d,a`r`n`tld bc,#0410`r`n`tcall overlap"
[IO.File]::WriteAllText($p,$t.Substring(0,$start)+$new+$t.Substring($end))
'ok'
