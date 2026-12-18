$path='EdgeGrinder_ZX/AssetsDemo_Game.asm'
$text=[System.IO.File]::ReadAllText($path)
$old = @"
player_tick:
	ld a,(shield)
	bit 7,a
	ret nz
	call move_player
	; If the map scrolled into the player's centre while invulnerable, hit
	; again as soon as the shield expires.
	ld a,(shield)
	or a
	jr nz,.background_safe
	ld hl,(player_x)
	ld a,(player_y)
	sub 20				; middle row in the local Layer-2 playfield
	ld c,a
	call terrain_test_yedge
	jr nc,.background_safe
	call player_died
	ld a,(shield)
	bit 7,a
	ret nz
.background_safe:
"@
$new = @"
player_tick:
	ld a,(shield)
	bit 7,a
	ret nz
	call move_player
	ld a,(slide_active)
	or a
	jr z,.no_slide_score
	ld a,(shield)
	or a
	jr nz,.no_slide_score
	ld hl,score
	ld a,1
	call add_score
.no_slide_score:
	; If the map scrolled into the player's centre while invulnerable, hit
	; again as soon as the shield expires.
	ld a,(shield)
	or a
	jr nz,.background_safe
	ld hl,(player_x)
	ld a,(player_y)
	sub 20				; middle row in the local Layer-2 playfield
	ld c,a
	call terrain_test_yedge
	jr nc,.background_safe
	call player_died
	ld a,(shield)
	bit 7,a
	ret nz
.background_safe:
"@
if(-not $text.Contains($old)){Write-Error 'NOT FOUND'; exit 1}
[System.IO.File]::WriteAllText($path,$text.Replace($old,$new))
'ok'
