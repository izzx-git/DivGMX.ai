$p='AssetsDemo_Game.asm'; $t=[IO.File]::ReadAllText($p)
$old=@"
	; Temporary invulnerability: blink player, allow movement, no collisions.
	call move_player
	ld a,(shield)
	and 2
	jr z,.shield_hidden
	call sync_player_art
	ld a,(player_frame)
	ld b,#04
	jp set_frame_sprites
.shield_hidden:
	ld a,(player_frame)
	ld b,0
	jp set_frame_sprites
"@
$new=@"
	; Temporary invulnerability: blink player, allow movement, no collisions.
	call move_player
	ld a,(anim_cnt)
	inc a
	cp 4
	jr c,.shield_anim_store
	xor a
.shield_anim_store:
	ld (anim_cnt),a
	jr nz,.shield_same_frame
	ld a,(player_frame)
	inc a
	cp 7
	jr c,.shield_frame_store
	xor a
.shield_frame_store:
	ld (player_frame),a
.shield_same_frame:
	call sync_player_art
	ld a,(shield)
	and 2
	jr z,.shield_hidden
	ld a,(player_frame)
	ld b,#04
	jp set_frame_sprites
.shield_hidden:
	ld a,(player_frame)
	ld b,0
	jp set_frame_sprites
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
