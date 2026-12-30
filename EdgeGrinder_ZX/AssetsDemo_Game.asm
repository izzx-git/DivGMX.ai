; Edge Grinder streaming scroll + player movement prototype, 50 Hz.
;
; Background: 1 ZX pixel per 50 Hz interrupt, same horizontal speed as the
; original CPC game (25 CPC px/s).  Layer-2 double buffering with vblank
; commit (#1F5B): display screen = #135B bits 4:3, capture screen = #135B
; bit6 + #105B bit1.  Screens cycle 0 -> 1 -> 0; the screen captured two
; steps ago misses the previous 1-pixel column and the current one, so both
; are written before the commit.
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
PAGE4_VALUE		equ 20		; bank 4: explosions at #C000, enemy phase 0 at #D400
PAGE5_VALUE		equ 21		; fixed bank 5 holds explosions copied from bank 4
PAGE6_VALUE		equ 22		; bank 6 holds enemy animation phase 1
PAGE7_VALUE		equ 23		; bank 7 holds the original CPC title screen
PAGE0_VALUE		equ 16		; bank 0, 128K ROM selected
TITLE_ENTRY		equ #C000	; bank-7 title_entry (see TitleScreen.asm)
WIN_ENTRY		equ #E000	; bank-7 temporary win sequence (TitleScreen.asm)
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

ENEMY_PHASE0_BASE	equ #D400
ENEMY_PHASE1_BASE	equ #C000

start:
	di
	
	xor a
	ld hl,zero_col_buf
	ld b,160
.zero_col_init:
	ld (hl),a
	inc hl
	djnz .zero_col_init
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
	xor a
	out (c),a
	out (#FE),a

	; BASIC staged art in bank 4 so its display/system variables stayed safe.
	; Copy explosions to fixed bank 5 #4000 only. Do NOT copy enemy phase 0
	; over #6000..#7FFF: that area contains terrain/star history (#5400),
	; IM2 vector (#5BFF) and stack (#5FF0).
	ld bc,#7FFD
	ld a,PAGE4_VALUE
	out (c),a
	ld hl,#C000
	ld de,#4000
	ld bc,5120
	ldir
	ld bc,#7FFD
	ld a,PAGE0_VALUE
	out (c),a

	; Enemy phase 0 stays in bank 4 at #D400 (after explosions staging block).
	; Enemy phase 1 stays in bank 6 at #C000. Both are paged in only for upload.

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

	; Layer-2 geometry: wr_base = #0000, 320x240, main screen, scroll 0.
	; Use #0000 window (not #4000: conflicts with ZX bank 5 on this hardware;
	; not #C000: conflicts with paged data banks).
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	xor a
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

	; Install IM2 vector table in fixed bank 5 (#5B00..#5C00, I=#5B).
	; The ZX floating bus supplies an arbitrary low byte v during INT ACK;
	; the 16-bit vector word read at #5B00+v is always #5B5B. From #5B5B the CPU
	; runs 166 x LD E,E (opcode #5B, 4T each, flags untouched) through #5C00
	; and lands on JP music_isr at #5C01.
	ld hl,#5B00
	ld (hl),#5B
	ld de,#5B01
	ld bc,256
	ldir
	ld a,#C3
	ld (#5C01),a
	ld hl,music_isr
	ld (#5C02),hl
	ld a,high IM2_VECTOR
	ld i,a
	im 2

	; Original CPC title screen from bank 7, shown after the loading screen
	; and before the playfield is initialized. Layer 2 stays hidden until the
	; game is ready.
	ld bc,#7FFD
	ld a,PAGE7_VALUE
	out (c),a
	call TITLE_ENTRY

	; Title modified tilemap map/geometry. Restore game panel map and config.
	call restore_game_panel
	; Upload data is in bank 3 (paged next). L2 capture uses the #0000 window.
	ld bc,#7FFD
	ld a,PAGE3_VALUE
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

	; ---- Layer-2 streaming + double-buffer initialisation ----
	; Capture writes go through the #0000..#3FFF window (wr_base=#0000).
	; Writes to ROM addresses are still captured by mem_wr_stb.
	; Bank 2 is paged at #C000 because code/data live in that bank layout.
	; Avoid #4000 (conflicts with ZX bank 5 on this hardware).
	ld bc,#7FFD
	ld a,PAGE2_VALUE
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
	ld hl,level_map
	ld (map_ptr),hl
	ld bc,#205B
	ld a,#1B
	out (c),a
	call commit_sprites

	; Both screens now hold the initial 320-ZX-pixel black viewport at
	; scroll 0.  Start with screen 0 visible, step 0 captures screen 1.
	xor a
	ld (disp_scr),a
	ld (hist_count),a
	ld (zx_c),a
	ld hl,col_buf0
	ld (cur_buf),hl
	ld hl,col_buf1
	ld (prev_buf),hl

	; Single-screen: display and capture screen 0 (stable, no screen mismatch).
	ld a,#0D
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld a,#21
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

	; Game start: keep the ULA hidden (bank 5 holds explosions/stack, so
	; exposing it would show junk outside the Layer-2/tilemap crop) and turn
	; Layer-2 display on now that the playfield is ready.
	ld bc,#005B
	xor a
	out (c),a
	ld a,(ctrl_base)
	or #01
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#1F5B
	out (c),c

	; Main loop: 50 Hz scroll (1 ZX px/frame), 25 fps game logic.
	; Enemy uploads run every frame so animation stays smooth.  One 512-byte
	; pattern upload per 50 Hz frame is shared by explosions (priority),
	; grind art, panel and all six enemy phases.
	ei
.main_loop:
	halt
	ld a,(flow_req)
	or a
	jr z,.no_flow
	call flow_dispatch		; runs screens + full reset with clean SP, returns EI on
	jp .main_loop
.no_flow:
	xor a
	ld (upload_count),a
	call stream_step
	call read_input			; sample every 50 Hz frame
	call latch_fire			; latch short fire presses between 25 Hz ticks
	ld a,(game_div)
	xor 1
	ld (game_div),a
	jr nz,.scroll_only
	call enemy_upload_step		; priority: keep enemies visible/collidable
	call game_tick_25		; waves, enemy movement and drawing
	call player_tick		; movement/animation after enemy movement for collision fairness
	call update_panel
	call commit_sprites		; latch sprite registers on the vblank
	jr .main_loop
.scroll_only:
	call enemy_upload_step
	call commit_sprites
	jr .main_loop

; Copied to #5B5B by the IM2 table initialization above.
interrupt_handler_code:
	ei
	ret

; ---------------------------------------------------------------------------
; Handle an end-of-game flow request at a clean main-loop boundary (flow_req
; is checked right after HALT in .main_loop, so the call stack is balanced).
; Input: A = flow_req (1 = last life lost -> title only, EDGEA uninterrupted;
;                       2 = wave list finished alive -> WIN_ENTRY, then title).
; Returns via RET with flow_req=0, full game state reset, panel/L2/sprites
; restored, PAGE2_VALUE paged at #C000 and interrupts enabled.
; ---------------------------------------------------------------------------
flow_dispatch:
	; Entered via CALL from .main_loop (SP = #5FF0-2 with return address on
	; top). Do NOT reload SP here: the final RET must pop that return address.
	di
	push af
	xor a
	ld (flow_req),a
	pop af
	cp 2
	jr nz,.to_title
	; Never enter WIN_ENTRY if the ship was also killed on the last tick.
	ld a,(shield)
	bit 7,a
	jr nz,.to_title
	ld a,(lives)
	or a
	jr z,.to_title

	; Win path: MEGA HERO with WON4 (music_state 1->2), then title (2->1 via
	; MUSIC_PLAY_MAIN: single PLY_Stop -> #6600 -> PLY_Init), then new game.
	ld bc,#7FFD
	ld a,PAGE7_VALUE
	out (c),a
	call WIN_ENTRY			; returns with bank 7 and EI after key release
	di
	jr .show_title

.to_title:
	; Death path: straight to title. music_state is still 1, so MUSIC_PLAY_MAIN
	; inside TITLE_ENTRY is a no-op and EDGEA continues without PLY_Stop/PLY_Init.
	ld bc,#7FFD
	ld a,PAGE7_VALUE
	out (c),a
.show_title:
	call TITLE_ENTRY		; returns with bank 7, EI, key already released
	di
	call reset_game_state		; balanced calls, ends with EI; PAGE2 at #C000
	ret

; ---------------------------------------------------------------------------
; Full new-game reset (CPC Exit_Title equivalent), without re-showing the
; title and without touching music_state or high_score. Must be called with
; interrupts disabled and clean stack. Returns with EI enabled.
; ---------------------------------------------------------------------------
reset_game_state:
	; Lives, score (high_score is kept, as on CPC), dirty flags for panel.
	ld a,3
	ld (lives),a
	xor a
	ld (score),a
	ld (score+1),a
	ld (score+2),a
	ld a,1
	ld (panel_score_dirty),a
	ld (panel_lives_dirty),a

	; Ship position and animation state (CPC SpritesYXReset: X=29 bytes -> 52 ZX px,
	; Y=102 rows), same as initial boot.
	ld hl,52
	ld (player_x),hl
	ld a,102
	ld (player_y),a
	xor a
	ld (player_frame),a
	ld (old_frame),a
	ld (anim_cnt),a
	ld (input_bits),a
	ld (held),a
	ld (pressed),a
	ld (shield),a
	ld (slide_active),a
	ld (slide_score_tick),a
	ld (grind_frame_mask),a
	ld (player_frame_bit),a
	ld (player_upload_index),a
	ld (explosion_active),a
	ld (upload_count),a
	ld (star_phase),a
	ld (flow_req),a

	; Wave and map restart from the very beginning.
	ld hl,wave_data
	ld (wave_ptr),hl
	ld a,INITIAL_WAVE_DELAY
	ld (wave_delay),a
	xor a
	ld (game_div),a
	ld (enemy_move),a
	ld (enemy_anim_tick),a
	ld (enemy_anim_change),a
	ld hl,level_map
	ld (map_ptr),hl

	; Streamer state: column 0, scroll 0, ring 0, initial column buffers.
	xor a
	ld (disp_scr),a
	ld (target_scr),a
	ld (hist_count),a
	ld (zx_c),a
	ld (char_x),a
	ld (pat_off),a
	ld (fill_count),a
	ld hl,0
	ld (ring_x),hl
	ld (write_x),hl
	ld (prev_x),hl
	ld hl,col_buf0
	ld (cur_buf),hl
	ld hl,col_buf1
	ld (prev_buf),hl
	ld hl,enemy_slots
	ld (upload_cursor),hl

	; Clear all 96 enemy slot bytes (including +14 frame which init_enemy_slots
	; does not write), then initialise free slots.
	ld hl,enemy_slots
	ld de,enemy_slots+1
	ld bc,95
	ld (hl),0
	ldir
	call init_enemy_slots
	call remove_shot		; bullet_x=192, bullet_y=0
	xor a
	ld (bullet_fine),a
	call sync_ship_coords		; refresh ship_x/ship_y/fine_x from player_x/y

	; Zero terrain collision shadow (3200 bytes) and star history (#5400, 1600 B).
	ld hl,terrain_shadow
	ld de,terrain_shadow+1
	ld bc,3199
	ld (hl),0
	ldir
	ld hl,#5400
	ld de,#5401
	ld bc,1599
	ld (hl),0
	ldir

	; Restore normal player patterns 0..27 from bank 3 (grind art overwrites
	; pattern slots 0..27 and slide_active=0 alone does not reload all frames).
	ld bc,#7FFD
	ld a,PAGE3_VALUE
	out (c),a
	ld hl,player_patterns
	ld d,0
.rpat:
	ld bc,#215B
	ld a,d
	out (c),a
	ld bc,#265B
	xor a
	out (c),a
	ld bc,#255B
	ld e,128
.rbyte:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.rbyte
	inc d
	ld a,d
	cp 28
	jr c,.rpat

	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a

	; Layer-2 crop and geometry (identical to initial boot).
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

	; Clear both Layer-2 screens to black while display is off.
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	out (c),a
	ld a,#0C
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#135B
	ld a,#01
	out (c),a
	call init_clear_screen
	ld bc,#135B
	ld a,#41
	out (c),a
	call init_clear_screen

	; Single-screen mode (screen 0 visible, scroll 0), display still off until commit.
	ld a,#0D
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld a,#21
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a
	ld bc,#145B
	xor a
	out (c),a
	ld bc,#155B
	out (c),a
	ld bc,#1F5B
	out (c),c

	; Restore tilemap panel patterns 0..159, panel map and panel geometry.
	call restore_game_panel		; leaves PAGE2_VALUE at #C000 and #345B=#14

	; Draw fresh 000000 score (and preserved high_score) + 3 life markers now.
	xor a
	ld (upload_count),a
	call update_panel		; leaves PAGE0_VALUE at #C000
	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a
	ld bc,#345B
	ld a,#14
	out (c),a
	ld bc,#305B
	ld a,#13
	out (c),a
	ld bc,#3F5B
	out (c),c

	; Hide all sprite attributes (leftovers from win explosions/enemies/laser).
	ld bc,#2A5B
	ld a,1
	out (c),a			; share palette window 1
	ld bc,#275B
	xor a
	out (c),a			; transparent colour = palette index 0
	ld d,64
.hide_spr:
	dec d
	ld bc,#215B
	out (c),d
	ld b,#24
	xor a
	out (c),a
	ld a,d
	or a
	jr nz,.hide_spr

	; Player frame 0 visible at start position, stars placed, sprites committed.
	xor a
	ld b,#04
	call set_frame_sprites
	ld hl,0
	call draw_stars
	ld bc,#205B
	ld a,#1B
	out (c),a
	call commit_sprites

	; Keep ULA hidden and turn Layer-2 display on (identical to boot sequence).
	ld bc,#005B
	xor a
	out (c),a
	ld a,(ctrl_base)
	or #01
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld bc,#1F5B
	out (c),c
	ei
	ret

; ---------------------------------------------------------------------------
; Restore the game tilemap after the title screen has been displayed.
; Switches in bank 3 for panel_map and returns with bank 0 paged in.
; ---------------------------------------------------------------------------
restore_game_panel:
	ld bc,#7FFD
	ld a,PAGE3_VALUE
	out (c),a
	; Title/Mega Hero overwrite pattern slots 0..159 with composite patterns.
	; Restore original game panel patterns from bank 3 (#C000) before map.
	ld bc,#345B
	ld a,#02			; pattern RAM write mode
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	out (c),a
	ld bc,#3E5B
	ld hl,panel_patterns
	ld de,5120
.restore_pats:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.restore_pats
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
.restore_map:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.restore_map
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
	xor a
	out (c),a
	ld bc,#305B
	ld a,#13
	out (c),a
	ld bc,#3F5B
	out (c),c
	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a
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
	ld de,#1900			; #0000 + row 20 * 320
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
	; Single-buffer: always draw and display screen 0.
	xor a
	ld (disp_scr),a
	ld (target_scr),a
	ld a,#0D
	ld (ctrl_base),a
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	ld a,#21
	ld (l2_mode_val),a
	ld bc,#135B
	out (c),a

	; Fetch the map and build this pixel column from bank 1's #C000 tables.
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
	; With scroll_x = ring_x, viewport X reads SDRAM slot (X + ring_x) % 320.
	; The freshly built column enters at viewport X=319, i.e. SDRAM slot
	; (ring_x - 1) % 320; the slot at ring_x leaves at X=0 and is cleared
	; below.  Writing the new column at ring_x would be erased by that clear.
	ld hl,(ring_x)
	ld a,l
	or h
	jr nz,.not_wrap_col
	ld hl,320
.not_wrap_col:
	dec hl
	ld (write_x),hl
	call build_column
	call build_collision_column
	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a
	call sample_stars
	call write_hidden_columns
	; Advance ring position by 1 ZX pixel, wrapping at 320 (0x140).
	ld hl,(ring_x)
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
	; Clear the newly exposed left-edge column (old wrapped data) to avoid a
	; 1px vertical artefact strip.
	push hl
	ld de,#1900			; #0000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,zero_col_buf
	call write_column_buf1
	pop hl
	; Clear matching terrain-shadow column for that edge.
	ld hl,(ring_x)
	add hl,hl			; x * 2
	push hl
	add hl,hl
	add hl,hl			; x * 8
	pop de
	add hl,de			; x * 10
	ld de,terrain_shadow
	add hl,de
	xor a
	ld b,10
.clr_shadow_edge:
	ld (hl),a
	inc hl
	djnz .clr_shadow_edge

	; Publish the target screen as display screen (bits 4:3) and capture
	; screen (bit6) together with the new scroll; arm vblank commit.
	ld a,(target_scr)
	ld e,a
	ld d,0
	; Switch display to the freshly drawn target screen; capture stays on
	; the same target (harmless, next step will retarget capture anyway).
	ld a,(target_scr)
	and 1
	jr z,.show_scr0
	; target 1: display screen 1 (bits4:3=10), capture screen 1 (bit6=1)
	ld a,#69
	jr .show_mode_set
.show_scr0:
	; target 0: display screen 0 (bits4:3=00), capture screen 0 (bit6=0)
	ld a,#21
.show_mode_set:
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
	; Arm the commit twice so a write landing right on the monitor vblank
	; edge cannot be lost.  Safe with display=other-screen mode: a commit
	; caught in the next step still shows a fully drawn screen.
	ld bc,#1F5B
	out (c),c
	nop
	nop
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
; Apply the port's movement rates on each 25 Hz game tick:
;   X: 1 ZX pixel per step
;   Y: 2 raster rows per step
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
	cp 36				; rendered Y = logic Y - 10; -4 keeps top at row 20 or below
	jr c,.no_up
	sub 4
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
	sub 4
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
	cp 164				; +4 keeps rendered art bottom within the playfield
	jr nc,.no_down
	add a,4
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
	add a,4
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
	cp 4
	jr c,.no_left			; already at the left edge
	dec hl
	dec hl
	dec hl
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
	dec hl
	dec hl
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
	cp 36				; +4 stops at 296 = #128
	jr nc,.no_right
.x_ok:
	ld hl,(player_x)
	inc hl
	inc hl
	inc hl
	inc hl
	ld (player_test_x),hl
	ld de,27
	add hl,de			; candidate rightmost sprite pixel (X+4+23)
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
	inc hl
	inc hl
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
; Update movement and advance the animation every second 25 Hz game tick
; (12.5 Hz), preserving the original CPC animation rate after the 25 fps
; timing change. The sprite table is committed once per 50 Hz interrupt.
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
	; Temporary invulnerability: allow movement, no collisions.  Keep the
	; ship hidden during the 20-tick explosion (shield 50..31) so normal
	; player art never overlaps the fragments; blink afterwards.
	call move_player
	ld a,(shield)
	cp 31
	jr nc,.shield_hidden
	ld a,(anim_cnt)
	inc a
	cp 2
	jr c,.shield_anim_store
	xor a
.shield_anim_store:
	ld (anim_cnt),a
	jr nz,.shield_same_frame
	ld a,(player_frame)
	ld (old_frame),a
	inc a
	cp 7
	jr c,.shield_frame_store
	xor a
.shield_frame_store:
	ld (player_frame),a
	ld a,(old_frame)
	ld b,0
	call set_frame_sprites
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
.active:
	call move_player
	ld a,(shield)
	or a
	jr nz,.dead
	ld a,(slide_active)
	or a
	jr z,.no_slide_score
	ld a,(slide_score_tick)
	inc a
	and 7
	ld (slide_score_tick),a
	jr nz,.no_slide_score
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
	cp 2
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
	ld a,(upload_count)
	cp 1
	ret nc				; keep scroll timing stable; retry next tick
	inc a
	ld (upload_count),a
	; Hide the visible quadrants while their pattern bytes are rewritten.
	ld a,(player_frame)
	add a,a
	add a,a
	ld e,a
	ld d,4
.hide_q:
	ld bc,#215B
	out (c),e
	ld bc,#245B
	xor a
	out (c),a
	inc e
	dec d
	jr nz,.hide_q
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
	ld e,32			; 32 * 4 = 128 bytes; keep BC=#3E5B for OUT (C),A
.byte4:
	dup 4
	ld a,(hl)
	out (c),a
	inc hl
	edup
	dec e
	jr nz,.byte4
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
;   +9  art index 0..15 (phase 0 in bank 4 #D400, phase 1 in bank 6 #C000)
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
; 25 Hz game tick: waves, enemy movement, drawing and animation. The map
; scroll advances one ZX pixel on every 50 Hz interrupt, independently of the
; game tick, as in the CPC port. Enemy paths use only the wave-record
; deltas/timers, never player input or X/Y.
; ---------------------------------------------------------------------------
game_tick_25:
	call move_enemies
	call sync_ship_coords
	ld a,(shield)
	or a
	call z,hit_test_ship		; catch enemy moving into player this tick
	call combat_tick
	ld a,(shield)
	bit 7,a
	jr z,.alive
	xor a
	ld (slide_active),a
	call remove_shot
.alive:
	call draw_laser
	call draw_enemies
	ld hl,(ring_x)
	inc hl
	jp draw_stars

; ---------------------------------------------------------------------------
; Spawn enemies from the wave list.  WaveDelay counts down in 25 Hz ticks; at
; zero the next entry is spawned and the pointer advances to that entry's wait
; byte.  A wait of zero spawns the following entry in the same tick.  X = #FE
; marks the end of the full CPC list: with lives left it requests WIN_ENTRY
; via flow_req=2 (CPC SNEEndGame); with 0 lives no win is granted and waves
; stay parked while the game-over countdown finishes.
; ---------------------------------------------------------------------------
process_wave:
	ld a,(shield)
	bit 7,a
	ret nz				; death countdown active: park wave spawning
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
	jr z,.end_of_waves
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
	jr z,.end_of_waves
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
.end_of_waves:
	; CPC SNEEndGame: #FE reached with lives remaining -> win; Lives=0 -> do
	; not win (player_died already runs the shield=228 death countdown).
	ld a,(lives)
	or a
	ret z
	ld a,2
	ld (flow_req),a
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
; and marks phase-0 art as pending. Upload is deferred to enemy_upload_step so
; we never overwrite a still-visible reused slot's patterns mid-frame (garbage).
; Pending slots are hidden but still collide, so they cannot ghost through.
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
	ld a,(ix+12)
	or a
	ret z				; already hidden
	xor a
	ld (ix+12),a
	; Hide stale hardware quadrants from previous occupant.
	push hl
	ld a,(ix+11)
	ld l,a
	ld h,4
.hide_q:
	ld bc,#215B
	out (c),l
	ld bc,#245B
	xor a
	out (c),a
	inc l
	dec h
	jr nz,.hide_q
	pop hl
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
; Normal enemies toggle a 2-frame animation phase every 2 game ticks (12.5 Hz).
; ---------------------------------------------------------------------------
move_enemies:
	ld a,(enemy_anim_tick)
	inc a
	ld (enemy_anim_tick),a
	and 3				; phase change every 4 game ticks (6.25 Hz)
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
	ld a,(ix+13)
	or a
	jr z,.moving
	cp 20
	jp nc,.remove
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
	jr .move_timer_ready
.explosion_move:
	; Explosion fragments move every tick (CPC did not gate them by rocker).
	ld a,(ix+8)
	add a,2
	ld (ix+8),a
.move_timer_ready:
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
	push bc
	push de
	push hl
	push ix
	call post_move_enemy_hit
	pop ix
	pop hl
	pop de
	pop bc
	jr .next
.remove:
	push bc
	push de
	xor a
	ld (ix+13),a
	ld (ix+12),a			; no longer visible
	ld (ix+1),a			; Y = 0
	ld a,5
	ld (ix+10),a			; no art / slot free
	ld a,128
	ld (ix+0),a			; X = 128: slot free
	; Hide its quadrants unconditionally so no fragment/enemy can linger.
	ld a,(ix+11)
	ld e,a
	ld d,4
.hide_q:
	ld bc,#215B
	out (c),e
	ld bc,#245B
	xor a
	out (c),a
	inc e
	dec d
	jr nz,.hide_q
	pop de
	pop bc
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
	ret

draw_enemy_slot:
	bit 7,(ix+0)
	jp nz,.hide_slot
	; CPC strobe flash after a chipping hit: hide the slot while countdown
	; bit1 is set (2 ticks), then show it again for the remaining ticks.
	ld a,(ix+15)
	or a
	jr z,.no_hit_flash
	ld a,(ix+15)
	and 2
	jr nz,.hit_flash_hide
	dec (ix+15)
	jr .no_hit_flash
.hit_flash_hide:
	dec (ix+15)
	jp .hide_slot
.no_hit_flash:
	ld a,(ix+10)
	cp 4
	jr nz,.not_ready
	ld a,1
	ld (ix+12),a			; mark visible so hide_slot can clear it later
	jr .draw_visible
.not_ready:
	cp 3
	jp nz,.hide_slot		; no art / first-frame still loading
	ld a,(ix+12)
	or a
	jp z,.hide_slot			; never shown: wait for first full upload
	; phase swap: keep old frame visible while new one uploads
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
	jr c,.x_ok			; 256..319 are still on screen
	cp 85
	jp c,.hide_slot		; 320..340 (X_cpc 96..101): off screen right
	; 492..508 are negative d values and must stay visible at the left edge.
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
	ld a,(enemy_y)
	ld b,a
	ld a,(enemy_q)
	and 2
	jr z,.y_done
	ld a,b
	add a,16
	jr .y_store
.y_done:
	ld a,b
.y_store:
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
; Upload up to one complete frame per interrupt (shared budget with the
; player grind art and panel), rotating the slot cursor so all six
; enemy phases and all six explosion fragments stay current.  While any
; explosion is active it takes priority over normal phase uploads, so all six
; fragments complete their ten frames in 0.8 s without stalling.  Slots stay
; visible during routine phase uploads; setup_enemy, explode and .remove
; hide quadrants explicitly when a slot's role or pattern block changes.
; ---------------------------------------------------------------------------
enemy_upload_step:
	; Detect active player/explosion fragments before spending the budget.
	xor a
	ld (explosion_active),a
	ld ix,enemy_slots
	ld b,6
.check:
	ld a,(ix+13)
	or a
	jr z,.check_next
	ld a,1
	ld (explosion_active),a
	jr .checked
.check_next:
	ld de,16
	add ix,de
	djnz .check
.checked:
	ld b,6
	ld ix,(upload_cursor)
.scan:
	ld a,(upload_count)
	cp 1
	ret nc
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
	jr z,.next
	push bc
	call upload_explosion
	pop bc
	jr .next
.normal:
	ld a,(explosion_active)
	or a
	jr nz,.next			; player explosion has priority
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
	ld bc,#7FFD
	ld a,PAGE4_VALUE		; phase 0 staging lives in bank 4 at #D400
	out (c),a
	ld a,h
	add a,#D4
	ld h,a
.frame_ready:
	push bc
	call upload_frame
	pop bc
	ld bc,#7FFD
	ld a,PAGE2_VALUE
	out (c),a
.next:
	ld ix,(upload_cursor)
	djnz .scan
	ret

	include "Combat.asm"

; ---------------------------------------------------------------------------
; Full CPC wave list (201 entries and two #FE end-marker records).
; Reaching the first #FE with lives left sets flow_req=2 (win sequence).
; ---------------------------------------------------------------------------
wave_data:
	include "wave_full.asmdata"

; Sprite IDs 0..15 map directly to base-frame indices 0..15.

; hist_count = 0/1 limits how many previous columns exist.  With two
; screens the oldest one still misses only the previous column and the
; current one, so two 160-byte column writes per interrupt are enough.
write_hidden_columns:
	ld a,(hist_count)
	or a
	jr z,.current
	ld hl,(prev_x)
	ld de,#1900			; #0000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,(prev_buf)
	call write_column_buf1
.current:
	ld hl,(write_x)
	ld de,#1900			; #0000 + row 20 * 320
	add hl,de
	push hl
	pop ix
	ld hl,(cur_buf)
	call write_column_buf1
	ret

; ---------------------------------------------------------------------------
; Build the current 160-byte pixel column into (cur_buf) by copying eight
; bytes from each precomputed character block address with LDIR.
; ---------------------------------------------------------------------------
build_column:
	ld ix,char_addr_table
	ld de,(cur_buf)
	ld b,20
.char_row:
	push bc
	ld l,(ix+0)
	ld h,(ix+1)
	ld a,(pat_off)
	ld c,a
	ld b,0
	add hl,bc
	ld c,8
	ldir
	inc ix
	inc ix
	pop bc
	djnz .char_row
	ret

; Store every second raster row in a 1bpp circular terrain shadow.
; One column uses 10 bytes (80 samples); non-zero Layer-2 pixels are solid.
build_collision_column:
	ld hl,(write_x)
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
; Input: IX = CPU window address of row 0 (#1900 + slot, base #0000)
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
	; Window base is #0000: 16 KB page wraps at #4000.
	dup 16
	ld a,(de)
	inc de
	ld (hl),a
	add hl,bc
	bit 6,h
	call nz,.page_wrap
	edup
	pop af
	dec a
	jp nz,.row_loop
	ret
.page_wrap:
	push bc
	res 6,h				; wrap #4000..#7FFF -> #0000..#3FFF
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
	cp #40				; window base #0000: wrap at #4000
	jr c,.row_after_wrap
	call .page_wrap
.row_after_wrap:
	djnz .row_loop
	ret
.page_wrap:
	push bc
	ld bc,#C000			; subtract #4000 from IX
	add ix,bc
	ld a,(l2_ctrl)
	add a,#20			; next 16 KB capture page
	ld (l2_ctrl),a
	ld bc,#105B
	out (c),a
	pop bc
	ret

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

; Precompute the 20 base source addresses (char_pixels + charID*32) for
; char_x from col_tiles. Called once every eight ZX pixel columns; the
; per-column pat_off (0/8/16/24) is added when building the column.
build_char_table:
	ld iy,char_addr_table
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
	ld c,4				; four character rows per tile
.char_loop:
	ld a,(hl)
	push hl
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl			; charID * 32
	ld de,char_pixels
	add hl,de			; HL = base source address
	ld (iy+0),l
	ld (iy+1),h
	pop hl
	inc hl
	inc hl
	inc hl
	inc hl			; next character row
	inc iy
	inc iy
	dec c
	jr nz,.char_loop
	djnz .tile_loop
	ret

; ---------------------------------------------------------------------------
; Variables (kept in normal RAM at #8000+; capture writes use the #0000
; window, so this area is not touched by Layer-2 fill).
; ---------------------------------------------------------------------------
ring_x:		dw 0
write_x:	dw 0
prev_x:		dw 0
cur_buf:	dw col_buf0
prev_buf:	dw col_buf1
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
upload_count:	db 0
explosion_active:	db 0
star_phase:	db 0
slide_active:	db 0
slide_score_tick: db 0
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
flow_req:	db 0
enemy_move:	db 0
enemy_anim_tick: db 0
enemy_anim_change: db 0
enemy_px:	dw 0
enemy_y:	db 0
enemy_q:	db 0
enemy_attr:	db 0
col_tiles:	ds 5
char_addr_table:	ds 40	; 20 character source addresses
col_buf0:	ds 160
col_buf1:	ds 160
zero_col_buf:	ds 160
terrain_probe_x:	dw 0
terrain_probe_y:	db 0
terrain_probe_count: db 0
player_test_x:	dw 0
player_test_y:	db 0
; Capture ctrl0 base for screens 0..1: display enabled, capture enabled,
; level 1, page 0, bit1 = capture screen MSB (0 for both).
ctrl_stream_table:
	db #0D, #0D
; Mode byte for target screens 0..1: 320x240, transparent enable,
; display screen bits 4:3 = other (already drawn) screen,
; capture screen LSB bit6 = target screen.  This way a commit caught on
; the next step still shows a complete screen while capture follows target.
mode_stream_table:
	db #29, #61

; 320 columns x 80 samples, 1 bit per 2 raster rows. Updated while streaming.
terrain_shadow:
	ds 3200,0

; Main image, including wave data and mutable state, must fit in fixed bank 2
; and leave room for Arkos + music helpers/ISR before the #BF00/#BF10 stubs.
main_image_end:
	assert $ <= #B000

; ---------------------------------------------------------------------------
; Arkos Tracker 1 music player + IM2 ISR + track switch helpers in bank 2
; (#8000..#BFFF is always physical bank 2). Tracks are in fixed bank 5 at
; #6300 (WON4) and #6600 (EDGEA), so #7FFD is never touched by music code.
; Music state: 0 = silent/not started, 1 = EDGEA (title/gameplay), 2 = WON4 (win).
; ---------------------------------------------------------------------------
	include "ArkosPlayer.asm"

music_state:	db 0

; Both helpers are called with interrupts disabled (before EI) and return with
; interrupts still disabled; caller executes EI afterwards.
music_play_main_impl:
	di
	push af
	push bc
	push de
	push hl
	push ix
	push iy
	ld a,(music_state)
	cp 1
	jr z,.done
	call PLY_Stop
	ld de,#6600			; EDGEA at #6600 in fixed bank 5
	call PLY_Init
	ld a,1
	ld (music_state),a
.done:
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret

music_play_win_impl:
	di
	push af
	push bc
	push de
	push hl
	push ix
	push iy
	ld a,(music_state)
	cp 2
	jr z,.done
	call PLY_Stop
	ld de,#6300			; WON4 at #6300 in fixed bank 5
	call PLY_Init
	ld a,2
	ld (music_state),a
.done:
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret

; IM2 handler reached from #5C01 (JP music_isr) after the LD E,E slide.
music_isr:
	push af
	push bc
	push de
	push hl
	push ix
	push iy
	ex af,af'
	push af
	exx
	push bc
	push de
	push hl
	ld a,(music_state)
	or a
	call nz,PLY_Play
	pop hl
	pop de
	pop bc
	exx
	pop af
	ex af,af'
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ei
	ret

	assert $ <= #BF00

; Fixed entry stubs inside bank 2 (#BF00 / #BF10) callable from bank 7 screens.
	org #BF00
MUSIC_PLAY_MAIN:
	jp music_play_main_impl
	org #BF10
MUSIC_PLAY_WIN:
	jp music_play_win_impl
	assert $ <= #BF20

; Export the full 16 KiB bank-2 window (#8000..#BFFF = 64 sectors on TR-DOS).
	savebin "build/assets_demo_game.bin", #8000, #4000









