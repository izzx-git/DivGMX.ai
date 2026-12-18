$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	; Explosions were loaded by BASIC directly into bank 5 (#4000 fixed).
	; Enemy animation frames were loaded into bank 4 and are paged in only
	; during upload_enemy_frame. Nothing to copy here.
"@
$new = @"
	; Explosions were loaded by BASIC directly into bank 5 (#4000).
	; Enemy animation frames (2 phases) were loaded into bank 4 and are paged
	; in only during enemy uploads.
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
