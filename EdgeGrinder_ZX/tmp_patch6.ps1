$p='SplashStub.asm'; $t=[IO.File]::ReadAllText($p)
$old=@"
set_l2_page:
	; page = offset >> 14 (0..4)
	ld a,(offset+1)
	rlca
	rlca
	and #03
	ld b,a
	ld a,(offset+1)
	bit 6,a
	jr z,.no4
	set 2,b
.no4:
	; b = page 0..4
	ld a,#0C
	sla b
	jr z,.got
.pg:
	add a,#20
	djnz .pg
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
"@
$new=@"
set_l2_page:
	; page = offset >> 14 (0..4)
	ld a,(offset+1)
	rlca
	rlca
	and #03
	ld b,a
	ld a,(offset+1)
	bit 6,a
	jr z,.no4
	ld b,4
.no4:
	; b = page 0..4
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
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
