$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	; Copy explosion art to fixed bank 5 after BASIC exits.
	; Enemy animation frames stay in bank 4 and are paged in only during uploads.
	ld bc,#7FFD
	ld a,PAGE5_VALUE
	out (c),a
	ld hl,explosion_data
	ld de,#C000
	ld bc,5120
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
"@
$new = @"
	; Explosions were loaded by BASIC directly into bank 5 (#4000 fixed).
	; Enemy animation frames were loaded into bank 4 and are paged in only
	; during upload_enemy_frame. Nothing to copy here.
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
