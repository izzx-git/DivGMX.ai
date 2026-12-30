; ---------------------------------------------------------------------------
; Edge Grinder original CPC title screen, running from bank 7 (#C000 window).
; Called with bank 7 paged in and IM2 installed. Returns with bank 7 paged in.
; Uses NORMAL tilemap geometry so rows map linearly 0-24.
; ---------------------------------------------------------------------------

	device ZXSPECTRUM128
	org #C000

PAT_ZS_MOSAIC	equ 160		; one original 8x8 zoom cube (2x2 CPC-pixel mosaic)
PAT_BLANK	equ 255			; blank pattern explicitly cleared at startup
; Pattern RAM layout (256 patterns x 32 bytes):
;   0..159   original CPC panel art
;   160      original CPC zoom-cube mosaic (DrawZSCharData.C, 4 CPC inks)
;   176..201 rainbow credits A-Z (rows 7 and 12)
;   202..215 CODING compact glyphs (14)
;   216..230 GRAPHICS compact glyphs (15)
;   231..241 MUSIC compact glyphs (11)
;   255      transparent blank
PAT_RAIN_BASE	equ 176
PAT_CODING_BASE	equ 202
PAT_GRAPH_BASE	equ 216
PAT_MUSIC_BASE	equ 231
TITLE_BUF	equ #7C00		; 40*7 bytes in fixed bank 5 (unused by game)
PAGE7_VALUE	equ 23

title_entry:
	di
	push ix
	push iy

	ld bc,#7FFD
	ld a,PAGE7_VALUE
	out (c),a

	; Hide Layer 2 and sprites.
	ld bc,#105B
	ld a,#0C
	out (c),a
	ld bc,#205B
	xor a
	out (c),a
	ld bc,#2B5B
	out (c),c

	; Tilemap: normal geometry, window 1, full 200-line viewport.
	ld bc,#315B
	xor a
	out (c),a
	ld bc,#325B
	out (c),a
	ld bc,#335B
	out (c),a
	ld bc,#355B
	out (c),a
	ld bc,#365B
	xor a
	out (c),a
	ld bc,#375B
	out (c),a
	ld bc,#385B
	ld a,#3F
	out (c),a
	ld bc,#395B
	ld a,1
	out (c),a
	ld bc,#3A5B
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,199
	out (c),a
	ld bc,#345B
	ld a,#10			; normal geom, window 1, map mode
	out (c),a
	ld bc,#305B
	ld a,#13			; enable tilemap, priority 2
	out (c),a
	ld bc,#3F5B
	out (c),c

	; Guarantee the reserved blank pattern 255 is fully transparent.
	ld bc,#345B
	ld a,#12			; pattern RAM write mode
	out (c),a
	ld bc,#3C5B
	ld a,(255*32) & 255
	out (c),a
	ld bc,#3D5B
	ld a,(255*32) >> 8
	out (c),a
	ld bc,#3E5B
	ld d,32
.xor_blank:
	xor a
	out (c),a
	dec d
	jr nz,.xor_blank

	call upload_panel_patterns
	call upload_mosaic_pattern
	call upload_rainbow_glyphs
	call upload_fixed_credits_glyphs
	ld bc,#345B
	ld a,#10			; main map
	out (c),a
	call clear_title_map
	call install_title_panel
	call draw_credits

	; Scroll length: each char is 8 source font columns, and one source
	; column is one 8x8 ZX tile (one original CPC zoom cube, 8 ZX px wide).
	; Both bands advance one cube per 50 Hz frame, exactly as the CPC's
	; WriteZSColumn does (top right/upside-down, bottom left/normal).
	ld hl,title_zs_msg
	ld bc,0
.len_lp:
	ld a,(hl)
	cp 255
	jr z,.len_done
	inc hl
	inc bc
	jr .len_lp
.len_done:
	ld l,c
	ld h,b
	add hl,hl
	add hl,hl
	add hl,hl			; chars * 8 source columns
	ld (zs_len_cubes),hl
	; Start 40 cubes into the message so both 40-tile bands are filled with
	; letters from the very first frame (no blank ramp-up from the tail spaces).
	ld hl,40
	ld (zs_cube0),hl
	xor a
	ld (title_frame),a
	ld (rain_phase),a
	ld (zs_back_map),a

	ei
.title_loop:
	halt
	call title_key_pressed
	jr nz,.exit_title

	ld a,(title_frame)
	inc a
	ld (title_frame),a
	and 3
	jr nz,.no_rainbow
	ld a,(rain_phase)
	inc a
	and 7
	ld (rain_phase),a
	call upload_rainbow_glyphs
.no_rainbow:

	; Advance one zoom cube per frame and redraw the complete 7x40 tile rows
	; of both scrollers.  draw_zoom_bands computes the 40 source columns once
	; and emits all 560 map bytes in one pass.
	ld hl,(zs_cube0)
	inc hl
	ld de,(zs_len_cubes)
	or a
	sbc hl,de
	jr nc,.cube_store		; no borrow: wrapped past the end of the message
	add hl,de			; borrow: restore the incremented column index
.cube_store:
	ld (zs_cube0),hl
	call draw_zoom_bands

	jr .title_loop

.exit_title:
	; Wait for key release.
.rel:
	halt
	call title_key_pressed
	jr nz,.rel

	; Disable tilemap before game reinitializes it.
	ld bc,#305B
	xor a
	out (c),a
	ld bc,#3F5B
	out (c),c
	pop iy
	pop ix
	ret

; ---------------------------------------------------------------------------
; NZ if any keyboard key pressed. (Kempston ignored: can read as pressed.)
; ---------------------------------------------------------------------------
title_key_pressed:
	ld bc,#FEFE
	ld e,8
.row:
	in a,(c)
	cpl
	and #1F
	ret nz
	rlc b
	dec e
	jr nz,.row
	xor a
	ret

; ---------------------------------------------------------------------------
; Clear whole 40x30 map to blank.
; ---------------------------------------------------------------------------
clear_title_map:
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	out (c),a
	ld bc,#3E5B
	ld hl,1200
.clr:
	ld a,PAT_BLANK
	out (c),a
	dec hl
	ld a,h
	or l
	jr nz,.clr
	ret

; ---------------------------------------------------------------------------
; Load the original 160 CPC panel patterns (0..159, 5120 bytes) embedded in
; this bank-7 image into tilemap pattern RAM before showing the panel.
; Code in the #C000 window must never page another bank over itself.
; ---------------------------------------------------------------------------
upload_panel_patterns:
	ld bc,#345B
	ld a,#12			; pattern RAM write mode, window 1
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	out (c),a
	ld hl,title_panel_patterns
	ld bc,#3E5B
	ld de,5120
.up_lp:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.up_lp
	ld bc,#345B
	ld a,#10
	out (c),a
	ret

; ---------------------------------------------------------------------------
; Install panel at rows 21..24 (bottom of 200-line screen), row 20 blank.
; Uses panel rows 1..4 from converted panel map.
; ---------------------------------------------------------------------------
install_title_panel:
	ld hl,title_panel_rows
	ld (zs_credit_ptr),hl
	ld de,21*40
	ld c,4
.row:
	push bc
	push de
	ld bc,#3C5B
	ld a,e
	out (c),a
	ld bc,#3D5B
	ld a,d
	out (c),a
	ld hl,(zs_credit_ptr)
	ld bc,#3E5B
	ld d,40
.copy:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.copy
	ld (zs_credit_ptr),hl
	pop de
	ld hl,40
	add hl,de
	ex de,hl
	pop bc
	dec c
	jr nz,.row
	; row 20 blank separator
	ld bc,#3C5B
	ld a,(20*40) & 255
	out (c),a
	ld bc,#3D5B
	ld a,(20*40) >> 8
	out (c),a
	ld bc,#3E5B
	ld d,40
	ld a,PAT_BLANK
.blank20:
	out (c),a
	dec d
	jr nz,.blank20
	ret

; ---------------------------------------------------------------------------
; Upload the single 8x8 zoom cube to tilemap pattern PAT_ZS_MOSAIC.
; Exact 8x8 pixels from original EG_Zoom.asm DrawZSChar (DrawZSCharData.C):
;   CPC pens 8,6,2 mapped to tilemap window-1 pens 10,4,1 (game palette).
; 4bpp format: two pixels per byte, left pixel in high nibble.
; ---------------------------------------------------------------------------
upload_mosaic_pattern:
	ld bc,#345B
	ld a,#12			; pattern RAM write mode
	out (c),a
	ld bc,#3C5B
	ld a,(PAT_ZS_MOSAIC*32) & 255
	out (c),a
	ld bc,#3D5B
	ld a,(PAT_ZS_MOSAIC*32) >> 8
	out (c),a
	ld bc,#3E5B
	ld hl,mosaic_tile_4bpp
	ld d,32
.mosaic_lp:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.mosaic_lp
	ld bc,#345B
	ld a,#10
	out (c),a
	ret

mosaic_tile_4bpp:
	; Exact 8x8 cube from EG_Zoom.asm DrawZSChar (CPC pens 8/6/2 -> tile pens A/4/1).
	defb #AA,#AA,#AA,#44		; row 0: 8,8,8,8,8,8,6,6
	defb #AA,#11,#11,#11		; row 1: 8,8,2,2,2,2,2,2
	defb #AA,#44,#44,#11		; row 2: 8,8,6,6,6,6,2,2
	defb #AA,#44,#44,#11		; row 3: 8,8,6,6,6,6,2,2
	defb #AA,#44,#44,#11		; row 4: 8,8,6,6,6,6,2,2
	defb #AA,#44,#44,#11		; row 5: 8,8,6,6,6,6,2,2
	defb #AA,#AA,#AA,#11		; row 6: 8,8,8,8,8,8,2,2
	defb #44,#11,#11,#11		; row 7: 6,6,2,2,2,2,2,2

; ---------------------------------------------------------------------------
; Upload fixed-colour glyphs for one credits row.
; HL=char list (bytes 0..25), B=count, D=pen colour, E=pattern base id.
; ---------------------------------------------------------------------------
upload_fixed_glyphs:
	ld a,e
	ld (zs_pat_base),a
	ld a,d
	ld (zs_glyph_idx),a		; fixed pen
	ld a,b
	ld (zs_tmp_count),a
	ld (zs_credit_ptr),hl
	ld bc,#345B
	ld a,#12
	out (c),a
	ld a,(zs_pat_base)
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld a,l
	ld bc,#3C5B
	out (c),a
	ld a,h
	ld bc,#3D5B
	out (c),a
	ld bc,#3E5B
.fg_lp:
	ld a,(zs_tmp_count)
	or a
	jr z,.fg_done
	ld hl,(zs_credit_ptr)
	ld a,(hl)			; char index 0..25
	push hl
	ld e,a
	ld a,(zs_glyph_idx)
	ld d,a
	ld a,e
	call write_glyph_port
	pop hl
	inc hl
	ld (zs_credit_ptr),hl
	ld hl,zs_tmp_count
	dec (hl)
	jr .fg_lp
.fg_done:
	ld bc,#345B
	ld a,#10
	out (c),a
	ret

; ---------------------------------------------------------------------------
; Fixed-colour credit rows (game palette window 1).
; User-confirmed order for middle rows: yellow, blue, green.
;   CODING    -> yellow      = pen 2
;   GRAPHICS  -> blue/cyan   = pen 12
;   MUSIC     -> green       = pen 10
; ---------------------------------------------------------------------------
upload_fixed_credits_glyphs:
	ld hl,coding_chars
	ld b,14
	ld d,2
	ld e,PAT_CODING_BASE
	call upload_fixed_glyphs
	ld hl,graphics_chars
	ld b,15
	ld d,12
	ld e,PAT_GRAPH_BASE
	call upload_fixed_glyphs
	ld hl,music_chars
	ld b,11
	ld d,10
	ld e,PAT_MUSIC_BASE
	jp upload_fixed_glyphs

; ---------------------------------------------------------------------------
; Upload one animated rainbow glyph set (26 A-Z glyphs) at PAT_RAIN_BASE.
; ---------------------------------------------------------------------------
upload_rainbow_glyphs:
	ld bc,#345B
	ld a,#12
	out (c),a
	ld bc,#3C5B
	ld a,(PAT_RAIN_BASE*32) & 255
	out (c),a
	ld bc,#3D5B
	ld a,(PAT_RAIN_BASE*32) >> 8
	out (c),a
	ld bc,#3E5B
	xor a
	ld (zs_glyph_idx),a
.g1:
	ld a,(rain_phase)
	ld (zs_rain_base),a
	ld a,(zs_glyph_idx)
	ld d,0
	call write_glyph_port
	ld hl,zs_glyph_idx
	inc (hl)
	ld a,(hl)
	cp 26
	jr c,.g1
	ld bc,#345B
	ld a,#10
	out (c),a
	ret

; ---------------------------------------------------------------------------
; Write one 8x8 4bpp glyph to port #3E5B. A=char 0..25, D=fixed pen or 0.
; ---------------------------------------------------------------------------
write_glyph_port:
	ld (zs_tmp_char),a
	ld a,d
	ld (zs_tmp_fixed),a
	ld a,(zs_tmp_char)
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,title_zx_font
	add hl,de
	ld (zs_tmp_rom),hl
	ld b,8
.row:
	push bc
	ld a,(zs_tmp_fixed)
	or a
	jr nz,.fixed
	ld a,(zs_rain_base)
	add a,b
	and 7
	ld e,a
	ld d,0
	ld hl,rainbow_col
	add hl,de
	ld a,(hl)
	jr .gotpen
.fixed:
	ld a,(zs_tmp_fixed)
.gotpen:
	and #0F
	ld e,a
	add a,a
	add a,a
	add a,a
	add a,a
	or e
	ld e,a			; E = both nibbles = pen
	ld hl,(zs_tmp_rom)
	ld a,(hl)
	ld d,4
.px2:
	rlca
	ld c,a
	ld a,0
	jr nc,.b0
	ld a,e
.b0:
	and #F0
	ld (zs_tmp_byte),a
	ld a,c
	rlca
	ld c,a
	ld a,(zs_tmp_byte)
	jr nc,.outb2
	ld a,e
	and #0F
	ld h,a
	ld a,(zs_tmp_byte)
	or h
.outb2:
	push bc
	ld bc,#3E5B
	out (c),a
	pop bc
	ld a,c
	dec d
	jr nz,.px2
	ld hl,(zs_tmp_rom)
	inc hl
	ld (zs_tmp_rom),hl
	pop bc
	djnz .row
	ret

; ---------------------------------------------------------------------------
; Draw credits rows 7..12. Row 7 and 12 use rainbow glyphs; middle rows use
; fixed CPC colours with compact glyph sets + remap tables.
; ---------------------------------------------------------------------------
draw_credits:
	ld bc,#345B
	ld a,#10
	out (c),a
	ld hl,title_credits
	ld (zs_credit_ptr),hl
	ld a,7
	ld (zs_credit_row),a
.row_lp:
	ld a,(zs_credit_row)
	ld l,a
	ld h,0
	ld d,h
	ld e,l
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl		; *32
	push hl
	ld l,e
	ld h,d
	add hl,hl
	add hl,hl
	add hl,hl		; *8
	pop de
	add hl,de		; *40
	ld a,l
	ld bc,#3C5B
	out (c),a
	ld a,h
	ld bc,#3D5B
	out (c),a
	ld hl,(zs_credit_ptr)
	ld a,(zs_credit_row)
	cp 7
	jr z,.rain
	cp 12
	jr z,.rain
	cp 9
	jr z,.coding
	cp 10
	jr z,.graphics
	cp 11
	jr z,.music
	; row 8 is the blank separator line
	ld bc,#3E5B
	ld d,40
	ld a,PAT_BLANK
.plain_lp:
	out (c),a
	inc hl
	dec d
	jr nz,.plain_lp
	jr .next
.rain:
	ld bc,#3E5B
	ld d,40
.rain_lp:
	ld a,(hl)
	cp 26
	jr nc,.rblank
	add a,PAT_RAIN_BASE
	jr .rput
.rblank:
	ld a,PAT_BLANK
.rput:
	out (c),a
	inc hl
	dec d
	jr nz,.rain_lp
	jr .next
.coding:
	ld de,coding_remap
	ld a,PAT_CODING_BASE
	jr .remap_row
.graphics:
	ld de,graphics_remap
	ld a,PAT_GRAPH_BASE
	jr .remap_row
.music:
	ld de,music_remap
	ld a,PAT_MUSIC_BASE
.remap_row:
	ld (zs_pat_base),a
	ld (zs_tmp_rom),de		; remap table ptr
	ld bc,#3E5B
	ld a,40
	ld (zs_tmp_count),a
.remap_lp:
	ld a,(hl)
	cp 26
	jr nc,.remap_blank
	push hl
	ld hl,(zs_tmp_rom)
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)			; remapped index or 0xFF
	pop hl
	cp #FF
	jr z,.remap_blank
	ld e,a
	ld a,(zs_pat_base)
	add a,e
	jr .remap_put
