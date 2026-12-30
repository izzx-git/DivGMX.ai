$p='AssetsDemo_Game.asm'; $t=[IO.File]::ReadAllText($p)
$old=@"
tick_50:
	call stream_step
	ld hl,(ring_x)
	dec hl
	call draw_stars
	call read_input
	call player_tick
	call commit_sprites
	call update_panel
	jp game_tick_25
"@
$new=@"
tick_50:
	ld a,(game_div)
	xor 1
	ld (game_div),a
	ret nz
	call stream_step
	ld hl,(ring_x)
	dec hl
	call draw_stars
	call read_input
	call player_tick
	call commit_sprites
	call update_panel
	jp game_tick_25
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
