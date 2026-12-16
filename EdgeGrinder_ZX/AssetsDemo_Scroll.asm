; Edge Grinder streaming scroll prototype for DivGMX.
; Layer 2 playfield 320x160 is filled from the original CPC level columns and
; scrolled left by one CPC pixel (two ZX pixels) per 25 fps game frame.
; Layer 2 double buffering with vblank-atomic commit: every frame is drawn
; into the hidden screen while the other screen stays visible; after drawing,
; display screen, capture screen and scroll are published together and the
; new state is committed on the next monitor vblank (#1F5B).  A screen that
; is not visible misses the previous and current 2-pixel column, so both
; columns are written into the hidden screen before the flip.
; The tilemap shows the original CPC fixed panel, and the player sprite is
; drawn by the hardware sprite layer.

	device ZXSPECTRUM128
	org #8000

start:
	di
	; Keep the stack below #C000: with Layer-2 capture enabled, CPU writes
	; inside #C000..#FFFF are captured into the Layer-2 screen.
	ld sp,#7F00
	; Disable ULA, sprites, Layer 2 and tilemap while assets are uploaded.
	ld bc,#005B
	xor a
	out (c),a
	ld bc,#205B
	out (c),a
	ld bc,#105B
	ld a,#08
	out (c),a
	ld bc,#305B
	xor a
	out (c),a

	; Layer-2 geometry: wr_base = #C000, 320x240, main screen, scroll 0.
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#01			; 320x240 8bpp, main display/capture
	out (c),a
	ld bc,#145B
	xor a
	out (c),a
	ld bc,#155B
	xor a
	out (c),a
	ld bc,#165B
	xor a
	out (c),a

	; Upload original CPC panel patterns to the tilemap pattern RAM.
	ld bc,#345B
	ld a,#02			; pattern RAM write mode
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3E5B
	ld hl,panel_patterns
	ld de,5120			; 160 8x8 patterns
.panel_patterns:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.panel_patterns

	; Pattern 255 is the blank tile used by the spacer and unused map rows.
	ld bc,#3C5B
	ld a,#E0
	out (c),a
	ld bc,#3D5B
	ld a,#1F
	out (c),a
	ld bc,#3E5B
	ld e,32
.blank:
	xor a
	out (c),a
	dec e
	jr nz,.blank

	; Upload the fixed panel tilemap (CPC geometry reads rows 1..4).
	ld bc,#345B
	xor a				; main map, map write mode
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3E5B
	ld hl,panel_map
	ld de,1200
.map:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.map

	; CPC palette window 1 in the global palette.
	ld bc,#285B
	ld a,16
	out (c),a
	ld bc,#295B
	ld hl,game_palette
	ld e,16
.palette:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.palette

	; Tilemap shows only the CPC panel: game Y=168..199.
	ld bc,#315B
	xor a
	out (c),a
	ld bc,#325B
	xor a
	out (c),a
	ld bc,#335B
	xor a
	out (c),a
	ld bc,#365B
	xor a
	out (c),a
	ld bc,#375B
	xor a
	out (c),a
	ld bc,#385B
	ld a,#3F
	out (c),a
	ld bc,#395B
	ld a,1
	out (c),a
	ld bc,#3A5B
	ld a,168
	out (c),a
	ld bc,#3B5B
	ld a,199
	out (c),a
	ld bc,#345B
	ld a,#14			; palette window 1 + CPC geometry, main map
	out (c),a
	ld bc,#355B
	xor a				; transparent palette index 0
	out (c),a

	; Upload the seven original CPC player frames (four 16x16 sprites each).
	ld hl,player_patterns
	ld d,0
.player_pattern:
	ld bc,#215B
	ld a,d
	out (c),a
	ld bc,#265B
	xor a
	out (c),a
	ld bc,#255B
	ld e,128
.player_pattern_byte:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.player_pattern_byte
	inc d
	ld a,d
	cp 28
	jr nz,.player_pattern
	ld bc,#275B
	xor a				; transparent colour = palette index 0
	out (c),a
	ld bc,#2A5B
	ld a,1				; share palette window 1
	out (c),a

	; Player frame 0, centered on the 320x240 output (24x22 pixels).
	ld hl,player_positions
	ld a,0
	ld d,4
.player_position:
	ld bc,#215B
	out (c),a
	push af
	ld bc,#225B
	ld a,(hl)
	inc hl
	out (c),a
	ld bc,#235B
	ld a,(hl)
	inc hl
	out (c),a
	ld bc,#245B
	ld a,#04			; visible, scale 1x
	out (c),a
	pop af
	inc a
	dec d
	jr nz,.player_position
	ld bc,#205B
	ld a,#1B			; enable, transparent index, priority 3
	out (c),a
	ld bc,#2B5B
	out (c),c			; commit player positions on vblank

	; Crop Layer 2 to the 320x160 playfield (rows 20..179 of 320x240).
	ld bc,#1C5B
	ld a,20
	out (c),a
	ld bc,#1D5B
	ld a,179
	out (c),a
	ld bc,#185B
	xor a
	out (c),a
	ld bc,#195B
	xor a
	out (c),a
	ld bc,#1A5B
	ld a,#3F
	out (c),a
	ld bc,#1B5B
	ld a,1
	out (c),a

	; Enable tilemap panel above Layer 2 (all uploads are finished).
	ld bc,#305B
	ld a,#13			; visible, transparent index 0, priority 2
	out (c),a
	ld bc,#3F5B
	out (c),c			; commit tilemap on vblank

	; ---- Layer-2 streaming + double-buffer initialisation ----
	; Capture on, Layer 2 display off (bit0=0), level 1, page 0.
	ld a,#0C
	ld (ctrl_base),a
	ld bc,#105B
	out (c),a

	; Fill main screen first (capture target bit6=0, display off).
	ld bc,#135B
	ld a,#01
	out (c),a
	call init_fill_screen

	; Fill shadow screen next (capture target bit6=1, display off).
	ld bc,#135B
	ld a,#41
	out (c),a
	call init_fill_screen

	; Both screens now hold the initial viewport at scroll 0.  Start with main
	; visible and shadow hidden (capture target), ready for frame 1 to draw into
	; shadow.  init_fill_screen leaves cur_c=0, ring_x=0, map_ptr=column 10.
	ld a,#41
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a
	xor a
	ld (prev_valid),a
	ld hl,col_buf0
	ld (cur_buf),hl
	ld hl,col_buf1
	ld (prev_buf),hl

	; Turn Layer-2 display on, keep capture enabled for streaming writes.
	; ctrl_base is also used for the per-column page resets, so its bit0
	; must stay set from now on.  Commit the initial display state on the
	; next monitor vblank.
	ld a,#0D
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#1F5B
	out (c),c

	; Main loop: one scroll step every second 50 Hz interrupt (25 fps).
	ei
.main_loop:
	halt
	halt
	call stream_step
	jr .main_loop

; ---------------------------------------------------------------------------
; Fill the current capture-target screen with the initial 320x160 viewport,
; using the first 160 CPC pixel columns (10 map columns).  Display must be off.
; Leaves cur_c=0, ring_x=0, map_ptr=column 10.
; ---------------------------------------------------------------------------
init_fill_screen:
	xor a
	ld (cur_c),a
	ld (char_x),a
	ld hl,0
	ld (ring_x),hl
	ld hl,level_map
	ld (map_ptr),hl
	ld a,160
	ld (fill_count),a
.init_loop:
	ld a,(cur_c)
	and 3
	jr nz,.write_phase
	ld a,(cur_c)
	or a
	call z,load_map_column
	call build_char_table
.write_phase:
	call build_column
	; Slot for this column is the current ring position, then advance by 2
	; with wrap at 320 (0x140).
	ld hl,(ring_x)
	ld (write_x),hl
	inc hl
	inc hl
	ld a,h
	cp 1
	jr nz,.store_ring
	ld a,l
	cp 64
	jr nz,.store_ring
	ld hl,0
.store_ring:
	ld (ring_x),hl
	; Write the 2-pixel-wide column into the current capture target.
	ld hl,(write_x)
	ld de,#D900			; #C000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	call write_column_buf
	ld a,(cur_c)
	inc a
	and 15
	ld (cur_c),a
	ld a,(fill_count)
	dec a
	ld (fill_count),a
	jr nz,.init_loop
	ret

; ---------------------------------------------------------------------------
; Stream one CPC pixel column (two ZX pixels) into the hidden Layer-2 screen,
; then publish scroll and swap the visible/capture screens.
; ---------------------------------------------------------------------------
stream_step:
	ld a,(cur_c)
	and 3
	jr nz,.write_phase
	; Every 4 pixels the character column changes; at c=0 a new map column
	; (five tile IDs) starts.
	ld a,(cur_c)
	or a
	call z,load_map_column
	call build_char_table
.write_phase:
	call build_column
	; Current 2-pixel column replaces the ring slot that is currently the
	; leftmost slot; it becomes the rightmost slot after the scroll step.
	ld hl,(ring_x)
	ld (write_x),hl
	call write_hidden_columns
	; Advance ring position by 2, wrapping at 320 (0x140).
	ld hl,(write_x)
	inc hl
	inc hl
	ld a,h
	cp 1
	jr nz,.store_ring
	ld a,l
	cp 64
	jr nz,.store_ring
	ld hl,0
.store_ring:
	ld (ring_x),hl
	; Publish new hardware scroll.
	ld bc,#145B
	ld a,l
	out (c),a			; scroll X low
	ld bc,#155B
	ld a,h
	out (c),a			; scroll X high
	; Remember current column as previous for the next hidden-screen update.
	ld hl,(cur_buf)
	ld de,(prev_buf)
	ld (cur_buf),de
	ld (prev_buf),hl
	ld hl,(write_x)
	ld (prev_x),hl
	ld a,1
	ld (prev_valid),a
	; Flip screens: toggle display bit3 and capture-target bit6 together.
	; Before the flip: visible=old, capture=hidden(drawn).  After: visible=drawn,
	; capture=old (which will be filled next frame).
	ld a,(l2_mode_val)
	xor #48
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a
	; Publish the new scroll, screen and registers together on the next
	; monitor vblank.
	ld bc,#1F5B
	out (c),c
	; Next CPC pixel column within this map column.
	ld a,(cur_c)
	inc a
	and 15
	ld (cur_c),a
	ret

; Write both the previous and current columns into the hidden screen.  A
; screen was last visible during the previous frame, so it misses exactly
; those two columns.
write_hidden_columns:
	ld a,(prev_valid)
	or a
	jr z,.current
	ld hl,(prev_x)
	ld de,#D900
	add hl,de
	push hl
	pop ix
	ld hl,(prev_buf)
	call write_column_buf
.current:
	ld hl,(write_x)
	ld de,#D900
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	call write_column_buf
	ret

; ---------------------------------------------------------------------------
; Build the current 160-byte pixel column into (cur_buf), one byte per raster
; row, from char_table and the current CPC pixel position (cur_c & 3).
; ---------------------------------------------------------------------------
build_column:
	ld a,(cur_c)
	and 3
	add a,a
	add a,a
	add a,a
	ld (pat_off),a
	ld de,(cur_buf)
	ld iy,char_table
	ld a,20
	ld (rows_left),a
.char_row:
	ld a,(iy+0)
	inc iy
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl				; charID * 32
	ld a,(pat_off)
	ld c,a
	ld b,0
	add hl,bc
	ld bc,char_pixels
	add hl,bc
	ld b,8
.row_loop:
	ld a,(hl)
	ld (de),a
	inc hl
	inc de
	djnz .row_loop
	ld a,(rows_left)
	dec a
	ld (rows_left),a
	jr nz,.char_row
	ret

; ---------------------------------------------------------------------------
; Write a 160-row column buffer into the current capture-target screen.
; Input: IX = CPU window address of row 0 (#D900 + ring slot)
;        HL = 160-byte column buffer, one byte per raster row
; Each byte is duplicated horizontally (CPC pixel -> two ZX pixels).
; Capture page resets to page 0 and advances on every 16 KB boundary.
; ---------------------------------------------------------------------------
write_column_buf:
	ld de,320			; distance to next raster row
	; Reset capture page to 0 with the current display flag/capture bit.
	ld a,(ctrl_base)
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld b,160
.row_loop:
	ld a,(hl)
	inc hl
	ld (ix+0),a
	ld (ix+1),a
	add ix,de
	; A row can start at #FFFE: the +1 access hits #FFFF, then adding 320
	; wraps the 16-bit address below #C000 (new page offset 0..319), while
	; an address inside the capture window is always #C000..#FFFF.
	ld a,ixh
	cp #C0
	jr c,.page_wrap
.row_after_wrap:
	djnz .row_loop
	ret
.page_wrap:
	push bc
	ld bc,#C000
	add ix,bc
	ld a,(l2_ctrl)
	add a,#20			; next 16 KB capture page
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	pop bc
	jr .row_after_wrap

; Load the next five tile IDs of the level into col_tiles.
load_map_column:
	ld hl,(map_ptr)
	ld de,level_map_end
	ld a,h
	cp d
	jr nz,.have_ptr
	ld a,l
	cp e
	jr nz,.have_ptr
	ld hl,level_map
.have_ptr:
	ld de,col_tiles
	ld b,5
.copy:
	ld a,(hl)
	ld (de),a
	inc hl
	inc de
	djnz .copy
	ld (map_ptr),hl
	ret

; Build the 20-entry character ID table for the current character X
; (char_x = cur_c >> 2) from col_tiles.
build_char_table:
	ld a,(cur_c)
	rrca
	rrca
	and 3
	ld (char_x),a
	ld iy,char_table
	ld ix,col_tiles
	ld b,5				; five tile rows per map column
.tile_loop:
	ld a,(ix+0)
	inc ix
	; HL = tile_char_ids + tile*16 + char_x
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,tile_char_ids
	add hl,de
	ld a,(char_x)
	ld e,a
	ld d,0
	add hl,de
	push bc
	ld b,4				; four character rows per tile
.char_loop:
	ld a,(hl)
	ld (iy+0),a
	inc iy
	inc hl
	inc hl
	inc hl
	inc hl
	djnz .char_loop
	pop bc
	djnz .tile_loop
	ret

; ---------------------------------------------------------------------------
; Variables (must stay below #C000: the Layer-2 capture overwrites RAM at
; #C000..#FFFF).
; ---------------------------------------------------------------------------
ring_x:		dw 0
write_x:	dw 0
prev_x:		dw 0
cur_buf:	dw col_buf0
prev_buf:	dw col_buf1
map_ptr:	dw level_map
ctrl_base:	db #0C
l2_ctrl:	db #0C
l2_mode_val:	db #41
cur_c:		db 0
char_x:		db 0
pat_off:	db 0
rows_left:	db 0
fill_count:	db 0
prev_valid:	db 0
col_tiles:	ds 5
char_table:	ds 20
col_buf0:	ds 160
col_buf1:	ds 160

; ---------------------------------------------------------------------------
; Read-only data used during streaming (below #C000).
; ---------------------------------------------------------------------------
game_palette:
	incbin "build/assets/game_palette_rrrgggbb.bin"
player_positions:
	db 148,109,164,109,148,125,164,125
; 256 characters x 4 CPC pixel columns x 8 raster rows, RRRGGGBB bytes.
char_pixels:
	incbin "build/assets/char_pixels_8bpp.bin"
; 256 tiles x 16 character IDs, layout [tile][charY*4+charX].
tile_char_ids:
	incbin "build/assets/tile_char_ids.bin"
; 294 map columns x 5 tile IDs.
level_map:
	incbin "build/assets/level_map_columns_5tiles.bin"
level_map_end:

; ---------------------------------------------------------------------------
; Upload-only data (read before the Layer-2 capture starts).
; ---------------------------------------------------------------------------
panel_patterns:
	incbin "build/assets/panel_patterns_4bpp.bin"
panel_map:
	incbin "build/assets/panel_map_40x30.bin"
player_patterns:
	incbin "build/assets/player_frames_hw_4sprite.bin"