.remap_blank:
	ld a,PAT_BLANK
.remap_put:
	out (c),a
	inc hl
	ld a,(zs_tmp_count)
	dec a
	ld (zs_tmp_count),a
	jr nz,.remap_lp
.next:
	ld (zs_credit_ptr),hl
	ld a,(zs_credit_row)
	inc a
	ld (zs_credit_row),a
	cp 13
	jp c,.row_lp
	ret

coding_chars:
	db 0x00,0x02,0x03,0x06,0x08,0x0A,0x0B,0x0D,0x0E,0x0F,0x11,0x12,0x13,0x14
graphics_chars:
	db 0x00,0x02,0x04,0x06,0x07,0x08,0x0B,0x0C,0x0E,0x0F,0x11,0x12,0x13,0x15,0x18
music_chars:
	db 0x02,0x04,0x08,0x09,0x0C,0x0E,0x11,0x12,0x13,0x14,0x18
coding_remap:
	db 0x00,0xFF,0x01,0x02,0xFF,0xFF,0x03,0xFF,0x04,0xFF,0x05,0x06,0xFF,0x07,0x08,0x09,0xFF,0x0A,0x0B,0x0C,0x0D,0xFF,0xFF,0xFF,0xFF,0xFF
graphics_remap:
	db 0x00,0xFF,0x01,0xFF,0x02,0xFF,0x03,0x04,0x05,0xFF,0xFF,0x06,0x07,0xFF,0x08,0x09,0xFF,0x0A,0x0B,0x0C,0xFF,0x0D,0xFF,0xFF,0x0E,0xFF
