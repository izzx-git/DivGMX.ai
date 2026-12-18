# We'll do a targeted replacement using python for reliability
path = r'EdgeGrinder_ZX/AssetsDemo_Game.asm'
text = open(path, encoding='utf-8').read()
old = r'''move_player:
	xor a
	ld (slide_active),a
	ld a,(input_bits)
	bit 3,a				; up
	jr z,.no_up
	ld a,(player_y)
	cp 32				; rendered Y = logic Y - 10; top stays at row 20 or below
	jr c,.no_up
	sub 2
	ld (player_test_y),a
	sub 30				; local Layer-2 row of the candidate top edge
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.up_clear
	ld a,1
	ld (slide_active),a
	ld a,(player_test_y)
	sub 20				; candidate player's vertical midpoint
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_up
	ld a,(shield)
	or a
	jr nz,.no_up			; remain invulnerable, but don't penetrate
	call player_died
	ret
.up_clear:
	ld a,(player_y)
	sub 2
	ld (player_y),a
.no_up:
	ld a,(input_bits)
	ld b,a
	bit 2,b				; down
	jr z,.no_down
	ld a,(player_y)
	cp 168				; rendered art bottom stays within the playfield
	jr nc,.no_down
	add a,2
	ld (player_test_y),a
	sub 10				; local Layer-2 row of the candidate bottom edge
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.down_clear
	ld a,1
	ld (slide_active),a
	ld a,(player_test_y)
	sub 20
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_down
	ld a,(shield)
	or a
	jr nz,.no_down
	call player_died
	ret
.down_clear:
	ld a,(player_y)
	add a,2
	ld (player_y),a
.no_down:
	ld a,(input_bits)
	ld b,a
	bit 1,b				; left
	jr z,.no_left
	ld hl,(player_x)
	ld a,l
	or h
	jr z,.no_left			; already at the left edge
	dec hl
	ld (player_test_x),hl
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	jr nc,.left_clear
	ld a,1
	ld (slide_active),a
	ld a,(player_y)
	sub 20
	ld c,a
	ld hl,(player_test_x)
	call terrain_test_yedge
	jr nc,.no_left
	ld a,(shield)
	or a
	jr nz,.no_left
	call player_died
	ret
.left_clear:
	ld hl,(player_x)
	dec hl
	ld (player_x),hl
.no_left:
	ld a,(input_bits)
	ld b,a
	bit 0,b				; right
	jr z,.no_right
	ld hl,(player_x)
	ld a,h
	or a
	jr z,.x_ok			; below 256, always allowed
	ld a,l
	cp 40				; stop at 296 = #128
	jr nc,.no_right
.x_ok:
	inc hl
	ld (player_test_x),hl
	ld de,23
	add hl,de			; candidate rightmost sprite pixel
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	jr nc,.right_clear
	ld a,1
	ld (slide_active),a
	ld a,(player_y)
	sub 20
	ld c,a
	ld hl,(player_test_x)
	call terrain_test_yedge
	jr nc,.no_right
	ld a,(shield)
	or a
	jr nz,.no_right
	call player_died
	ret
.right_clear:
	ld hl,(player_x)
	inc hl
	ld (player_x),hl
.no_right:
	ret'''
new = r'''move_player:
	xor a
	ld (slide_active),a
	ld a,(input_bits)
	bit 3,a				; up
	jr z,.no_up
	ld a,(player_y)
	cp 32				; rendered Y = logic Y - 10; top stays at row 20 or below
	jr c,.no_up
	sub 2
	ld (player_test_y),a
	sub 30				; local Layer-2 row of the candidate top edge
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.up_move
	ld a,1
	ld (slide_active),a
.up_move:
	ld a,(player_y)
	sub 2
	ld (player_y),a
	ld a,(player_y)
	sub 20				; player's vertical midpoint after move
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_up
	ld a,(shield)
	or a
	jr nz,.no_up
	call player_died
	ret
.no_up:
	ld a,(input_bits)
	ld b,a
	bit 2,b				; down
	jr z,.no_down
	ld a,(player_y)
	cp 168				; rendered art bottom stays within the playfield
	jr nc,.no_down
	add a,2
	ld (player_test_y),a
	sub 10				; local Layer-2 row of the candidate bottom edge
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.down_move
	ld a,1
	ld (slide_active),a
.down_move:
	ld a,(player_y)
	add a,2
	ld (player_y),a
	ld a,(player_y)
	sub 20
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_down
	ld a,(shield)
	or a
	jr nz,.no_down
	call player_died
	ret
.no_down:
	ld a,(input_bits)
	ld b,a
	bit 1,b				; left
	jr z,.no_left
	ld hl,(player_x)
	ld a,l
	or h
	jr z,.no_left			; already at the left edge
	dec hl
	ld (player_test_x),hl
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	jr nc,.left_move
	ld a,1
	ld (slide_active),a
.left_move:
	ld hl,(player_x)
	dec hl
	ld (player_x),hl
	ld a,(player_y)
	sub 20
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_left
	ld a,(shield)
	or a
	jr nz,.no_left
	call player_died
	ret
.no_left:
	ld a,(input_bits)
	ld b,a
	bit 0,b				; right
	jr z,.no_right
	ld hl,(player_x)
	ld a,h
	or a
	jr z,.x_ok			; below 256, always allowed
	ld a,l
	cp 40				; stop at 296 = #128
	jr nc,.no_right
.x_ok:
	ld hl,(player_x)
	inc hl
	ld (player_test_x),hl
	ld de,23
	add hl,de			; candidate rightmost sprite pixel
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	jr nc,.right_move
	ld a,1
	ld (slide_active),a
.right_move:
	ld hl,(player_x)
	inc hl
	ld (player_x),hl
	ld a,(player_y)
	sub 20
	ld c,a
	ld hl,(player_x)
	call terrain_test_yedge
	jr nc,.no_right
	ld a,(shield)
	or a
	jr nz,.no_right
	call player_died
	ret
.no_right:
	ret'''
assert old in text, 'not found'
open(path, 'w', encoding='utf-8', newline='\n').write(text.replace(old, new))
print('ok')
