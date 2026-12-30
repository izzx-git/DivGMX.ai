$p='AssetsDemo_Game.asm'; $t=[IO.File]::ReadAllText($p)
$old=@"
game_tick_25:
	ld a,(game_div)
	xor 1
	ld (game_div),a
	jp nz,enemy_upload_step
	call move_enemies
	call combat_tick
"@
$new=@"
game_tick_25:
	call move_enemies
	call combat_tick
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
