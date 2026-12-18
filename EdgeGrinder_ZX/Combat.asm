; CPC StarsLow offsets converted to (ZX X / 2, raster Y). Each star has
; a 160-byte circular history of the terrain under its scanline.
stars:
	macro star addr
	db ((addr*2-400) % 80)*2, ((addr*2-400)/80)*8
	endm
	star #10F
	star #1A3
	star #24D
	star #2D9
	star #375
	star #144
	star #1EE
	star #2A1
	star #336
	star #3DC

sample_stars:
	ld hl,(ring_x)
	bit 0,l
	ret nz
	srl h
	rr l
	ld de,#5400
	add hl,de
	ex de,hl
	ld ix,stars
	ld b,10
.loop:
	ld hl,(cur_buf)
	ld a,(ix+1)
	add a,l
	ld l,a
	jr nc,.same
	inc h
.same:
	ld a,(hl)
	ld (de),a
	ld hl,160
	add hl,de
	ex de,hl
	inc ix
	inc ix
	djnz .loop
	ret

; HL = scroll of the next display screen, even, including 320 at wrap.
; Each star uses its own sprite slot 54..63. When terrain under a star is
; non-zero the star is hidden (terrain covers it).
draw_stars:
	srl h
	rr l
	ld d,l
	ld a,(star_phase)
	inc a
	ld (star_phase),a
	ld ix,stars
	ld iy,#5400
	ld c,54			; sprite slot 54..63
	ld b,10
.loop:
	push bc
	ld a,(ix+0)
	add a,d
	jr c,.reduce
	cp 160
	jr c,.index
.reduce:
	sub 160
.index:
	ld l,a
	ld h,0
	push iy
	pop bc
	add hl,bc
	ld a,(hl)
	pop bc			; B=count, C=slot
	ld e,c
	ld hl,0
	or a
	jr nz,.place		; terrain covers star
	ld l,(ix+0)
	add hl,hl
	set 2,h			; visible
.place:
	ld a,(ix+1)
	add a,20			; center original CPC 200-row star coordinates
	push bc
	call put_sprite
	pop bc
	push de
	ld de,160
	add iy,de
	pop de
	inc ix
	inc ix
	inc c
	djnz .loop
	ret
; E = sprite, L = X low, H = ATTR including X high, A = Y.
put_sprite:
	ld bc,#215B
	out (c),e
	inc b
	out (c),l
	inc b
	out (c),a
	inc b
	out (c),h
	ret

; Keep short presses between game ticks, but require release to shoot again.
latch_fire:
	ld a,(input_bits)
	and 16
	ld hl,held
	cp (hl)
	ret z
	ld (hl),a
	or a
	ret z
	ld (pressed),a
	ret

combat_tick:
	ld hl,(player_x)
	ld a,l
	and 3
	ld (fine_x),a
	srl h
	rr l
	srl l
	ld a,l
	add a,16
	ld (ship_x),a
	ld a,(player_y)
	ld (ship_y),a
	ld a,(pressed)
	ld b,a
	xor a
	ld (pressed),a
	ld hl,shield
	bit 7,(hl)
	jr nz,.over
	ld a,(hl)
	or a
	jr z,.shot
	dec (hl)
.shot:
	ld a,(bullet_x)
	bit 7,a
	jr z,.advance
	bit 4,b
	jr z,.player
	ld a,(ship_y)
	add a,2
	ld (bullet_y),a
	ld a,(fine_x)
	ld (bullet_fine),a
	ld a,(ship_x)
	ld (bullet_x),a
	jr .first
.advance:
	call advance_shot
.first:
	call hit_test_shot
	call advance_shot
	call hit_test_shot
.player:
	ld a,(shield)
	or a
	call z,hit_test_ship
	jp process_wave
.over:
	dec (hl)
	ld a,(hl)
	cp 128
	ret nz
	; Temporary test restart: restore lives only; leave score, wave and map intact.
	xor a
	ld (hl),a
	ld a,3
	ld (lives),a
	ld a,1
	ld (panel_lives_dirty),a
	ret

advance_shot:
	ld a,(bullet_x)
	bit 7,a
	ret nz
	add a,6
	cp 94
	jr c,save_shot
remove_shot:
	xor a
	ld (bullet_y),a
	ld a,192
save_shot:
	ld (bullet_x),a
	ret

draw_laser:
	ld e,52
	ld a,(bullet_x)
	bit 7,a
	jr nz,.hide
	sub 16
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	ld a,(bullet_fine)
	or l
	ld l,a
	set 2,h
	ld a,(bullet_y)
	sub SPRITE_Y_OFFSET
	call put_sprite
	inc e
	ld bc,16
	add hl,bc
	jp put_sprite
.hide:
	ld hl,0
	xor a
	call put_sprite
	inc e
	jp put_sprite

