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
; Patterns: player 0..27, six enemies/explosions 28..51, laser 52..53,
; stars 54..63. The disabled ULA bitmap caches the ten explosion frames
; (#4000..53FF); #5400..5A3F holds terrain samples for the ten stars.
;
; Input: Kempston joystick (#1F) or QAOP + Space / Sinclair 1 keys.
;   Kempston: bit0 right, bit1 left, bit2 down, bit3 up, bit4 fire.
;   Keyboard: Q up, A down, O left, P right, Space fire;
;             Sinclair 1: 6 left, 7 right, 8 down, 9 up, 0 fire.
;   The ship may cross the whole playfield horizontally (X 0..296) as in the
;   Scorpion GMX version; rendered sprite Y is offset 10 rows above CPC logic Y.

	device ZXSPECTRUM128
	org #8000

; ---------------------------------------------------------------------------
; Main code/state stays in fixed bank 2 below #C000. Runtime map tables are
; in bank 1, uploads in bank 3, and BASIC-safe art staging in bank 4.
; ---------------------------------------------------------------------------
PAGE1_VALUE		equ 17		; bank 1, 128K ROM selected
PAGE2_VALUE		equ 18		; bank 2, also fixed at #8000
PAGE3_VALUE		equ 19		; bank 3, 128K ROM selected
PAGE4_VALUE		equ 20		; bank 4, BASIC-safe staging for bank-5 art
PAGE5_VALUE		equ 21		; fixed bank 5 holds explosions and enemy phase 0
PAGE6_VALUE		equ 22		; bank 6 holds enemy animation phase 1
PAGE0_VALUE		equ 16		; bank 0, 128K ROM selected
SPRITE_Y_OFFSET	equ 10		; display adjustment; wave/collision coordinates stay CPC-native
INITIAL_WAVE_DELAY	equ 40		; CPC starts at 23; extra time lets the black map enter
IM2_VECTOR		equ #5BFF

; Bank-1 C000 window: palette + streaming tables (exact packed order).
game_palette		equ #C000
char_pixels		equ #C010
level_map		equ #E010
level_map_end		equ #E5CE
TILE_CHAR_IDS		equ #E5CE

; Bank-3 C000 window: panel, sprite upload data, stars and dynamic digits.
panel_patterns		equ #C000
panel_map		equ #D400
player_patterns	equ #D8B0
digit_patterns		equ #ECB0
life_on_left		equ #EDF0
life_on_right		equ #EE10
life_off		equ #EE30
player_grind_patterns	equ #EE50

ENEMY_BASE_FRAMES	equ #6000

start:
	di
	ld sp,#5FF0
	; BASIC has exited. Use bank 0 for the Layer-2 capture window.
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	; Shut off Layer-2 capture while the display and sprites are initialized.
	ld bc,#105B
	xor a
	out (c),a
	ld bc,#135B
	out (c),a
	; Disable ULA, sprites and tilemap while assets are uploaded.
	ld bc,#005B
	out (c),a
	out (#FE),a

	; BASIC staged art in bank 4 so its display/system variables stayed safe.
	; Copy explosions to fixed bank 5 #4000 and enemy phase 0 to #6000.
	; These must be two copies: #5400..#5A3F is the terrain/star history,
	; #5BFF is the IM2 vector and #5FF0 is the stack.
	ld bc,#7FFD
	ld a,PAGE4_VALUE
	out (c),a
	ld hl,#C000
	ld de,#4000
	ld bc,5120
	ldir
	ld hl,#C000+5120
	ld de,#6000
	ld bc,8192
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a

	; Enemy phase 1 remains in bank 6 and is paged in only during uploads.

	; Clear star history.
	ld hl,#5400
	ld de,#5401
	ld bc,1599
	ld (hl),0
	ldir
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

	; Panel/sprite upload data is staged in bank 3's #C000 window.
	ld bc,#7FFD
	ld a,PAGE3_VALUE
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
	; Game palette is part of the bank-1 runtime tables.
	ld bc,#7FFD
	ld a,PAGE1_VALUE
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
	ld bc,#7FFD
	ld a,PAGE3_VALUE
	out (c),a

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
	jr c,.player_pattern
	jr nz,.extra
	ld d,52
	jr .player_pattern
.extra:
	cp 64
	jr c,.player_pattern		; 52-53 laser + 54-63 stars from blob
	; Clear stale attributes if the program was loaded after another demo.
	ld d,64
.hide:
	dec d
	ld bc,#215B
	out (c),d
	ld b,#24
	xor a
	out (c),a
	ld a,d
	or a
	jr nz,.hide

	; Enemy art is not preloaded: each of the six enemy slots owns four
	; sprite patterns (28 + slot*4) and receives the current animation phase
	; of its sprite ID at spawn and on each phase change, one frame per
	; interrupt, while the enemy is still hidden (see enemy_upload_step).
	; This keeps the art correct for every wave without all 128 CPC frames.

	ld bc,#275B
	xor a				; transparent colour = palette index 0
	out (c),a
	ld bc,#2A5B
	ld a,1				; share palette window 1
	out (c),a

	; Player start matches CPC SpritesYXReset: X=29 bytes, Y=102 rows.
	; ZX X = (29 - 16) * 4 = 52. Y uses CPC row directly.
	ld hl,52
	ld (player_x),hl
	ld a,102
	ld (player_y),a
	xor a
	ld (player_frame),a
	ld (anim_cnt),a
	ld (input_bits),a
	; Frame 0 visible at the original left-side start position.
	ld a,0
	ld b,#04			; visible, scale 1x
	call set_frame_sprites

	; Enemy slots: all free (X = 128), each owns patterns 28 + slot*4,
	; no art loaded yet (art index = #FF, upload state = 5).
	call init_enemy_slots

	; The CPC value is 23; allow extra map-entry time from the black start.
	ld hl,wave_data
	ld (wave_ptr),hl
	ld a,INITIAL_WAVE_DELAY
	ld (wave_delay),a
	xor a
	ld (game_div),a

	ld hl,0
	call draw_stars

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
	; From here CPU writes through #C000..#FFFF must target bank 0.
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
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
	call init_clear_screen

	; Fill screen 1 (capture screen 1: #105B bit1=0, #135B bit6=1).
	ld bc,#135B
	ld a,#41
	out (c),a
	call init_clear_screen

	; Fill screen 2 (capture screen 2: #105B bit1=1, #135B bit6=0).
	ld a,#0E
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#135B
	ld a,#01
	out (c),a
	call init_clear_screen
	ld hl,level_map
	ld (map_ptr),hl
	ld bc,#205B
	ld a,#1B
	out (c),a
	call commit_sprites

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

	; Reassert the fixed panel after the first Layer-2 commit.
	ld bc,#305B
	ld a,#13
	out (c),a
	ld bc,#3F5B
	out (c),c

	; Install an IM2 vector and handler in fixed bank-5 memory below #C000.
	; The empty handler reenables interrupts; game timing still comes from HALT.
	ld hl,interrupt_handler
	ld (IM2_VECTOR),hl
	ld a,high IM2_VECTOR
	ld i,a
	im 2

	; Main loop: one scroll step every 50 Hz interrupt.  Player input,
	; movement and animation are updated once per interrupt as well.
	ei
.main_loop:
	halt
	call read_input
	call latch_fire
	call player_tick		; movement and animation (no commit)
	call game_tick_25		; waves, enemy movement and drawing
	call commit_sprites		; latch sprite registers on the vblank
	call stream_step
	jr .main_loop

interrupt_handler:
	ei
	ret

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

	; Fetch the map and build this pixel column from bank 1's #C000 tables.
	; Restore bank 0 before writing into the Layer-2 capture window.
	ld bc,#7FFD
	ld a,PAGE1_VALUE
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
	call build_collision_column
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	call sample_stars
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
; version (X 0..296). Logic Y remains CPC-native; rendered Y is shifted up 10.
; ---------------------------------------------------------------------------
move_player:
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
	ld a,(slide_active)
	or a
	ret nz
	; Keep grinding while any edge touches terrain, even without pushing into it.
	ld hl,(player_x)
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_yedge
	jr c,.set_slide
	ld hl,(player_x)
	ld a,(player_y)
	sub 10
	ld c,a
	call terrain_test_yedge
	jr c,.set_slide
	ld hl,(player_x)
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	jr c,.set_slide
	ld hl,(player_x)
	ld de,23
	add hl,de
	ld a,(player_y)
	sub 30
	ld c,a
	call terrain_test_xedge
	ret nc
.set_slide:
	ld a,1
	ld (slide_active),a
	ret

; ---------------------------------------------------------------------------
; Update movement, advance the animation every fourth interrupt (12.5 Hz,
; matching the CPC game) and commit the sprite table once per frame.
; ---------------------------------------------------------------------------
player_tick:
	ld a,(shield)
	bit 7,a
	jr z,.not_game_over
	; Game-over countdown: keep player hidden.
	ld a,(player_frame)
	ld b,0
	jp set_frame_sprites
.not_game_over:
	or a
	jr z,.active
	; Post-hit invulnerability: keep ship hidden until protection ends.
	ld a,(player_frame)
	ld b,0
	jp set_frame_sprites
.active:
	call move_player
	ld a,(shield)
	or a
	jr nz,.dead
	ld a,(slide_active)
	or a
	jr z,.no_slide_score
	ld hl,score
	ld a,1
	call add_score
.no_slide_score:
	; If the map scrolled into the player's centre, terrain contact kills.
	ld hl,(player_x)
	ld a,(player_y)
	sub 20				; middle row in the local Layer-2 playfield
	ld c,a
	call terrain_test_yedge
	jr nc,.background_safe
	call player_died
.dead:
	ld a,(player_frame)
	ld b,0
	jp set_frame_sprites
.background_safe:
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
	jr .show
.no_anim:
	ld (anim_cnt),a
.show:
	call sync_player_art
	ld a,(player_frame)
	ld b,#04
	jp set_frame_sprites

; Grind frames share pattern IDs 0..27 with the normal player. Track which
; frame slots currently contain grind art and swap only the displayed frame.
sync_player_art:
	ld a,(player_frame)
	ld e,a
	ld d,0
	ld hl,player_frame_bits
	add hl,de
	ld a,(hl)
	ld (player_frame_bit),a
	ld b,a
	ld a,(grind_frame_mask)
	and b
	jr z,.normal_slot
	ld a,(slide_active)
	or a
	ret nz				; grind frame is already resident
	jr .normal_source
.normal_slot:
	ld a,(slide_active)
	or a
	ret z				; normal frame is already resident
	ld hl,player_grind_patterns
	jr .source
.normal_source:
	ld hl,player_patterns
.source:
	ld a,(player_frame)
	add a,a
	add a,h
	ld h,a				; 512 bytes per CPC frame
	ld a,(player_frame)
	add a,a
	add a,a
	ld (player_upload_index),a
	ld bc,#7FFD
	ld a,PAGE3_VALUE
	out (c),a
	ld d,4
.quadrant:
	ld a,(player_upload_index)
	ld bc,#215B
	out (c),a
	ld bc,#265B
	xor a
	out (c),a
	ld bc,#255B
	ld e,128
.byte:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.byte
	ld a,(player_upload_index)
	inc a
	ld (player_upload_index),a
	dec d
	jr nz,.quadrant
	ld a,(slide_active)
	or a
	jr z,.clear_grind_bit
	ld a,(grind_frame_mask)
	ld b,a
	ld a,(player_frame_bit)
	or b
	ld (grind_frame_mask),a
	jr .restore_bank
.clear_grind_bit:
	ld a,(player_frame_bit)
	cpl
	ld b,a
	ld a,(grind_frame_mask)
	and b
	ld (grind_frame_mask),a
.restore_bank:
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	ret

player_frame_bits:
	db 1,2,4,8,16,32,64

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
	sub SPRITE_Y_OFFSET
	add a,16
	jr .y_done
.y_base:
	ld a,(player_y)
	sub SPRITE_Y_OFFSET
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
;   +7  shield
;   +8  movement timer (+2 per 25 Hz tick, as the CPC does for 25 Hz)
;   +9  art index into ENEMY_BASE_FRAMES (#FF = no art for this ID)
;   +10 upload state: 0 = pending, 4 = ready, 5 = no base art
;   +11 pattern block = 28 + slot*4 (four sprite patterns per slot)
;   +12 non-zero while the slot's four quadrants are visible
;   +13 explosion age (1..20), +14 requested frame, +15 hit flash
;
; Sprite art is loaded per slot from the base frame of its sprite ID, one
; 512-byte frame per interrupt, while the slot is hidden.  The six slots
; therefore show six different enemies. Explosions reuse the same slots.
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
	ld (ix+10),5
	ld a,c
	ld (ix+11),a
	add a,4
	ld c,a
	xor a
	ld (ix+12),a			; hidden
	ld (ix+13),a
	ld (ix+15),a
	add ix,de
	djnz .loop
	ret

; ---------------------------------------------------------------------------
; 25 Hz game tick: waves, enemy movement, drawing. The map scroll advances two
; ZX pixels in these two 50 Hz interrupts (= one CPC pixel per game tick).
; Enemy paths use only the wave-record deltas/timers, never player input or X/Y.
; ---------------------------------------------------------------------------
game_tick_25:
	ld a,(game_div)
	xor 1
	ld (game_div),a
	jp nz,enemy_upload_step
	call move_enemies
	call combat_tick
	ld a,(shield)
	bit 7,a
	jr z,.alive
	xor a
	ld (slide_active),a
	call remove_shot
	call draw_laser
	ld hl,(ring_x)
	inc hl
	call draw_stars
	jp enemy_upload_step
.alive:
	call draw_laser
	call draw_enemies
	call enemy_upload_step
	ld hl,(ring_x)
	inc hl
	jp draw_stars

; ---------------------------------------------------------------------------
; Spawn enemies from the wave list.  WaveDelay counts down in 25 Hz ticks; at
; zero the next entry is spawned and the pointer advances to that entry's wait
; byte.  A wait of zero spawns the following entry in the same tick.  X = #FE
; marks the end of the full CPC list (the demo restarts after the marker).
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
; and starts loading animation phase 0 of that ID into the slot's patterns.
; Wave data uses IDs 0..15 (CPC SpriteLookup order) -> frames 0..15.
setup_enemy:
	ld (ix+6),a
	push af
	xor a
	ld (ix+8),a			; movement timer
	ld (ix+13),a
	ld (ix+14),a			; animation phase (0/1) for normal enemies
	ld (ix+15),a
	pop af
	cp 16
	jr nc,.no_art
	ld (ix+9),a			; art index 0..15
	xor a
	ld (ix+10),a			; upload pending
	ret
.no_art:
	ld a,#FF
	ld (ix+9),a
	ld a,5
	ld (ix+10),a
	ret

; ---------------------------------------------------------------------------
; Move every active enemy using only its precomputed wave-record values.
; The CPC increments the movement timer twice per 25 Hz frame, resets it when
; it passes the reset point, then uses move 2 if the rocker is below the timer,
; move 1 otherwise. X steps by
; (move & 7) - 2 CPC byte columns, Y by (move >> 3) - 8 raster rows.  Leaving
; the CPC bounds X 11..101 / Y 2..191 frees the slot.
; Normal enemies toggle a 2-frame animation phase every 4 game ticks (12.5 Hz).
; ---------------------------------------------------------------------------
move_enemies:
	ld a,(enemy_anim_tick)
	inc a
	ld (enemy_anim_tick),a
	and 7
	ld a,0
	jr nz,.no_anim_tick
	inc a
.no_anim_tick:
	ld (enemy_anim_change),a
	ld ix,enemy_slots
	ld de,16
	ld b,6
.loop:
	bit 7,(ix+0)
	jp nz,.next
	ld (ix+15),0
	ld a,(ix+13)
	or a
	jr z,.moving
	cp 20
	jr nc,.remove
	srl a
	ld (ix+14),a
	inc (ix+13)
	jr .next_move
.moving:
	ld a,(enemy_anim_change)
	or a
	jr z,.next_move
	ld a,(ix+14)
	xor 1
	ld (ix+14),a
	ld a,3				; request upload of the other phase
	ld (ix+10),a
	; keep old frame visible while the new phase uploads
.next_move:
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
	ld (ix+13),a
	ld (ix+10),5
	ld (ix+1),a			; Y = 0
	ld a,128
	ld (ix+0),a			; X = 128: slot free
.next:
	add ix,de
	dec b
	jp nz,.loop
	ret

; ---------------------------------------------------------------------------
; Draw or hide all six slots.  Enemy X is a CPC byte column, so the ZX
; position is (X - 16) * 4 modulo 512: 0..319 is on screen and
; clipped by the sprite layer at both edges, negative values (-20..-4 = 492..508)
; show the right-hand part of the art clipped at the left edge, and 320..340 is
; off the right edge (hidden). Wave Y stays in CPC coordinates; hardware Y is
; shifted upward by SPRITE_Y_OFFSET. Movement/collision keep original values.
; A slot that is free, still loading art or off screen has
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
	call update_panel
	ret

draw_enemy_slot:
	bit 0,(ix+15)
	jp nz,.hide_slot
	bit 7,(ix+0)
	jp nz,.hide_slot
	ld a,(ix+10)
	cp 4
	jr z,.art_ready
	cp 3
	jp nz,.hide_slot		; no art / first-frame still loading
	ld a,(ix+12)
	or a
	jp z,.hide_slot			; never shown: wait for first full upload
	jr .draw_visible		; phase swap: keep old frame visible
.art_ready:
	ld a,(ix+12)
	or a
	jr nz,.draw_visible
	ld (ix+12),1			; first frame ready; show on next refresh
	jp .hide_slot
.draw_visible:
	; Sprite X wraps at 512: d*4 in 0..319 is on screen (d = X_cpc - 16,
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
	sub SPRITE_Y_OFFSET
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
; Upload at most one complete frame per interrupt. Newly spawned enemies
; can appear on the spawn tick instead of moving during four partial uploads.
; ---------------------------------------------------------------------------
enemy_upload_step:
	ld ix,(upload_cursor)
	ld b,6
.scan:
	push ix
	pop hl
	ld de,16
	add hl,de			; next slot address
	push hl
	ld de,enemy_slots+96
	or a
	sbc hl,de
	pop hl				; restore candidate next slot; flags are preserved
	jr c,.nowrap
	ld hl,enemy_slots
.nowrap:
	ld (upload_cursor),hl
	ld a,(ix+13)
	or a
	jr z,.normal
	ld a,(ix+14)
	cp (ix+9)
	jp nz,upload_explosion
	jr .next
.normal:
	ld a,(ix+10)
	cp 4
	jr nc,.next			; ready (4) or no art (5)
	ld a,(ix+9)			; art index 0..15
	add a,a
	ld h,a				; 512-byte frame stride in the high byte
	ld l,0
	ld a,(ix+14)			; animation phase 0/1
	or a
	jr z,.phase0
	ld bc,#7FFD
	ld a,PAGE6_VALUE		; phase 1 lives in bank 6's #C000 window
	out (c),a
	ld a,h
	add a,#C0
	ld h,a
	jr .frame_ready
.phase0:
	ld a,h
	add a,high ENEMY_BASE_FRAMES
	ld h,a
.frame_ready:
	call upload_frame
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a
	ret
.next:
	ld ix,(upload_cursor)
	djnz .scan
	ret

	include "Combat.asm"

; ---------------------------------------------------------------------------
; Full CPC wave list (201 entries and two end-marker records).
; Original ends with 254 bytes = game won.
; In this build the marker restarts the list.
; ---------------------------------------------------------------------------
wave_data:
	include "wave_full.asmdata"

; Sprite IDs 0..15 map directly to base-frame indices 0..15.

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

; Store every second raster row in a 1bpp circular terrain shadow.
; One column uses 10 bytes (80 samples); non-zero Layer-2 pixels are solid.
build_collision_column:
	ld hl,(ring_x)
	add hl,hl
					; x * 2
	push hl
	add hl,hl
	add hl,hl			; x * 8
	pop de				; x * 2
	add hl,de			; x * 10
	ld de,terrain_shadow
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	ld c,10
.group:
	ld d,0
	ld e,1
	ld b,8
.pixel:
	ld a,(hl)
	inc hl
	inc hl				; sample at 2-raster-row intervals
	or a
	jr z,.empty_pixel
	ld a,d
	or e
	ld d,a
.empty_pixel:
	sla e
	djnz .pixel
	ld (ix+0),d
	inc ix
	dec c
	jr nz,.group
	ret

; Input HL = screen X, C = logical playfield row. Return C if solid.
; ring_x is the currently displayed scroll offset, in ZX pixels.
terrain_hit:
	ld a,c
	cp 160
	jr nc,.empty
	ld de,(ring_x)
	add hl,de
	ld de,320
	or a
	sbc hl,de
	jr nc,.x_ready
	add hl,de
.x_ready:
	; Address = terrain_shadow + (physical X * 10) + (row / 16).
	push hl
	add hl,hl
					; x * 2
	push hl
	add hl,hl
	add hl,hl			; x * 8
	pop de
	add hl,de			; x * 10
	ld de,terrain_shadow
	add hl,de
	pop de
	ld a,c
	srl a
	srl a
	srl a
	srl a
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)
	ld d,a
	ld a,c
	srl a
	and 7
	ld b,a
	ld c,1
	ld a,b
	or a
	jr z,.mask_ready
.shift:
	sla c
	djnz .shift
.mask_ready:
	ld a,d
	and c
	jr z,.empty
	scf
	ret
.empty:
	or a
	ret

; Input HL = left X, C = logical row. Probe 5 points across the leading edge.
terrain_test_yedge:
	ld (terrain_probe_x),hl
	ld a,c
	ld (terrain_probe_y),a
	ld a,5
	ld (terrain_probe_count),a
.x_loop:
	ld hl,(terrain_probe_x)
	ld a,(terrain_probe_y)
	ld c,a
	call terrain_hit
	ret c
	ld a,(terrain_probe_count)
	dec a
	ld (terrain_probe_count),a
	jr z,.clear
	ld hl,(terrain_probe_x)
	cp 1
	ld de,6
	jr nz,.step
	ld de,5				; finish at rightmost pixel, X + 23
.step:
	add hl,de
	ld (terrain_probe_x),hl
	jr nz,.x_loop
.clear:
	or a
	ret

; Input HL = edge X, C = top row. Probe top, centre, and bottom sections.
terrain_test_xedge:
	ld (terrain_probe_x),hl
	ld a,c
	ld (terrain_probe_y),a
	ld a,5
	ld (terrain_probe_count),a
.y_loop:
	ld hl,(terrain_probe_x)
	ld a,(terrain_probe_y)
	ld c,a
	call terrain_hit
	ret c
	ld a,(terrain_probe_y)
	add a,5
	ld (terrain_probe_y),a
	ld a,(terrain_probe_count)
	dec a
	ld (terrain_probe_count),a
	jr nz,.y_loop
	or a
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
	ld a,(ctrl_base)
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ex de,hl
	push ix
	pop hl
	ld bc,320
	ld a,10
.row_loop:
	push af
	; Carry from the stride detects #FFFF -> next capture page.
	dup 16
	ld a,(de)
	inc de
	ld (hl),a
	add hl,bc
	call c,.page_wrap
	edup
	pop af
	dec a
	jr nz,.row_loop
	ret
.page_wrap:
	push bc
	set 7,h
	set 6,h
	ld a,(l2_ctrl)
	add a,#20			; next 16 KB capture page
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	pop bc
	ret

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
star_phase:	db 0
slide_active:	db 0
grind_frame_mask:	db 0
player_frame_bit:	db 0
player_upload_index:	db 0
panel_score_dirty: db 1
panel_lives_dirty: db 1
shield:		db 0
lives:		db 3
score:		db 0,0,0
high_score:	db 45,23,1	; CPC default 012345, stored low/mid/high base-100
ship_x:		db 0
ship_y:		db 0
fine_x:		db 0
bullet_x:	db 192
bullet_y:	db 0
bullet_fine:	db 0
held:		db 0
pressed:	db 0

; Wave engine state: six 16-byte enemy slot records (see the wave engine
; comment block) plus the wave pointer, delay and 25 Hz divider.
enemy_slots:	ds 96
upload_cursor:	dw enemy_slots
wave_ptr:	dw wave_data
wave_delay:	db 1
game_div:	db 0
enemy_move:	db 0
enemy_anim_tick: db 0
enemy_anim_change: db 0
enemy_px:	dw 0
enemy_y:	db 0
enemy_q:	db 0
enemy_attr:	db 0
col_tiles:	ds 5
char_table:	ds 20
col_buf0:	ds 160
col_buf1:	ds 160
col_buf2:	ds 160
terrain_probe_x:	dw 0
terrain_probe_y:	db 0
terrain_probe_count: db 0
player_test_x:	dw 0
player_test_y:	db 0
; Capture ctrl0 base for screens 0..3: display enabled, capture enabled,
; level 1, page 0, bit1 = capture screen MSB.
ctrl_stream_table:
	db #0D, #0D, #0F, #0F
; Mode byte for display/capture screens 0..3: 320x240, transparent
; enable, display screen bits 4:3, capture screen LSB bit6.
mode_stream_table:
	db #21, #69, #31, #79

; 320 columns x 80 samples, 1 bit per 2 raster rows. Updated while streaming.
terrain_shadow:
	ds 3200,0

; Main image, including wave data and mutable state, must fit in fixed bank 2.
main_image_end:
	assert $ < #C000