music_remap:
	db 0xFF,0xFF,0x00,0xFF,0x01,0xFF,0xFF,0xFF,0x02,0x03,0xFF,0xFF,0x04,0xFF,0x05,0xFF,0xFF,0x06,0x07,0x08,0x09,0xFF,0xFF,0xFF,0x0A,0xFF

; ---------------------------------------------------------------------------
; Redraw both complete 7x40 zoom scroller bands for one 50 Hz frame.
; The 40 source font columns are computed once (top-to-bottom order:
; zs_col_bytes[x] = GetCol(zs_cube0 - x)) and shared by both bands:
;   top    rows  0..6, RRCA (vertically mirrored), read forward  (moves right)
;   bottom rows 13..19, RLCA (upright),            read backwards (moves left)
; Bands are moved 1 tile row up from the previous position (user request).
; Writes go to the back tilemap while the front one is displayed, then #3F5B
; commits the map swap on vblank for tear-free scrolling.
; ---------------------------------------------------------------------------
draw_zoom_bands:
	ld hl,(zs_cube0)
	ld (zs_col_idx),hl
	ld hl,zs_col_bytes
	ld e,40
.col_pre:
	push de
	push hl
	call get_zs_col
	ld a,(hl)		; A = source font column byte
	pop hl
	ld (hl),a
	inc hl
	push hl
	ld hl,(zs_col_idx)
	dec hl
	ld (zs_col_idx),hl
	pop hl
	pop de
	dec e
	jr nz,.col_pre

	; Single-buffer write to main map (double buffering caused full-screen flicker).
	ld bc,#345B
	ld a,#10			; normal geom, window 1, main map
	out (c),a

	; Upper mirrored band: rows 0..6, newest cube at x=0.  RRCA walks the
	; saved column from bit0..bit6 into carry: row 0 = b0, ..., row 6 = b6.
	; (letters occupy b6..b1, so b0/b7 are blank margins at top/bottom).
	ld hl,zs_col_bytes
	ld de,zs_rot_bytes
	ld bc,40
	ldir
	ld hl,0
	call set_zoom_ptr
	; Top band: no pre-rotate (one less than before) => 1 row lower than previous build.
	ld hl,zs_rot_bytes
	ld de,zs_rot_bytes
	ld bc,#3E5B
	ld d,7
