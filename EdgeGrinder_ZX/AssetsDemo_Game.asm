; Edge Grinder streaming scroll + player movement prototype, 50 Hz.
;
; Background: 1 ZX pixel per 50 Hz interrupt, same horizontal speed as the
; original CPC game (25 CPC px/s).  Layer-2 triple buffering with vblank
; commit (#1F5B): display screen = #135B bits 4:3, capture screen = #135B
; bit6 + #105B bit1.  Screens cycle 0 -> 1 -> 2 -> 0; the screen shown three
; steps ago misses the previous two 1-pixel columns and the current one, so
; all three are written before the commit.
;
; Player: original CPC movement rates converted to 50 Hz steps.  The CPC
; player moves 1 CPC pixel per 25 Hz game frame horizontally (2 ZX pixels =
; 1 ZX pixel per 50 Hz step) and 4 raster rows per game frame vertically
; (2 rows per 50 Hz step).  The seven original frames animate every fourth
; interrupt (12.5 Hz, as in the CPC game).  All 28 sprite patterns are
; uploaded once; a frame is shown by positioning its four quadrants and
; setting their ATTR visible bit, then committing via #2B5B.  The ship may
; cross the whole playfield horizontally, as in the Scorpion GMX version.
;
; Enemies: two CPC sprite banks are shown as a graphics test.  Patterns
; 28..47 hold original sprite ID 1 (frames 19..23, five-frame yo-yo), and
; 48..63 hold the complete four-frame cycle of ID 3 (frames 30..33).  Each
; frame is a 24x21 image split into four 16x16 quadrants, like the player.
;
; Input: Kempston joystick (#1F) or QAOP + Space / Sinclair 1 keys.
;   Kempston: bit0 right, bit1 left, bit2 down, bit3 up, bit4 fire.
;   Keyboard: Q up, A down, O left, P right, Space fire;
;             Sinclair 1: 6 left, 7 right, 8 down, 9 up, 0 fire.
;   The ship may cross the whole playfield horizontally (X 0..296) as in the
;   Scorpion GMX version; vertical range keeps the art inside rows 20..179.

	device ZXSPECTRUM128
	org #8000

; ---------------------------------------------------------------------------
; Page-5 data block, loaded by the second tape block at #6000 (see
; GameData.asm).  Bank 5 is fixed at #4000 on the 128K, so these tables stay
; readable while Layer-2 capture is active.
; ---------------------------------------------------------------------------
ENEMY_BASE_FRAMES	equ #6000	; 5 frames x 512 B, quadrant order TL,TR,BL,BR
TILE_CHAR_IDS		equ #6A00	; 256 tiles x 16 character IDs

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

	; Enemy art is not preloaded: each of the six enemy slots owns four
	; sprite patterns (28 + slot*4) and receives the base frame of its
	; sprite ID at spawn, one quadrant per interrupt, while the enemy is
	; still hidden (see enemy_upload_step).  This keeps the art correct for
	; every wave without keeping all 128 CPC frames in RAM.

	ld bc,#275B
	xor a				; transparent colour = palette index 0
	out (c),a
	ld bc,#2A5B
	ld a,1				; share palette window 1
	out (c),a

	; Player state: box top-left on the 320x240 output.  The converted
	; frame art is 24x21 pixels at offset 0,0 inside the 32x32 quadrant
	; box, so X=148, Y=109 puts it exactly in the screen centre.
	ld hl,148
	ld (player_x),hl
	ld a,109
	ld (player_y),a
	xor a
	ld (player_frame),a
	ld (anim_cnt),a
	ld (input_bits),a
	; Frame 0 visible, its four quadrants positioned at the centre.
	ld a,0
	ld b,#04			; visible, scale 1x
	call set_frame_sprites

	; Enemy slots: all free (X = 128), each owns patterns 28 + slot*4,
	; no art loaded yet (art index = #FF, upload state = 5).
	call init_enemy_slots

	; Wave pointer and the 25 Hz wave delay (1 = spawn on the first tick,
	; as in the CPC original).
	ld hl,wave_data
	ld (wave_ptr),hl
	ld a,1
	ld (wave_delay),a
	xor a
	ld (game_div),a

	ld bc,#205B
	ld a,#1B			; enable, transparent index, priority 3
	out (c),a
	ld bc,#2B5B
	out (c),c			; commit player and enemy positions on vblank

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

	; Main loop: one scroll step every 50 Hz interrupt.  Player input,
	; movement and animation are updated once per interrupt as well.
	ei
.main_loop:
	halt
	call read_input
	call player_tick		; movement and animation (no commit)
	call enemy_upload_step		; one art quadrant per interrupt
	call game_tick_25		; waves, enemy movement and drawing
	call commit_sprites		; latch sprite registers on the vblank
	call stream_step
	jr .main_loop

; ---------------------------------------------------------------------------
; Clear the 320x160 playfield of the current capture-target screen to colour
; index 0 (black).  The level is not drawn here: like the CPC original, the map
; streams in from the right edge as the scroll advances, so the game starts with
; a black sky, the panel and the player.  Display must be off.
; Leaves ring_x = 0; map_ptr stays at level_map (column 0).
; ---------------------------------------------------------------------------
init_clear_screen:
	; Zero the column buffer once, then write it 160 times, two ZX pixels
	; wide, which covers all 320 columns of the ring.
	ld hl,col_buf0
	ld b,160
	xor a
.zero_buf:
	ld (hl),a
	inc hl
	djnz .zero_buf
	ld hl,0
	ld (ring_x),hl
	ld a,160
	ld (fill_count),a
.column_loop:
	ld hl,(ring_x)
	ld (write_x),hl
	ld de,#D900			; #C000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,col_buf0
	call write_column_buf2
	; Advance ring position by 2 ZX pixels, wrapping at 320 (0x140).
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
	ld a,(fill_count)
	dec a
	ld (fill_count),a
	jr nz,.column_loop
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

; ---------------------------------------------------------------------------
; Read Kempston joystick or QAOP/Space/cursor keys.
; Result bits match Kempston: bit0 right, bit1 left, bit2 down, bit3 up,
; bit4 fire.  Keyboard keys are active low, so a zero bit means pressed.
; ---------------------------------------------------------------------------
read_input:
	xor a
	in a,(#1F)			; Kempston, port #001F
	and #1F
	jr nz,.store
	ld e,0
	; Q row #FBFE, bit0 = Q -> up
	ld bc,#FBFE
	in a,(c)
	bit 0,a
	jr nz,.no_q
	set 3,e
.no_q:
	; A row #FDFE, bit0 = A -> down
	ld bc,#FDFE
	in a,(c)
	bit 0,a
	jr nz,.no_a
	set 2,e
.no_a:
	; O/P row #DFFE, bit1 = O -> left, bit0 = P -> right
	ld bc,#DFFE
	in a,(c)
	bit 1,a
	jr nz,.no_o
	set 1,e
.no_o:
	bit 0,a
	jr nz,.no_p
	set 0,e
.no_p:
	; Space row #7FFE, bit0 = Space -> fire
	ld bc,#7FFE
	in a,(c)
	bit 0,a
	jr nz,.no_space
	set 4,e
.no_space:
	; Sinclair 1 joystick keys, row #EFFE: 6 left, 7 right, 8 down, 9 up,
	; 0 fire (bit4 = 6, bit3 = 7, bit2 = 8, bit1 = 9, bit0 = 0).
	ld bc,#EFFE
	in a,(c)
	bit 4,a
	jr nz,.no_s6
	set 1,e
.no_s6:
	bit 3,a
	jr nz,.no_s7
	set 0,e
.no_s7:
	bit 2,a
	jr nz,.no_s8
	set 2,e
.no_s8:
	bit 1,a
	jr nz,.no_s9
	set 3,e
.no_s9:
	bit 0,a
	jr nz,.no_s0
	set 4,e
.no_s0:
	ld a,e
.store:
	ld (input_bits),a
	ret

; ---------------------------------------------------------------------------
; Apply the original CPC movement rates at 50 Hz:
;   X: 1 ZX pixel per step (CPC 1 pixel per 25 Hz frame = 2 ZX pixels)
;   Y: 2 raster rows per step (CPC 4 rows per 25 Hz frame)
; The ship may cross the whole 320-pixel playfield as in the Scorpion GMX
; version (X 0..296, art 24 pixels wide), and vertically the 24x21 art is
; kept inside rows 20..179 of the 320x240 output (the 160-row playfield).
; ---------------------------------------------------------------------------
move_player:
	ld a,(input_bits)
	ld b,a
	bit 3,b				; up
	jr z,.no_up
	ld a,(player_y)
	cp 21				; keep the 24x21 art on row 20 or below
	jr c,.no_up
	sub 2
	ld (player_y),a
.no_up:
	bit 2,b				; down
	jr z,.no_down
	ld a,(player_y)
	cp 159				; art bottom must stay on row 179
	jr nc,.no_down
	add a,2
	ld (player_y),a
.no_down:
	bit 1,b				; left
	jr z,.no_left
	ld hl,(player_x)
	ld a,l
	or h
	jr z,.no_left			; already at the left edge
	dec hl
	ld (player_x),hl
.no_left:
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
	ld (player_x),hl
.no_right:
	ret

; ---------------------------------------------------------------------------
; Update movement, advance the animation every fourth interrupt (12.5 Hz,
; matching the CPC game) and commit the sprite table once per frame.
; ---------------------------------------------------------------------------
player_tick:
	call move_player
	ld a,(anim_cnt)
	inc a
	cp 4
	jr c,.no_anim
	xor a
	ld (anim_cnt),a
	ld a,(player_frame)
	ld (old_frame),a
	inc a
	cp 7
	jr c,.frame_ok
	xor a
.frame_ok:
	ld (player_frame),a
	; Hide the previous frame, then place and show the new one.
	ld a,(old_frame)
	ld b,0
	call set_frame_sprites
	ld a,(player_frame)
	ld b,#04
	call set_frame_sprites
	jr .done
.no_anim:
	ld (anim_cnt),a
	ld a,(player_frame)
	ld b,#04
	call set_frame_sprites
.done:
	ret

; ---------------------------------------------------------------------------
; Latch the sprite register file (pattern, X, Y, ATTR of all 64 sprites) on
; the next monitor vblank, so one frame never shows a half-updated table.
; ---------------------------------------------------------------------------
commit_sprites:
	ld bc,#2B5B
	out (c),c
	ret

; ---------------------------------------------------------------------------
; Position the four quadrants of a player frame at player_x/player_y and set
; their ATTR byte.  Input: A = frame 0..6, B = ATTR (bit2 visible, scale 0).
; Sprite index = frame*4 + quadrant; quadrant 0=TL, 1=TR, 2=BL, 3=BR.
; ---------------------------------------------------------------------------
set_frame_sprites:
	ld (spr_frame),a
	ld a,b
	ld (spr_attr),a
	ld a,(spr_frame)
	add a,a
	add a,a
	ld (spr_base),a
	ld d,4
	ld e,0
.quad_loop:
	ld a,(spr_base)
	add a,e
	ld bc,#215B
	out (c),a			; sprite index
	ld hl,(player_x)
	ld a,e
	and 1
	jr z,.x_base
	ld bc,16
	add hl,bc
.x_base:
	ld a,l
	ld bc,#225B
	out (c),a			; X low
	; X bit 8 lives in ATTR bit0.
	ld a,h
	and 1
	ld b,a
	ld a,(spr_attr)
	or b
	ld (spr_attr_q),a
	ld a,e
	and 2
	jr z,.y_base
	ld a,(player_y)
	add a,16
	jr .y_done
.y_base:
	ld a,(player_y)
.y_done:
	ld bc,#235B
	out (c),a			; Y low
	ld a,(spr_attr_q)
	ld bc,#245B
	out (c),a			; ATTR
	inc e
	dec d
	jr nz,.quad_loop
	ret

; ---------------------------------------------------------------------------
; Wave engine, ported from the original CPC ProcessWave / MoveSprites.
;
; Enemy slots (six, as in the CPC sprite table).  A slot is free when its X
; byte has bit 7 set (the CPC marks free slots with X = 128):
;   +0  X        CPC byte column (16 = left edge of the playfield)
;   +1  Y        CPC raster row (1:1 with the ZX playfield rows)
;   +2  move 1   low 3 bits = X step - 2, bits 7:3 = Y step - 8
;   +3  move 2   selected while the timer is above the rocker value
;   +4  rocker
;   +5  timer reset point
;   +6  sprite ID
;   +7  shield (unused until collisions exist)
;   +8  movement timer (+2 per 25 Hz tick, as the CPC does for 25 Hz)
;   +9  art index into ENEMY_BASE_FRAMES (#FF = no art for this ID)
;   +10 upload state: next quadrant to load, 4 = ready, 5 = no art
;   +11 pattern block = 28 + slot*4 (four sprite patterns per slot)
;   +12 non-zero while the slot's four quadrants are visible
;
; Sprite art is loaded per slot from the base frame of its sprite ID, one
; 128-byte quadrant per interrupt, while the slot is hidden.  The six slots
; therefore show six different enemies with correct art and no animation;
; per-ID animation frames need the spare pattern blocks (52..63) and are a
; later step.
; ---------------------------------------------------------------------------

; Initialise the six slot records: all free, blocks 28, 32, ... 48.
init_enemy_slots:
	ld ix,enemy_slots
	ld de,16
	ld b,6
	ld c,28
.loop:
	ld a,128
	ld (ix+0),a			; free marker
	xor a
	ld (ix+1),a
	ld (ix+2),a
	ld (ix+3),a
	ld (ix+4),a
	ld (ix+5),a
	ld (ix+6),a
	ld (ix+7),a
	ld (ix+8),a
	dec a
	ld (ix+9),a			; no art yet
	ld (ix+10),a			; upload state 5
	ld a,c
	ld (ix+11),a
	add a,4
	ld c,a
	xor a
	ld (ix+12),a			; hidden
	add ix,de
	djnz .loop
	ret

; ---------------------------------------------------------------------------
; 25 Hz game tick: waves, enemy movement, drawing.  The CPC main loop runs at
; 25 Hz, so the wave delay and the movement timer advance once per two
; interrupts.
; ---------------------------------------------------------------------------
game_tick_25:
	ld a,(game_div)
	xor 1
	ld (game_div),a
	ret nz
	call process_wave
	call move_enemies
	call draw_enemies
	ret

; ---------------------------------------------------------------------------
; Spawn enemies from the wave list.  WaveDelay counts down in 25 Hz ticks; at
; zero the next entry is spawned and the pointer advances to that entry's wait
; byte.  A wait of zero spawns the following entry in the same tick.  X = #FE
; marks the end of the list (the demo covers waves 1..4 and then loops).
; ---------------------------------------------------------------------------
process_wave:
	ld a,(wave_delay)
	dec a
	jr z,.spawn
	ld (wave_delay),a
	ret
.spawn:
	; Check the end marker before looking for a slot: with all slots busy the
	; "no slot" path skips 8 bytes, which would run past the end of the list.
	ld hl,(wave_ptr)
	ld a,(hl)
	cp #FE
	jr z,.restart
	call find_free_slot
	jr nc,.have_slot
	; No free slot: skip this entry but keep its wait value.
	ld hl,(wave_ptr)
	ld bc,8
	add hl,bc
	jr .read_wait
.have_slot:
	ld hl,(wave_ptr)
	ld a,(hl)
	cp #FE
	jr z,.restart
	ld (ix+0),a			; X
	inc hl
	ld a,(hl)
	ld (ix+1),a			; Y
	inc hl
	ld a,(hl)
	ld (ix+2),a			; move 1
	inc hl
	ld a,(hl)
	ld (ix+3),a			; move 2
	inc hl
	ld a,(hl)
	ld (ix+4),a			; rocker
	inc hl
	ld a,(hl)
	ld (ix+5),a			; timer reset
	inc hl
	ld a,(hl)
	inc hl
	push hl
	call setup_enemy		; sprite ID -> art index + upload start
	pop hl
	ld a,(hl)
	ld (ix+7),a			; shield
	inc hl
.read_wait:
	ld a,(hl)
	or a
	jr nz,.set_wait
	inc hl
	ld (wave_ptr),hl
	jr .spawn			; wait 0: next entry spawns now
.set_wait:
	inc hl
	ld (wave_ptr),hl
	ld (wave_delay),a
	ret
.restart:
	ld hl,wave_data
	ld (wave_ptr),hl
	ld a,72
	ld (wave_delay),a
	ret

; First free slot in IX; carry set when all six slots are occupied.
find_free_slot:
	ld ix,enemy_slots
	ld de,16
	ld b,6
.loop:
	ld a,(ix+0)
	rla				; carry = bit 7 (free)
	jr nc,.next
	or a				; clear carry: slot found
	ret
.next:
	add ix,de
	djnz .loop
	scf
	ret

; Input: A = sprite ID, IX = slot.  Stores the ID, clears the movement timer
; and starts loading the base frame of that ID into the slot's patterns.
setup_enemy:
	ld (ix+6),a
	push af
	xor a
	ld (ix+8),a			; movement timer
	pop af
	ld e,a
	ld d,0
	push hl
	ld hl,id_art_index
	add hl,de
	ld a,(hl)
	pop hl
	ld (ix+9),a			; art index, or #FF when unsupported
	cp #FF
	jr z,.no_art
	xor a
	ld (ix+10),a			; upload quadrant 0 next
	ret
.no_art:
	ld a,5
	ld (ix+10),a
	ret

; ---------------------------------------------------------------------------
; Move every active enemy.  The CPC increments the movement timer twice per
; 25 Hz frame, resets it when it passes the reset point, then uses move 2 if
; the rocker value is below the timer, move 1 otherwise.  X steps by
; (move & 7) - 2 CPC byte columns, Y by (move >> 3) - 8 raster rows.  Leaving
; the CPC bounds X 11..101 / Y 2..191 frees the slot.
; ---------------------------------------------------------------------------
move_enemies:
	ld ix,enemy_slots
	ld de,16
	ld b,6
.loop:
	bit 7,(ix+0)
	jr nz,.next
	ld a,(ix+8)
	add a,2
	ld (ix+8),a
	ld c,a
	ld a,(ix+5)
	cp c
	jr nc,.no_reset
	xor a
	ld (ix+8),a
	ld c,a
.no_reset:
	ld a,(ix+4)
	cp c
	jr c,.move2
	ld a,(ix+2)
	jr .have_move
.move2:
	ld a,(ix+3)
.have_move:
	ld (enemy_move),a
	and 7
	sub 2
	add a,(ix+0)
	ld (ix+0),a
	cp 11
	jr c,.remove
	cp 102
	jr nc,.remove
	ld a,(enemy_move)
	and #F8
	rrca
	rrca
	rrca
	sub 8
	add a,(ix+1)
	ld (ix+1),a
	cp 2
	jr c,.remove
	cp 192
	jr nc,.remove
	jr .next
.remove:
	xor a
	ld (ix+1),a			; Y = 0
	ld a,128
	ld (ix+0),a			; X = 128: slot free
.next:
	add ix,de
	djnz .loop
	ret

; ---------------------------------------------------------------------------
; Draw or hide all six slots.  Enemy X is a CPC byte column, so the ZX
; position is (X - 16) * 4 as a signed 9-bit value: 0..319 is on screen and
; clipped by the sprite layer at both edges, negative values (-20..-4 = 492..508)
; show the right-hand part of the art clipped at the left edge, and 320..340 is
; off the right edge (hidden).  Y is
; the CPC raster row plus 20, because the streamed playfield starts at
; viewport row 20.  A slot that is free, still loading art or off screen has
; its four quadrants made invisible.
; ---------------------------------------------------------------------------
draw_enemies:
	ld ix,enemy_slots
	ld b,6
.loop:
	push bc
	call draw_enemy_slot
	pop bc
	ld de,16
	add ix,de
	djnz .loop
	ret

draw_enemy_slot:
	bit 7,(ix+0)
	jp nz,.hide_slot
	ld a,(ix+10)
	cp 4
	jp nz,.hide_slot
	; Sprite X is 9-bit signed: d*4 in 0..319 is on screen (d = X_cpc - 16,
	; 0..85), negative d (11..15, i.e. -20..-4) becomes 492..508 = -20..-4
	; modulo 512, so the right-hand part of the art is clipped at the left
	; edge by the sprite layer.  320..340 (X_cpc 96..101) is off the right.
	ld a,(ix+0)
	sub 16
	ld l,a
	ld h,0
	bit 7,a
	jr z,.positive
	dec h				; sign-extend negative d
.positive:
	add hl,hl
	add hl,hl			; HL = d * 4, low 9 bits = sprite X
	ld a,h
	or a
	jr z,.x_ok			; 0..255
	cp 1
	jr nz,.x_ok			; 0xFF.. = negative, clipped on the left edge
	ld a,l
	cp 64
	jp nc,.hide_slot		; 320..340: off screen right
.x_ok:
	ld (enemy_px),hl
	ld a,(ix+1)
	add a,20
	ld (enemy_y),a
	xor a
	ld (enemy_q),a
.quad_loop:
	ld a,(ix+11)
	ld e,a
	ld a,(enemy_q)
	add a,e
	ld bc,#215B
	out (c),a			; sprite index = block + quadrant
	ld hl,(enemy_px)
	ld a,(enemy_q)
	and 1
	jr z,.x_done
	ld de,16
	add hl,de
.x_done:
	ld a,l
	ld bc,#225B
	out (c),a			; X low
	ld a,h
	and 1
	ld b,a
	ld a,#04			; visible, 1x scale
	or b
	ld (enemy_attr),a
	ld a,(enemy_q)
	and 2
	ld a,(enemy_y)
	jr z,.y_done
	add a,16
.y_done:
	ld bc,#235B
	out (c),a			; Y low
	ld a,(enemy_attr)
	ld bc,#245B
	out (c),a			; ATTR (X bit 8 + visible)
	ld a,(enemy_q)
	inc a
	ld (enemy_q),a
	cp 4
	jr nz,.quad_loop
	ld a,1
	ld (ix+12),a
	ret
.hide_slot:
	ld a,(ix+12)
	or a
	ret z				; already invisible
	xor a
	ld (enemy_q),a
.hide_loop:
	ld a,(ix+11)
	ld e,a
	ld a,(enemy_q)
	add a,e
	ld bc,#215B
	out (c),a
	ld bc,#245B
	xor a
	out (c),a			; ATTR = 0: hide
	ld a,(enemy_q)
	inc a
	ld (enemy_q),a
	cp 4
	jr nz,.hide_loop
	xor a
	ld (ix+12),a
	ret

; ---------------------------------------------------------------------------
; Load one quadrant (128 bytes) of pending enemy art per interrupt.  The slot
; stays hidden until all four quadrants are in place, so pattern RAM is only
; written while nothing shows it.  128 bytes cost about 5.2k T states, which
; fits the spare time of one 50 Hz interrupt.
; ---------------------------------------------------------------------------
enemy_upload_step:
	ld ix,enemy_slots
	ld b,6
.scan:
	ld a,(ix+10)
	cp 4
	jr nc,.next			; ready (4) or no art (5)
	call upload_quadrant
	ret
.next:
	ld de,16
	add ix,de
	djnz .scan
	ret

; Input: IX = slot.  Copies quadrant (IX+10) of art frame (IX+9) into pattern
; (IX+11) + quadrant of the sprite pattern RAM.
upload_quadrant:
	ld a,(ix+11)
	add a,(ix+10)
	ld bc,#215B
	out (c),a			; sprite/pattern index
	ld bc,#265B
	xor a
	out (c),a			; pattern byte offset 0
	; Source = ENEMY_BASE_FRAMES + (art*4 + quadrant) * 128
	ld a,(ix+9)
	add a,a
	add a,a
	add a,(ix+10)
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,ENEMY_BASE_FRAMES
	add hl,de
	; B is part of the port address, so count bytes in D.
	ld c,#5B
	ld b,#25
	ld d,128
.copy:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.copy
	inc (ix+10)
	ret

; ---------------------------------------------------------------------------
; Waves 1..4 of the original CPC wave list (9 bytes per enemy: X, Y, move 1,
; move 2, rocker, timer reset, sprite ID, shield, wait to next enemy in 25 Hz
; ticks).  ID 9 and ID 4 appear in wave 1, ID 1 in wave 2, ID 2 in wave 3 and
; ID 5 in wave 4; all five have art in the page-5 frame bank.  The list ends
; with the CPC end-of-game marker and is then replayed.
; ---------------------------------------------------------------------------
wave_data:
	defb 94,102,65,65,32,0,9,3,8		; wave 1
	defb 94,70,65,33,80,96,4,3,0
	defb 94,134,65,97,80,96,4,3,8
	defb 94,102,65,65,32,0,9,3,72
	defb 94,102,65,97,80,96,1,5,8		; wave 2
	defb 94,102,65,97,80,96,1,5,32
	defb 94,102,64,64,80,96,2,3,8		; wave 3
	defb 94,102,64,64,80,96,2,3,8
	defb 94,102,64,64,80,96,2,3,16
	defb 94,78,65,65,128,0,5,5,12		; wave 4
	defb 94,102,65,65,128,0,5,5,12
	defb 94,126,65,65,128,0,5,5,32
	defb #FE,0,0,0,0,0,0,0,0		; end of the demo list

; Sprite ID -> base-frame index in ENEMY_BASE_FRAMES (0..4), #FF = no art.
;   0 = ID 1 (frame 19), 1 = ID 2 (24), 2 = ID 4 (34), 3 = ID 5 (40),
;   4 = ID 9 (65).
id_art_index:
	db #FF, 0, 1, #FF, 2, 3, #FF, #FF, #FF, 4, #FF, #FF, #FF, #FF, #FF, #FF, #FF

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
	ld de,TILE_CHAR_IDS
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
; Player state and input.
player_x:	dw 148
player_y:	db 109
player_frame:	db 0
old_frame:	db 0
anim_cnt:	db 0
input_bits:	db 0
spr_frame:	db 0
spr_attr:	db 0
spr_base:	db 0
spr_attr_q:	db 0
; Wave engine state: six 16-byte enemy slot records (see the wave engine
; comment block) plus the wave pointer, delay and 25 Hz divider.
enemy_slots:	ds 96
wave_ptr:	dw wave_data
wave_delay:	db 1
game_div:	db 0
enemy_move:	db 0
enemy_px:	dw 0
enemy_y:	db 0
enemy_q:	db 0
enemy_attr:	db 0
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
; Read-only data used during streaming (below #C000).  The 256-tile character
; ID table lives in the page-5 block at TILE_CHAR_IDS (#6A00) to keep this
; section inside #8000..#BFFF; see GameData.asm.
; ---------------------------------------------------------------------------
game_palette:
	incbin "build/assets/game_palette_rrrgggbb.bin"
; 256 characters x 4 CPC pixel columns x 8 raster rows, RRRGGGBB bytes.
char_pixels:
	incbin "build/assets/char_pixels_8bpp.bin"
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