; EG_Collision5: compare in CPC byte columns and raster rows. Adding the
; overlap before the unsigned comparison also handles Y near the top edge.
hit_test_shot:
	ld a,(bullet_x)
	bit 7,a
	ret nz
	sub 5
	ld e,a
	ld a,(bullet_y)
	ld d,a
	ld bc,#0B24
	call overlap
	ret nc
	call remove_shot
	dec (ix+7)
	jr z,.destroy
	ld (ix+15),1
	ld hl,score		; chipping score +40 goes in the low base-100 byte
	ld a,40
	jr add_score
.destroy:
	ld a,66
	call explode
	ld hl,score+1
	ld a,4
add_score:
	add a,(hl)
	cp 100
	jr c,.store
	sub 100
	ld (hl),a
	ld a,1
	ld (panel_score_dirty),a
	ld a,l
	cp low (score+2)
	ret z
	inc hl
	ld a,1
	jr add_score
.store:
	ld (hl),a
	ld a,1
	ld (panel_score_dirty),a
	ret

; Input rectangle: E/D = left/top, B/C = width/height.
; Enemy CPC art is 6 byte-columns x 21 raster rows. Test both complete
; rectangles; checking only the enemy origin missed hits on its left/top edge.
overlap:
	ld a,e
	add a,b
	ld (overlap_right),a
	ld a,d
	add a,c
	ld (overlap_bottom),a
	ld ix,enemy_slots+80
	ld l,6
.loop:
	ld a,(ix+13)
	or a
	jr nz,.next
	ld a,(ix+10)
	cp 4
	jr nz,.next
	ld a,(ix+0)
	ld b,a
	ld a,(overlap_right)
	cp b
	jr c,.next
	jr z,.next			; query right <= enemy left
	ld a,b
	add a,6
	cp e
	jr c,.next
	jr z,.next			; enemy right <= query left
	ld a,(ix+1)
	ld c,a
	ld a,(overlap_bottom)
	cp c
	jr c,.next
	jr z,.next			; query bottom <= enemy top
	ld a,c
	add a,21
	cp d
	jr c,.next
	jr z,.next			; enemy bottom <= query top
	scf
	ret
.next:
	push de
	ld de,-16
	add ix,de
	pop de
	dec l
	jr nz,.loop
	or a
	ret

hit_test_ship:
	ld a,(ship_x)
	sub 4
	ld e,a
	ld a,(ship_y)
	sub 16
	ld d,a
	ld bc,#0921
	call overlap
	ret nc
	jp player_died

; Shared CPC-style player loss path, called by enemy and terrain collisions.
player_died:
	; Refresh CPC-space ship coordinates after a player movement step.
	ld hl,(player_x)
	ld a,l
	and 3
	ld (fine_x),a
	srl h
	rr l
	srl l
	ld a,l
	add a,16
	ld (ship_x),a
	ld a,(player_y)
	ld (ship_y),a
	xor a
	ld (slide_active),a
	ld hl,lives
	dec (hl)
	ld a,1
	ld (panel_lives_dirty),a
	ld a,50
	jr nz,.alive
	call remove_shot
	ld a,(player_frame)
	ld b,0
	call set_frame_sprites
	ld a,228
.alive:
	ld (shield),a
	ld ix,enemy_slots
	ld hl,directions
	ld b,6
.loop:
	ld a,(ship_x)
	ld (ix+0),a
	ld a,(ship_y)
	ld (ix+1),a
	ld a,(hl)
	call explode
	inc hl
	ld de,16
	add ix,de
	djnz .loop
	ret

directions:	db 64,32,35,100,130,129
explode:
	ld (ix+2),a
	ld (ix+3),a
	ld (ix+13),1
	ld (ix+14),0
	ld (ix+15),0
	ld (ix+9),255
	ld (ix+10),5
	ret

; One full explosion upload per interrupt at most. Rotate the cursor so
; simultaneous fragments can skip frames without starving later slots.
upload_explosion:
	ld (ix+9),a
	add a,a
	add a,#40
upload_frame:
	ld h,a
	ld l,0
	ld e,(ix+11)
	ld d,4