.top_row:
	ld hl,zs_rot_bytes
	ld e,40
.top_col:
	ld a,(hl)
	rrca				; carry = next mirrored letter row bit
	ld (hl),a			; persist rotation for the next tile row
	sbc a,a				; 255 if lit, 0 if blank
	and PAT_BLANK ^ PAT_ZS_MOSAIC
	xor PAT_BLANK
	out (c),a			; auto-increments tilemap ptr
	inc hl
	dec e
	jr nz,.top_col
	dec d
	jr nz,.top_row

	; Lower upright band: rows 13..19 (moved 1 row up), newest cube at x=39.
	; RLCA walks bit7 then b6..b1 into carry: row 13 = b7(blank),
	; row 14 = b6, ..., row 19 = b1 (upright letters).
	ld hl,zs_col_bytes
	ld de,zs_rot_bytes
	ld bc,40
	ldir
	ld hl,520			; 13 * 40
	call set_zoom_ptr
	ld bc,#3E5B
	ld d,7
.bot_row:
	ld hl,zs_rot_bytes+39
	ld e,40
.bot_col:
	ld a,(hl)
	rlca				; carry = next upright letter row bit
	ld (hl),a			; persist rotation for the next tile row
	sbc a,a				; 255 if lit, 0 if blank
	and PAT_BLANK ^ PAT_ZS_MOSAIC
	xor PAT_BLANK
	out (c),a			; auto-increments tilemap ptr
	dec hl
	dec e
	jr nz,.bot_col
	dec d
	jr nz,.bot_row

	ret

