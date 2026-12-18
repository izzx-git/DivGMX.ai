$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	ld a,(ix+9)			; art index 0..15
	add a,a
	add a,a				; *4 (two 512-byte frames per ID)
	ld e,a
	ld a,(ix+14)			; animation phase 0/1
	add a,a				; *2
	add a,e
	add a,high ENEMY_ANIM_BASE
	ld h,a
	ld l,0
	call upload_frame
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	ret
"@
$new = @"
	ld a,(ix+9)			; art index 0..15
	add a,a				; *2 (512-byte frame stride in high byte)
	ld h,a
	ld a,(ix+14)			; animation phase 0/1
	or a
	jr z,.phase0
	ld a,h
	add a,#20			; phase 1 starts at #E000
	ld h,a
.phase0:
	ld a,h
	add a,high ENEMY_ANIM_BASE
	ld h,a
	ld l,0
	call upload_frame
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	ret
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