.quad:
	ld bc,#215B
	out (c),e
	ld b,#26
	xor a
	out (c),a
	; OUTI decrements B before driving the address bus (#265B -> #255B).
	dup 128
	outi
	inc b
	edup
	inc e
	dec d
	jp nz,.quad
	ld (ix+10),4
	ret

update_panel:
	ld a,(panel_score_dirty)
	or a
	jr nz,.dirty
	ld a,(panel_lives_dirty)
	or a
	ret z
.dirty:
	; Dynamic digit/life patterns live in bank 3's #C000 upload window.
	ld bc,#7FFD
	ld a,PAGE3_VALUE
	out (c),a
	ld a,(panel_score_dirty)
	or a
	jr z,.lives
	xor a
	ld (panel_score_dirty),a
	call draw_score
.lives:
	ld a,(panel_lives_dirty)
	or a
	jr z,.done
	xor a
	ld (panel_lives_dirty),a
	call draw_lives
.done:
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	ret

; Score: 3 bytes base-100 (low,mid,high) => 6 decimal digits.
; Patch the original CPC current-score tiles 47..52 and high-score tiles
; 67..72. Each digit occupies exactly one unique 8x8 panel tile.
draw_score:
	; CPC starts with high score 012345 (stored low,mid,high = 45,23,1).
	; Raise it only when the current score is greater, then draw both.
	ld hl,score+2
	ld de,high_score+2
	ld b,3
.high_compare:
	ld a,(de)
	cp (hl)
	jr c,.copy_high
	jr nz,.convert
	dec hl
	dec de
	djnz .high_compare
	jr .convert
.copy_high:
	ld hl,score
	ld de,high_score
	ld bc,3
	ldir
.convert:
	ld hl,score+2
	call .two_digits
	ld a,d
	ld (score_digits+0),a
	ld a,e
	ld (score_digits+1),a
	ld hl,score+1
	call .two_digits
	ld a,d
	ld (score_digits+2),a
	ld a,e
	ld (score_digits+3),a
	ld hl,score+0
	call .two_digits
	ld a,d
	ld (score_digits+4),a
	ld a,e
	ld (score_digits+5),a
	ld hl,high_score+2
	call .two_digits
	ld a,d
	ld (high_score_digits+0),a
	ld a,e
	ld (high_score_digits+1),a
	ld hl,high_score+1
	call .two_digits
	ld a,d
	ld (high_score_digits+2),a
	ld a,e
	ld (high_score_digits+3),a
	ld hl,high_score+0
	call .two_digits
	ld a,d
	ld (high_score_digits+4),a
	ld a,e
	ld (high_score_digits+5),a
	ld bc,#345B
	ld a,#02
	out (c),a		; pattern RAM write mode
	ld hl,score_digits
	ld de,47		; current-score tile IDs 47..52
	ld b,6
.bot:
	push bc
	push de
	push hl
	ld a,(hl)
	ld hl,digit_patterns
	call upload_digit_pat
	pop hl
	pop de
	pop bc
	inc hl
	inc de
	djnz .bot
	ld hl,high_score_digits
	ld de,67		; high-score tile IDs 67..72
	ld b,6
.top:
	push bc
	push de
	push hl
	ld a,(hl)
	ld hl,digit_patterns
	call upload_digit_pat
	pop hl
	pop de
	pop bc
	inc hl
	inc de
	djnz .top
	ld bc,#345B
	ld a,#14			; restore palette window 1 + CPC geometry + main map
	out (c),a
	ret
.two_digits:
	ld a,(hl)
	ld d,0
.ten:
	cp 10
	jr c,.ones
	sub 10
	inc d
	jr .ten
.ones:
	ld e,a
	ret

; A=digit 0..9, HL=base(10*32), E=tile ID. Writes 32 bytes to pattern RAM.
upload_digit_pat:
	push de
	ld e,a
	ld d,0
	ld c,l
	ld b,h		; BC=base
	ld l,e
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl	; digit*32
	add hl,bc
	pop de		; E=tile ID
; HL=src 32-byte tile, E=tile ID
upload_raw_pat:
	ld a,e
	and #07
	rrca
	rrca
	rrca
	ld c,a		; low=(tile&7)<<5
	ld a,e
	and #F8
	rrca
	rrca
	rrca
	ld b,a		; high=tile>>3
	push hl
	ld h,b
	ld l,c
	ld bc,#3C5B
	out (c),l
	ld bc,#3D5B
	out (c),h
	pop hl
	ld bc,#3E5B
	ld d,32
.r:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.r
	ret

; Three CPC life markers occupy tile pairs 97/98, 99/100 and 101/102.
; Draw marker N as ON when lives > N (N=0,1,2 from left to right).
draw_lives:
	ld bc,#345B
	ld a,#02
	out (c),a
	ld e,97
	ld c,0			; marker index 0..2
.loop:
	push bc
	push de
	ld a,(lives)
	cp c
	jr c,.blank
	jr z,.blank
	ld hl,life_on_left
	call upload_raw_pat
	pop de
	inc e
	push de
	ld hl,life_on_right
	call upload_raw_pat
	jr .pair_done
.blank:
	ld hl,life_off
	call upload_raw_pat
	pop de
	inc e
	push de
	ld hl,life_off
	call upload_raw_pat
.pair_done:
	pop de
	pop bc
	inc e			; right tile + 1 = next marker's left tile
	inc c
	ld a,c
	cp 3
	jr nz,.loop
	ld bc,#345B
	ld a,#14			; restore palette window 1 + CPC geometry + main map
	out (c),a
	ret

star_pat:	db 54
score_digits:	ds 6
high_score_digits:	ds 6
overlap_right:	db 0
overlap_bottom:	db 0