; HL = starting map byte address; set tilemap #3C5B/#3D5B pointer.
set_zoom_ptr:
	ld a,l
	ld bc,#3C5B
	out (c),a
	ld a,h
	ld bc,#3D5B
	out (c),a
	ret

; ---------------------------------------------------------------------------
; Get ZSFONT column for cube index (zs_col_idx) modulo zs_len_cubes.
; Returns HL -> 1 byte.
; ---------------------------------------------------------------------------
get_zs_col:
	ld hl,(zs_col_idx)
	ld a,h
	or a
	jp p,.pos		; negative source index: add one message length
	ld de,(zs_len_cubes)
	add hl,de
.pos:
	ld de,(zs_len_cubes)
	or a
	sbc hl,de
	jr c,.lt
	jr .got
.lt:
	add hl,de
.got:
	ld a,l
	and 7
	ld (zs_tmp_col),a
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l			; char index
	ld de,title_zs_msg
	add hl,de
	ld a,(hl)
	cp 255
	jr z,.blank
	cp 65
	jr c,.blank
	cp 91
	jr nc,.blank
	sub 65
	add a,a
	add a,a
	add a,a
	ld e,a
	ld d,0
	ld hl,title_zs_font
	add hl,de
	ld a,(zs_tmp_col)
	ld e,a
	ld d,0
	add hl,de
	ret
.blank:
	ld hl,zs_blank_font
	ret

rainbow_col:
	db 2,12,14,11,6,5,8,9
zs_rain_row_base:	db 0
title_frame:	db 0
rain_phase:	db 0
zs_rain_base:	db 0
zs_len_cubes:	dw 2808
zs_cube0:	dw 0
zs_col_idx:	dw 0
zs_pat_base:	db 0
zs_tmp_byte:	db 0
zs_tmp_char:	db 0
zs_tmp_fixed:	db 0
zs_tmp_rom:	dw 0
zs_tmp_col:	db 0
zs_buf_ptr:	dw TITLE_BUF
zs_credit_ptr:	dw title_credits
zs_credit_row:	db 0
zs_tmp_rows:	db 0
zs_col_cnt:	db 0
zs_glyph_idx:	db 0
zs_tmp_count:	db 0
zs_blank_font:	db 0,0,0,0,0,0,0,0
zs_col_bytes:	ds 40
zs_rot_bytes:	ds 40
zs_back_map:	db 0

	include "build/assets/title_zsfont.asmdata"
	include "build/assets/title_zsmsg.asmdata"
	include "build/assets/title_credits.asmdata"
	include "build/assets/title_panel_rows.asmdata"
	include "build/assets/title_zxfont.asmdata"

