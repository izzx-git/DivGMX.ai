$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	; Explosions were loaded by BASIC directly into bank 5 (#4000).
	; Enemy animation frames (2 phases) were loaded into bank 4 and are paged
	; in only during enemy uploads.
"@
$new = @"
	; BASIC staged art in bank 4 so its display/system variables stayed safe.
	; Copy explosions and enemy phase 0 into fixed bank 5 after BASIC exits.
	ld bc,#7FFD
	ld a,PAGE4_VALUE
	out (c),a
	ld hl,#C000
	ld de,#4000
	ld bc,5120+8192
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a

	; Enemy phase 1 remains in bank 6 and is paged in only during uploads.
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
