; Edge Grinder streaming scroll prototype, 1 ZX pixel per 50 Hz interrupt.
; Same horizontal speed as the 25 fps / 2-pixel version (50 ZX px/s = 25 CPC
; px/s), but with half-CPC-pixel temporal steps: scroll advances by one ZX
; pixel every frame, so a new map column is needed every 32 interrupts.
; Uses Layer-2 triple buffering with vblank-atomic commit (#1F5B):
;   display screen = #135B bits 4:3, capture screen = #135B bit6 + #105B bit1
; Screens cycle 0 -> 1 -> 2 -> 0.  At each step the free screen (last shown
; three steps ago) misses the previous two 1-pixel columns and the current
; one, so all three are written into it.  Scroll and display screen are then
; published together and committed at the next monitor vblank.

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
	ld a,#01			; 320x240 8bpp, screen 0 display/capture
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

	; ---- Layer-2 streaming + triple-buffer initialisation ----
	; Capture on, Layer 2 display off (bit0=0), level 1, page 0.
	ld a,#0C
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a

	; Fill screen 0 (capture screen 0: #105B bit1=0, #135B bit6=0).
	ld bc,#135B
	ld a,#01
	out (c),a
	call init_fill_screen

	; Fill screen 1 (capture screen 1: #105B bit1=0, #135B bit6=1).
	ld bc,#135B
	ld a,#41
	out (c),a
	call init_fill_screen

	; Fill screen 2 (capture screen 2: #105B bit1=1, #135B bit6=0).
	ld a,#0E
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#135B
	ld a,#01
	out (c),a
	call init_fill_screen

	; All three screens now hold the initial 320-ZX-pixel viewport at
	; scroll 0.  Start with screen 0 visible, step 0 will draw screen 1.
	xor a
	ld (disp_scr),a
	ld (hist_count),a
	ld (zx_c),a
	ld hl,col_buf0
	ld (cur_buf),hl
	ld hl,col_buf1
	ld (prev_buf),hl
	ld hl,col_buf2
	ld (prev2_buf),hl

	; Turn Layer-2 display on, keep capture enabled for screen 1.
	; Mode #61 = 320x240, transparent enable, capture screen 1 (bit6),
	; display screen 0 (bits 4:3 = 00).
	ld a,#0D
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld a,#61
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a
	ld bc,#1F5B
	out (c),c			; commit initial display state on vblank

	; Main loop: one scroll step every 50 Hz interrupt.
	ei
.main_loop:
	halt
	call stream_step
	jr .main_loop

; ---------------------------------------------------------------------------
; Fill the current capture-target screen with the initial 320x160 viewport,
; using the first 160 CPC pixel columns (10 map columns), each duplicated
; horizontally into 2 ZX pixels.  Display must be off.
; Leaves ring_x=0, map_ptr=column 10.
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
	; char_x = cur_c >> 2
	ld a,(cur_c)
	rrca
	rrca
	and 3
	ld (char_x),a
	call build_char_table
.write_phase:
	; pat_off = (cur_c & 3) * 8
	ld a,(cur_c)
	and 3
	add a,a
	add a,a
	add a,a
	ld (pat_off),a
	call build_column
	; Slot for this CPC pixel column is the current ring position, then
	; advance by 2 ZX pixels with wrap at 320 (0x140).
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
; Write the CPC pixel column as two adjacent ZX bytes per raster row.
	ld hl,(write_x)
	ld de,#D900			; #C000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	call write_column_buf2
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
; Stream one ZX pixel column (1 byte per row) into the next free Layer-2
; screen, then publish scroll and the next display screen in one vblank
; commit (#1F5B).
; zx_c = 0..31 is the ZX column position inside the current 16-CPC-pixel map
; column: character changes every 8 columns, CPC pixel every 2 columns, and a
; new 5-tile map column starts every 32 columns.
; ---------------------------------------------------------------------------
stream_step:
	; Pick the next screen (cycle 0 -> 1 -> 2 -> 0).  It becomes both the
	; capture target for this step and the display target after commit.
	ld a,(disp_scr)
	inc a
	cp 3
	jr c,.target_ok
	xor a
.target_ok:
	ld (disp_scr),a
	ld (target_scr),a

	; Route Layer-2 capture to the target screen.  Keep the previous
	; display bits in #135B for a possibly still-pending commit: only the
	; capture bit6 is changed here.
	ld e,a
	ld d,0
	ld hl,ctrl_stream_table
	add hl,de
	ld a,(hl)
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld a,(target_scr)
	and 1
	jr z,.cap_lsb0
	ld a,(l2_mode_val)
	or #40
	jr .cap_lsb_done
.cap_lsb0:
	ld a,(l2_mode_val)
	and #BF
.cap_lsb_done:
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a

	ld a,(zx_c)
	and 7
	jr nz,.table_ok
	ld a,(zx_c)
	or a
	call z,load_map_column
	; char_x = (zx_c >> 3) & 3
	ld a,(zx_c)
	srl a
	srl a
	srl a
	and 3
	ld (char_x),a
	call build_char_table
.table_ok:
	; pat_off = ((zx_c >> 1) & 3) * 8
	ld a,(zx_c)
	srl a
	and 3
	add a,a
	add a,a
	add a,a
	ld (pat_off),a
	call build_column
	; Current 1-pixel column replaces the ring slot at ring_x.
	ld hl,(ring_x)
	ld (write_x),hl
	call write_hidden_columns
	; Advance ring position by 1 ZX pixel, wrapping at 320 (0x140).
	ld hl,(write_x)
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

	; Rotate the three column buffers and remember the last two columns,
	; which the next target screen (used three steps ago) will miss.
	ld hl,(prev_buf)
	ld (tmp_buf),hl
	ld hl,(cur_buf)
	ld (prev_buf),hl
	ld hl,(prev2_buf)
	ld (cur_buf),hl
	ld hl,(tmp_buf)
	ld (prev2_buf),hl
	ld hl,(prev_x)
	ld (prev2_x),hl
	ld hl,(write_x)
	ld (prev_x),hl
	ld a,(hist_count)
	cp 2
	jr nc,.hist_ok
	inc a
	ld (hist_count),a
.hist_ok:

	; Publish the target screen as display screen (bits 4:3) and capture
	; screen (bit6) together with the new scroll; arm vblank commit.
	ld a,(target_scr)
	ld e,a
	ld d,0
	ld hl,mode_stream_table
	add hl,de
	ld a,(hl)
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a
	ld hl,(ring_x)
	ld bc,#145B
	ld a,l
	out (c),a			; scroll X low
	ld bc,#155B
	ld a,h
	out (c),a			; scroll X high
	ld bc,#1F5B
	out (c),c			; commit on next monitor vblank

	; Next ZX pixel column inside this map column.
	ld a,(zx_c)
	inc a
	and 31
	ld (zx_c),a
	ret

; Write the last two columns plus the current one into the target screen.
; hist_count = 0/1/2 limits how many previous columns exist.
write_hidden_columns:
	ld a,(hist_count)
	cp 2
	jr c,.skip_prev2
	ld hl,(prev2_x)
	ld de,#D900
	add hl,de
	push hl
	pop ix
	ld hl,(prev2_buf)
	call write_column_buf1
.skip_prev2:
	ld a,(hist_count)
	or a
	jr z,.current
	ld hl,(prev_x)
	ld de,#D900
	add hl,de
	push hl
	pop ix
	ld hl,(prev_buf)
	call write_column_buf1
.current:
	ld hl,(write_x)
	ld de,#D900
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	call write_column_buf1
	ret

; ---------------------------------------------------------------------------
; Build the current 160-byte pixel column into (cur_buf) using pat_off and
; char_table.
; ---------------------------------------------------------------------------
build_column:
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
; write_column_buf1: 1 ZX pixel wide (slot 0..319).
; write_column_buf2: 2 identical ZX pixels wide (used by init fill).
; Input: IX = CPU window address of row 0 (#D900 + slot)
;        HL = 160-byte column buffer, one byte per raster row
; Capture page resets to page 0 and advances on every 16 KB boundary.
; ---------------------------------------------------------------------------
write_column_buf1:
	ld de,320			; distance to next raster row
	ld a,(ctrl_base)
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld b,160
.row_loop:
	ld a,(hl)
	inc hl
	ld (ix+0),a
	add ix,de
	; A row can start at #FFFF; +320 then wraps the 16-bit address below
	; #C000 (new page offset 0..319), while addresses inside the capture
	; window are always #C000..#FFFF.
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

write_column_buf2:
	ld de,320			; distance to next raster row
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

; Build the 20-entry character ID table for char_x from col_tiles.
build_char_table:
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
prev2_x:	dw 0
cur_buf:	dw col_buf0
prev_buf:	dw col_buf1
prev2_buf:	dw col_buf2
tmp_buf:	dw 0
map_ptr:	dw level_map
ctrl_base:	db #0C
l2_ctrl:	db #0C
l2_mode_val:	db #61
disp_scr:	db 0
target_scr:	db 0
hist_count:	db 0
cur_c:		db 0
zx_c:		db 0
char_x:		db 0
pat_off:	db 0
rows_left:	db 0
fill_count:	db 0
col_tiles:	ds 5
char_table:	ds 20
col_buf0:	ds 160
col_buf1:	ds 160
col_buf2:	ds 160
; Capture ctrl0 base for screens 0..3: display enabled, capture enabled,
; level 1, page 0, bit1 = capture screen MSB.
ctrl_stream_table:
	db #0D, #0D, #0F, #0F
; Mode byte for display/capture screens 0..3: 320x240, transparent
; enable, display screen bits 4:3, capture screen LSB bit6.
mode_stream_table:
	db #21, #69, #31, #79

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
