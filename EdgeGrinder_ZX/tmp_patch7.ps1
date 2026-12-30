$p='SplashStub.asm'; $t=[IO.File]::ReadAllText($p)
# fix set_l2_page by replacing the whole routine
$pattern = '(?s)set_l2_page:.*?ret\r?\n\r?\nwait_key:'
$replacement = @"
set_l2_page:
	; page = offset >> 14 (0..4)
	ld a,(dst_off+1)
	rlca
	rlca
	and #03
	ld b,a
	ld a,(dst_off+1)
	bit 6,a
	jr z,.no4
	ld b,4
.no4:
	ld a,#0C
	inc b
.pg:
	dec b
	jr z,.got
	add a,#20
	jr .pg
.got:
	ld bc,#105B
	out (c),a
	ld a,#01
	ld bc,#135B
	out (c),a
	ld bc,#7FFD
	ld a,PAGE0
	out (c),a
	ret

wait_key:
"@
if($t -notmatch $pattern){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,[regex]::Replace($t,$pattern,$replacement)); 'ok'
