$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	; Enemy animation frames now live in bank 4 and are paged in only during
	; the upload step. Copy explosion art to fixed bank 5 after BASIC exits.
	ld bc,#7FFD
	ld a,PAGE4_VALUE
	out (c),a
	ld hl,explosion_data
	ld de,#4000
	ld bc,5120
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
"@
$new = @"
	; BASIC staged art in bank 4 so its display/system variables stayed safe.
	; Copy explosions to fixed bank 5. Phase-0 enemy frames also go to bank 5;
	; phase-1 frames remain in bank 4 and are paged in only for uploads.
	ld bc,#7FFD
	ld a,PAGE4_VALUE
	out (c),a
	ld hl,#C000
	ld de,#4000
	ld bc,5120
	ldir
	ld hl,#C000+5120+8192		; phase-0 enemy frames after explosions+phase1
	ld de,#6000
	ld bc,8192
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