title_panel_patterns:
	incbin "build/assets/panel_patterns_4bpp.bin"

; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------
; Mega Hero end sequence (bank 7, entered from game over).
; Draws "MEGA" and "HERO" one mosaic tile per frame over the last game frame
; (no screen clear, Layer 2 stays visible), then spawns random 32x32 explosions
; until any key is pressed. Returns with bank 7 paged in; caller shows title.
; ---------------------------------------------------------------------------
WIN_ENTRY	equ #E000

	org WIN_ENTRY
win_entry:
	di
	push ix
	push iy

	; Keep Layer 2 visible and game tilemap geometry/panel intact.
	; Hide sprites (gameover leftovers) before drawing.
	ld bc,#205B
	xor a
	out (c),a
	ld bc,#2B5B
	out (c),c

	; Keep game background (L2) and panel contents. Expand tilemap crop to
	; full screen so MEGA/HERO can be drawn over playfield; reset scroll so
	; letter rows land at stable positions (sy=0 => tile row = (y-20)/8).
	ld bc,#315B
	xor a
	out (c),a
	ld bc,#325B
	out (c),a
	ld bc,#335B
	out (c),a
	ld bc,#365B
	xor a
	out (c),a
	ld bc,#375B
	out (c),a
	ld bc,#385B
	ld a,#3F
	out (c),a
	ld bc,#395B
	ld a,1
	out (c),a
	ld bc,#3A5B
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,199
	out (c),a
	ld bc,#345B
	ld a,#14		; CPC geom, window 1, main map
	out (c),a
	ld bc,#305B
	ld a,#13
	out (c),a
	ld bc,#3F5B
	out (c),c

	; Guarantee PAT_BLANK (255) is transparent after gameplay.
	ld bc,#345B
	ld a,#16			; pattern write, window 1, CPC geom
	out (c),a
	ld bc,#3C5B
	ld a,(PAT_BLANK*32) & 255
	out (c),a
	ld bc,#3D5B
	ld a,(PAT_BLANK*32) >> 8
	out (c),a
	ld bc,#3E5B
	ld d,32
.wblank:
	xor a
	out (c),a
	dec d
	jr nz,.wblank
	; Back to main-map write mode (CPC geom/window 1 preserved).
	ld bc,#345B
	ld a,#14
	out (c),a

	call upload_mosaic_pattern
	ld bc,#345B
	ld a,#14		; restore CPC geom after mosaic upload
	out (c),a

	xor a
	ld (win_step),a
	ld (win_explode_frame),a
	ld (win_key_free),a
	ld (win_spawn_t),a
	ld a,1
	ld a,10
	ld (win_eframe0),a		; all slots inactive
	ld (win_eframe1),a
	ld (win_eframe2),a
	; Seed RNG from frame counter (non-zero).
	ld a,(title_frame)
	or #A5
	ld (win_rng),a
	ld a,(zs_cube0)
	or #3D
	ld (win_rng+1),a

	ei
	; Phase 1: draw MEGA/HERO letters (224 steps = 224 frames).
.win_letters:
	halt
	ld a,(win_key_free)
	or a
	jr nz,.letters_kchk
	call title_key_pressed
	jr nz,.letters_draw		; ignore held key, but remember release later
	ld a,1
	ld (win_key_free),a
	jr .letters_draw
.letters_kchk:
	; Drawing phase: do not skip inscription (matches CPC behaviour).
.letters_draw:
	ld a,(win_step)
	cp 224
	jr nc,.letters_done
	call win_draw_char
	ld hl,win_step
	inc (hl)
	jr .win_letters
.letters_done:
	; Prepare explosion sprites once letters are complete.
	call win_explode_init

	; Phase 2: random explosions until a fresh key press.
.win_explode:
	halt
	ld a,(win_key_free)
	or a
	jr nz,.explode_kchk
	call title_key_pressed
	jr nz,.explode_tick		; still held from game over
	ld a,1
	ld (win_key_free),a
	jr .explode_tick
.explode_kchk:
	call title_key_pressed
	jr nz,.done
.explode_tick:
	call win_spawn_random
	call win_explosion_step
	ld bc,#2B5B
	out (c),c
	jr .win_explode

.done:
	; Clear screen before returning to title (L2 + sprites + tilemap).
	ld bc,#205B
	xor a
	out (c),a
	ld bc,#2B5B
	out (c),c
	; Clear L2 (game background) before title. init_clear_screen lives in bank2 code.
	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a
	ld a,#0C
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#135B
	ld a,#01			; capture screen 0
	out (c),a
	call init_clear_screen
	ld bc,#105B
	ld a,#0C			; hide L2
	out (c),a
	ld bc,#1F5B
	out (c),c
	ld bc,#7FFD
	ld a,PAGE7_VALUE
	out (c),a
	ld bc,#345B
	ld a,#10			; normal geom, window 1, main map
	out (c),a
	call clear_title_map
	ld bc,#305B
	xor a
	out (c),a
	ld bc,#3F5B
	out (c),c
	; Wait for key release before TITLE_ENTRY.
	ld a,150
	ld (win_rel_cnt),a
