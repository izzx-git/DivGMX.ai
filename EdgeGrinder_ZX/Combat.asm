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
; non-zero the star is hidden (terrain covers it). Blink like the CPC: swap
; bright green (palette 10) and dark green (palette 4) slowly, with the last
; five stars in the opposite phase (see EG_Stars3.asm).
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
	; Blink: rewrite byte 0 of this slot's pattern. Slots 54..58 and 59..63
	; use opposite colours, and the pair swaps slowly.
	push bc			; preserve B=count, C=slot
	ld a,e
	sub 54
	cp 5
	ld h,0
	jr c,.group0
	ld h,1
.group0:
	ld a,(star_phase)
	and #20
	jr z,.phase0
	ld a,1
	jr .phase1
.phase0:
	xor a
.phase1:
	xor h
	or a
	ld a,#AA		; bright green (palette slot 10)
	jr z,.star_col
	ld a,#44		; dark green (palette slot 4)
.star_col:
	push af
	ld bc,#215B
	out (c),e
	ld bc,#265B
	xor a			; PAT_OFF = 0
	out (c),a
	ld bc,#255B
	pop af
	out (c),a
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

sync_ship_coords:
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
	ret

combat_tick:
	call sync_ship_coords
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
	jr nz,.over_wait
	; Final life lost: game-over countdown (shield 228 -> 128) is complete.
	; Request the transition from .main_loop at a clean stack boundary.
	; Keep shield=128 (bit 7 set) so player_tick keeps the ship hidden and
	; process_wave does not spawn new waves during the last frame. EDGEA
	; keeps playing (music_state stays 1); no WIN_ENTRY on death.
	ld a,1
	ld (flow_req),a
	ret
.over_wait:
	jp process_wave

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

; EG_Collision5: compare enemy origins against the player's CPC-space hit
; window in byte columns and raster rows. The window is inset from the drawn
; 24x22 player and 24x21 enemy art, so a visible gap never kills or shoots.
; X hi / Y hi are exclusive bounds (inclusive maximum + 1).
; Output on hit: carry set, IX = hit enemy slot.
enemy_hit_test:
	ld a,(hit_x_lo)
	ld c,a
	ld a,(hit_x_hi)
	ld d,a
	ld a,(hit_y_lo)
	ld e,a
	ld a,(hit_y_hi)
	ld h,a
	ld ix,enemy_slots+80
	ld b,6
.loop:
	bit 7,(ix+0)		; free slot
	jr nz,.next
	ld a,(ix+13)		; explosions never collide
	or a
	jr nz,.next
	ld a,(ix+9)
	cp #FF			; no art assigned
	jr z,.next
	; Collide for any active non-explosion slot, including pending upload,
	; so enemies cannot "ghost" through the player/shot while invisible.
	ld a,(ix+0)
	cp c
	jr c,.next
	cp d
	jr nc,.next
	ld a,(ix+1)
	cp e
	jr c,.next
	cp h
	jr nc,.next
	scf
	ret
.next:
	push de
	push hl
	ld de,-16
	add ix,de
	pop hl
	pop de
	djnz .loop
	or a
	ret

hit_test_shot:
	ld a,(bullet_x)
	bit 7,a
	ret nz
	sub 5
	ld (hit_x_lo),a
	add a,11		; enemy X <= bullet_x+5, as in EG_Collision5
	ld (hit_x_hi),a
	ld a,(bullet_y)
	sub 20
	ld (hit_y_lo),a
	add a,36		; enemy Y <= bullet_y+15
	ld (hit_y_hi),a
	call enemy_hit_test
	ret nc
	call remove_shot
	dec (ix+7)
	jr z,.destroy
	ld (ix+15),3		; hit flash: hide two ticks, then show again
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

hit_test_ship:
	ld a,(ship_x)
	sub 4
	ld (hit_x_lo),a
	add a,9			; enemy X <= ship_x+4, as in EG_Collision5
	ld (hit_x_hi),a
	ld a,(ship_y)
	sub 16
	ld (hit_y_lo),a
	add a,33		; enemy Y <= ship_y+16
	ld (hit_y_hi),a
	call enemy_hit_test
	ret nc
	jp player_died

post_move_enemy_hit:
	call sync_ship_coords
	ld a,(shield)
	or a
	ret nz
	jp hit_test_ship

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
	ld a,228
.alive:
	ld (shield),a
	; Hide player ship immediately; explosion fragments use enemy slots.
	ld a,(player_frame)
	ld b,0
	call set_frame_sprites
	ld ix,enemy_slots
	ld hl,directions
	ld b,6
.loop:
	ld a,(ship_x)
	ld (ix+0),a
	ld a,(ship_y)
	ld (ix+1),a
	ld a,(hl)
	push hl
	push bc
	call explode
	pop bc
	pop hl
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
	; Always hide this slot's quadrants before it becomes an explosion
	; fragment: a stale ATTR would leave an enemy sprite on screen.
	xor a
	ld (ix+12),a
	ld e,(ix+11)
	ld d,4
.hide:
	ld bc,#215B
	out (c),e
	ld bc,#245B
	xor a
	out (c),a
	inc e
	dec d
	jr nz,.hide
	ret

; Explosion frame source is fixed bank 5 #4000 + frame*512. Uploads share
; the one-per-interrupt budget with normal enemy phases and the panel.
upload_explosion:
	ld (ix+9),a
	add a,a
	add a,#40
upload_frame:
	push af
	ld a,(upload_count)
	inc a
	ld (upload_count),a		; at most one big upload per interrupt
	pop af
	ld h,a
	ld l,0
	; Keep the slot visible across routine phase/explosion pattern uploads:
	; hiding it here would make it disappear on scroll-only frames, because
	; draw_enemies only runs on 25 Hz ticks.  Both old and new frames are
	; valid art, and setup_enemy/explode/remove hide the slot explicitly when
	; its pattern block or role changes.
	ld d,0
.quad:
	ld a,(ix+11)
	add a,d
	ld e,a
	ld bc,#215B
	out (c),e
	ld bc,#265B
	xor a
	out (c),a			; PAT_OFF = 0
	ld bc,#255B
	ld e,32			; 32 * 4 = 128 bytes; BC=#255B for OUT (C),A
.byte4:
	dup 4
	ld a,(hl)
	out (c),a			; auto-increments PAT_OFF
	inc hl
	edup
	dec e
	jr nz,.byte4
	inc d
	ld a,d
	cp 4
	jr nz,.quad
	ld (ix+10),4
	ret

update_panel:
	ld a,(upload_count)
	cp 2
	ret nc			; defer panel upload; dirty flags stay set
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
	ld a,(upload_count)
	inc a
	ld (upload_count),a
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
	ld d,8			; 8 * 4 = 32 bytes; BC=#3E5B stays intact
.r4:
	dup 4
	ld a,(hl)
	out (c),a
	inc hl
	edup
	dec d
	jr nz,.r4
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
	jr z,.blank
	jr c,.blank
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
hit_x_lo:	db 0
hit_x_hi:	db 0
hit_y_lo:	db 0
hit_y_hi:	db 0


