$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
.loop:
	bit 7,(ix+0)
	jr nz,.next
	ld (ix+15),0
	ld a,(ix+13)
	or a
	jr z,.moving
	cp 20
	jr nc,.remove
	srl a
	ld (ix+14),a
	inc (ix+13)
	jr .next_move
"@
$new = @"
.loop:
	bit 7,(ix+0)
	jp nz,.next
	ld (ix+15),0
	ld a,(ix+13)
	or a
	jr z,.moving
	cp 20
	jr nc,.remove
	srl a
	ld (ix+14),a
	inc (ix+13)
	jr .next_move
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