.rel_lp:
	halt
	call title_key_pressed
	jr z,.rel_done
	ld hl,win_rel_cnt
	dec (hl)
	jr nz,.rel_lp
.rel_done:
	pop iy
	pop ix
	ret


; Draw one MEGA tile (forward) and one HERO tile (reverse) per frame.
win_draw_char:
	ld a,(win_step)
	ld de,win_mega_rows
	ld hl,win_megahero
	ld (win_row_ptr),de
	ld (win_bit_ptr),hl
	call win_plot
	ld hl,win_step
	ld a,223
	sub (hl)		; A = 223 - win_step (HERO runs backwards)
	ld de,win_hero_rows
	ld hl,win_megahero+28
	ld (win_row_ptr),de
	ld (win_bit_ptr),hl
	jp win_plot

; A = packed tile position 0..223 (row = A >> 5, col = A & 31);
; (win_row_ptr) = table of row map addresses, (win_bit_ptr) = 28-byte bitmap.
win_plot:
	ld (win_tmp),a
	and 31
	ld (win_col),a		; col 0..31
	ld a,(win_tmp)
	rrca
	rrca
	rrca
	rrca
	rrca			; A = row 0..6
	and 7
	add a,a
	ld l,a
	ld h,0
	ld de,(win_row_ptr)
	add hl,de
	ld a,(hl)		; map row start (low, high)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,(win_col)
	add a,l
	ld l,a
	jr nc,.addr_ok
	inc h
.addr_ok:
	call set_zoom_ptr
	ld a,(win_tmp)
	rrca
	rrca
	rrca			; pos >> 3 = row * 4 + (col >> 3) = bitmap byte index (0..27)
	and 31
	ld l,a
	ld h,0
	ld de,(win_bit_ptr)
	add hl,de
	ld a,(hl)		; bitmap byte; bit (7 - (col&7)) = one mosaic tile
	ld b,a
	ld a,(win_col)
	and 7
	inc a
.rot:
	rlc b
	dec a
	jr nz,.rot
	jr nc,.empty
	ld a,PAT_ZS_MOSAIC
	ld bc,#3E5B
	out (c),a
.empty:
	ret

; ---------------------------------------------------------------------------
; Explosion sprites: 3 slots * 4 quadrants = 12 sprites (indices 28..39).
; ---------------------------------------------------------------------------
win_explode_init:
	; Hide all sprites 0..63 (leftover game/enemy sprites would appear otherwise).
	ld bc,#2A5B
	ld a,1
	out (c),a
	ld bc,#275B
	xor a
	out (c),a
	xor a
.hide_all:
	ld bc,#215B
	out (c),a
	push af
	xor a
	ld bc,#245B
	out (c),a		; attr hidden
	pop af
	inc a
	cp 64
	jr nz,.hide_all
	ld bc,#205B
	ld a,#1B		; sprites on, window 1, priority 3
	out (c),a
	ld bc,#2B5B
	out (c),c
	ld a,2
	ld (win_expl_idx),a	; so step() starts from slot 0
	ret

; Simple 16-bit xorshift RNG -> A (0..255).
win_rng_next:
	ld hl,(win_rng)
	ld a,h
	rra
	ld a,l
	rra
	xor h
	ld h,a
	ld a,l
	rra
	ld a,h
	rra
	xor l
	ld l,a
	xor h
	ld h,a
	ld (win_rng),hl
	ret

; Spawn a new explosion in a free slot every 4 frames.
win_spawn_random:
	ld a,(win_spawn_t)
	inc a
	and 3
	ld (win_spawn_t),a
	ret nz
	; find free slot (frame counter == 10 means inactive)
	ld hl,win_eframe0
	ld b,0
.find_slot:
	ld a,(hl)
	cp 10
	jr z,.slot_free
	inc hl
	inc b
	ld a,b
	cp 3
	jr c,.find_slot
	ret
.slot_free:
	ld a,b
	ld (win_spawn_slot),a
	; random X across full width: 8 + (rnd&15)*16 => 8..248
	call win_rng_next
	and 15
	add a,a
	add a,a
	add a,a
	add a,a			; *16
	add a,8
	ld (win_spawn_x),a
	; random Y: 24 + (rnd & 127) (playfield rows)
	call win_rng_next
	and 127
	add a,24
	ld (win_spawn_y),a
	; set slot frame to 0 (active) and write sprite positions/attrs
	ld a,(win_spawn_slot)
	ld l,a
	ld h,0
	ld de,win_eframe0
	add hl,de
	xor a
	ld (hl),a
	; HL = win_expl_table + slot*16
	ld a,(win_spawn_slot)
	add a,a
	add a,a
	add a,a
	add a,a
	ld e,a
	ld d,0
	ld hl,win_expl_table
	add hl,de
	ld (win_attr_ptr),hl
	ld a,(win_spawn_slot)
	add a,a
	add a,a
	add a,28
	ld c,a			; sprite base index
	ld a,(win_spawn_x)
	ld d,a
	ld a,(win_spawn_y)
	ld e,a
	; 4 quadrants: (x,y),(x+16,y),(x,y+16),(x+16,y+16)
	call .set_quad		; TL
	ld a,d
	add a,16
	ld d,a
	call .set_quad		; TR
	ld a,d
	sub 16
	ld d,a
	ld a,e
	add a,16
	ld e,a
	call .set_quad		; BL
	ld a,d
	add a,16
	ld d,a
	call .set_quad		; BR
	ret
