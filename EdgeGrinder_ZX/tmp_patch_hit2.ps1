$p='C:/Users/Admin/Documents/GitHub/DivGMX.ai/EdgeGrinder_ZX/Combat.asm'
$t=[IO.File]::ReadAllText($p)
$old="hit_test_ship:`r`n`tld a,(ship_x)`r`n`tsub 2`r`n`tld e,a`r`n`tld a,(ship_y)`r`n`tsub 10`r`n`tld d,a`r`n`tld bc,#0614`r`n`tcall overlap"
$new="hit_test_ship:`r`n`tld a,(ship_x)`r`n`tadd a,1`r`n`tld e,a`r`n`tld a,(ship_y)`r`n`tsub 8`r`n`tld d,a`r`n`tld bc,#0410`r`n`tcall overlap"
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
