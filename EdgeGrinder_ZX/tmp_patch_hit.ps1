$p='C:/Users/Admin/Documents/GitHub/DivGMX.ai/EdgeGrinder_ZX/Combat.asm'
$t=[IO.File]::ReadAllText($p)
$old=@"
hit_test_ship:
	ld a,(ship_x)
	sub 2
	ld e,a
	ld a,(ship_y)
	sub 10
	ld d,a
	ld bc,#0614
	call overlap
"@
$new=@"
hit_test_ship:
	ld a,(ship_x)
	add a,1
	ld e,a
	ld a,(ship_y)
	sub 8
	ld d,a
	ld bc,#0410
	call overlap
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