.set_quad:
	ld a,c
	ld (hl),a		; index in table (for reference)
	push bc
	ld bc,#215B
	out (c),a		; select sprite
	pop bc
	inc hl
	push bc
	ld a,d
	ld bc,#225B
	out (c),a		; X low
	pop bc
	ld (hl),d
	inc hl
	push bc
	ld a,e
	ld bc,#235B
	out (c),a		; Y
	pop bc
	ld (hl),e
	inc hl
	; ATTR hidden until first frame uploaded
	xor a
	ld (hl),a
	push bc
	ld bc,#245B
	out (c),a
	pop bc
	inc hl
	inc c
	ret

; Upload one 512-byte explosion frame for the next active slot.
; Inactive slots (frame == 10) are skipped. Active slot advances 0..9 then 10.
win_explosion_step:
	; rotate slot index 0..2
	ld a,(win_expl_idx)
	inc a
	cp 3
	jr c,.idx_ok
	xor a
.idx_ok:
	ld (win_expl_idx),a
	ld l,a
	ld h,0
	ld de,win_eframe0
	add hl,de
	ld a,(hl)
	cp 10
	ret nc			; inactive slot
	; advance frame for next time (0..9 -> next, 9 -> 10 inactive)
	ld b,a			; B = current frame to display
	inc a
	cp 10
	jr c,.frame_store
	ld a,10
.frame_store:
	ld (hl),a
	ld a,b
	; HL = #4000 + frame*512
	add a,a
	add a,#40
	ld h,a
	ld l,0
	; sprite base = 28 + slot*4
	ld a,(win_expl_idx)
	add a,a
	add a,a
	add a,28
	ld (win_spr_idx),a
	ld a,4
	ld (win_quad_cnt),a
.quad:
	ld a,(win_spr_idx)
	ld bc,#215B
	out (c),a
	inc a
	ld (win_spr_idx),a
	ld bc,#265B
	xor a
	out (c),a		; PAT_OFF = 0
	ld bc,#255B
	ld e,32			; 32 * 4 = 128 bytes per 16x16 quadrant
.byte4:
	dup 4
	ld a,(hl)
	out (c),a
	inc hl
	edup
	dec e
	jr nz,.byte4
	; make quadrant visible (attr was 0 until first frame uploaded)
	ld a,(win_spr_idx)
	dec a
	push bc
	ld bc,#215B
	out (c),a
	ld a,4
	ld bc,#245B
	out (c),a
	pop bc
	ld a,(win_quad_cnt)
	dec a
	ld (win_quad_cnt),a
	jr nz,.quad
	; if frame just became 10 (finished), hide this slot's sprites
	ld a,(win_expl_idx)
	ld l,a
	ld h,0
	ld de,win_eframe0
	add hl,de
	ld a,(hl)
	cp 10
	ret nz
	ld a,(win_expl_idx)
	add a,a
	add a,a
	add a,28
	ld b,4
.hide_done:
	ld (win_tmp),a
	push bc
	ld bc,#215B
	out (c),a
	xor a
	ld bc,#245B
	out (c),a
	pop bc
	ld a,(win_tmp)
	inc a
	djnz .hide_done
	ret

win_mega_rows:
	defw 204,244,284,324,364,404,444	; (5 + row) * 40 + 4, avoids CPC panel rows 0-4
win_hero_rows:
	defw 524,564,604,644,684,724,764	; (13 + row) * 40 + 4
win_expl_table:
	; 3 slots * 4 quadrants: index, X, Y, ATTR (visible=4). Filled by spawn.
	db 28,0,0,0
	db 29,0,0,0
	db 30,0,0,0
	db 31,0,0,0
	db 32,0,0,0
	db 33,0,0,0
	db 34,0,0,0
	db 35,0,0,0
	db 36,0,0,0
	db 37,0,0,0
	db 38,0,0,0
	db 39,0,0,0
win_step:	db 0
win_explode_frame:	db 0
win_expl_idx:	db 0
win_eframe0:	db 10
win_eframe1:	db 10
win_eframe2:	db 10
win_spawn_t:	db 0
win_spawn_slot:	db 0
win_spawn_x:	db 0
win_spawn_y:	db 0
win_rng:	dw 1
win_tmp:	db 0
win_col:	db 0
win_spr_idx:	db 0
win_quad_cnt:	db 0
win_key_free:	db 0
win_rel_cnt:	db 0
win_row_ptr:	dw 0
win_bit_ptr:	dw 0
win_attr_ptr:	dw 0

	include "build/assets/title_win_megahero.asmdata"

	savebin "build/title_bank7.bin", #C000, $-#C000
