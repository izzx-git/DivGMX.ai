; ---------------------------------------------------------------------------
; DivGMX videocard layer 2 / sprite / tilemap test program
;
; Build:  build_tap.ps1 (uses sjasmplus.exe)
; Run:    load the generated l2spr.tap, or l2spr.bin at 0x8000
;
; Menu keys:
;   1  layer 2, 256x192, colour bars + white frame
;   2  layer 2, 320x240, vertical bars
;   3  layer 2, 256x192 content, scroll X/Y
;   4  layer 2, main/shadow screen toggle
;   5  sprites, 4bpp pattern + transparent colour + palette
;   6  sprites, move + wrap at the screen edge
;   7  sprites, horizontal/vertical mirror
;   8  sprites, rotate 90 degrees
;   9  sprites, scale 1/2/4/8
;   A  sprites, order + layer priority (ULA < layer 2 < sprites)
;   B  tiles, 40x30 map of solid colour tiles
;   C  tiles, scroll X/Y
;   D  tiles, main/shadow map toggle
;   E  tiles, crop window
;   F  all layers together
;   0  exit to BASIC
;   SPACE returns from any test to the menu
; ---------------------------------------------------------------------------

	device ZXSPECTRUM128
	org #8000

start:
	di
	call ula_on
	call spr_reset
	call l2_reset_regs
	call tile_reset
	call pal_init

; ---------------------------------------------------------------------------
; Menu
; ---------------------------------------------------------------------------
menu:
	call cls
	ld hl,msg_title
	call print
	ld hl,msg_menu
	call print
	ld hl,msg_help
	call print
.wait:
	call scan_key_nb
	or a
	jr z,.wait
	push af
	call wait_release
	pop af
	cp '1'
	jp z,test_l2_256
	cp '2'
	jp z,test_l2_320
	cp '3'
	jp z,test_l2_scroll
	cp '4'
	jp z,test_l2_swap
	cp '5'
	jp z,test_spr_pattern
	cp '6'
	jp z,test_spr_move
	cp '7'
	jp z,test_spr_mirror
	cp '8'
	jp z,test_spr_rotate
	cp '9'
	jp z,test_spr_scale
	cp 'A'
	jp z,test_spr_layers
	cp 'B'
	jp z,test_tile_grid
	cp 'C'
	jp z,test_tile_scroll
	cp 'D'
	jp z,test_tile_swap
	cp 'E'
	jp z,test_tile_crop
	cp 'F'
	jp z,test_all_layers
	cp 'G'
	jp z,test_spr_count
	cp 'H'
	jp z,test_spr_modes
	cp 'I'
	jp z,test_ula4
	cp 'J'
	jp z,test_ula_scroll
	cp 'K'
	jp z,test_ula_crop
	cp 'L'
	jp z,test_l2_16
	cp 'M'
	jp z,test_l2_diag
	cp 'N'
	jp z,test_l2_uniform
	cp 'O'
	jp z,test_ula4_shadow
	cp 'P'
	jp z,test_attr_crop
	cp 'Q'
	jp z,test_panel
	cp 'R'
	jp z,test_tile_uniform
	cp 'S'
	jp z,test_tile_same_patterns
	cp '0'
	jp z,exit_to_basic
	jp menu

exit_to_basic:
	call l2_off
	call spr_reset
	call tile_reset
	call ula_on
	ei
	ret

; ---------------------------------------------------------------------------
; Layer 2 tests
; ---------------------------------------------------------------------------

test_l2_256:
	call cls
	ld hl,msg_l2_256
	call print
	call delay_long
	call l2_reset_regs
	call l2_fill_256
	ld bc,#105B
	ld a,#09		; level 1, display on, capture off
	out (c),a
	call wait_space
	call l2_off
	jp menu

; Fill 256x192: 3 pages of 64 rows, palette bars per 32 pixels, white frame.
l2_fill_256:
	ld bc,#115B
	xor a
	out (c),a		; capture base low = 0
	ld bc,#125B
	ld a,#C0
	out (c),a		; capture base high = C0 -> 0xC000
	ld bc,#135B
	xor a
	out (c),a		; 256x192, main screen
	xor a
	ld (cur_page),a
.page:
	; CTRL = capture + level 1 + page << 5 (display off while filling)
	ld a,(cur_page)
	rlca
	rlca
	rlca
	rlca
	rlca
	or #0C
	ld bc,#105B
	out (c),a
	ld de,#C000
	ld b,64
.row:
	ld c,0
.col:
	; colour index = column / 32 (0..7)
	ld a,c
	rrca
	rrca
	rrca
	rrca
	rrca
	and 7
	; white pixels on the left and right screen edge
	ld a,c
	or a
	jr z,.edge
	cp 255
	jr z,.edge
	ld a,c
	rrca
	rrca
	rrca
	rrca
	rrca
	and 7
	ld hl,palette8
	add a,l
	ld l,a
	ld a,(hl)
	jr .put
.edge:
	ld a,#FF
.put:
	ld (de),a
	inc de
	inc c
	jr nz,.col
	djnz .row
	ld a,(cur_page)
	inc a
	ld (cur_page),a
	cp 3
	jr c,.page
	; white top row (page 0, 0xC000)
	ld bc,#105B
	ld a,#0C
	out (c),a
	ld hl,#C000
	ld b,0
	ld a,#FF
.top:
	ld (hl),a
	inc hl
	djnz .top
	; white bottom row (page 2, row 63 -> 0xFF00)
	ld bc,#105B
	ld a,#4C
	out (c),a
	ld hl,#FF00
	ld b,0
.bottom:
	ld (hl),a
	inc hl
	djnz .bottom
	ret

test_l2_320:
	call cls
	ld hl,msg_l2_320
	call print
	call delay_long
	call l2_reset_regs
	call l2_fill_320
	ld bc,#105B
	ld a,#09
	out (c),a
	call wait_space
	call l2_off
	jp menu

; Layer 2 main/shadow screen toggle.  Both screens are filled with different
; content using the capture-screen bit of #135B.
test_l2_swap:
	call cls
	ld hl,msg_l2_swap
	call print
	call delay_long
	call l2_reset_regs
	call l2_fill_256
	call l2_fill_shadow
	xor a
	ld (t_map),a
.loop:
	ld a,(t_map)
	xor 1
	ld (t_map),a
	call cls
	ld hl,msg_l2_swap
	call print
	ld a,(t_map)
	or a
	ld hl,msg_map_main
	jr z,.show
	ld hl,msg_map_shadow
.show:
	call print
	; 256x192, display screen = t_map, cropped below the text lines
	ld a,(t_map)
	rlca
	rlca
	rlca
	and #08
	ld bc,#135B
	out (c),a
	ld bc,#1C5B
	ld a,48
	out (c),a
	ld bc,#105B
	ld a,#09
	out (c),a
	call delay_long
	call scan_key_nb
	cp ' '
	jr nz,.loop
	call l2_reset_regs
	call ula_on
	jp menu

; Fill the shadow screen with 32-pixel magenta/green vertical stripes.
l2_fill_shadow:
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#40		; 256x192, capture to shadow screen
	out (c),a
	xor a
	ld (cur_page),a
.page:
	ld a,(cur_page)
	rlca
	rlca
	rlca
	rlca
	rlca
	or #4C			; capture, shadow screen, level 1
	ld bc,#105B
	out (c),a
	ld de,#C000
	ld b,64
.row:
	ld c,0
.col:
	ld a,c
	and #20
	jr z,.c1
	ld a,#E3			; magenta
	jr .put
.c1:
	ld a,#1C			; green
.put:
	ld (de),a
	inc de
	inc c
	jr nz,.col
	djnz .row
	ld a,(cur_page)
	inc a
	ld (cur_page),a
	cp 3
	jr c,.page
	ret

; Fill 320x240: 4 full 16 KB pages + 11264 bytes, 64-pixel vertical bars.
l2_fill_320:
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#01		; 320x240
	out (c),a
	xor a
	ld (cur_page),a
	ld (x_lo),a
	ld (x_hi),a
.page:
	ld a,(cur_page)
	rlca
	rlca
	rlca
	rlca
	rlca
	or #0C
	ld bc,#105B
	out (c),a
	ld de,#C000
	ld a,(cur_page)
	cp 4
	jr z,.last
	ld bc,#4000
	jr .fill
.last:
	ld bc,#2C00		; 11264 bytes in the fifth page
.fill:
	xor a
.byte:
	; colour index = x / 64 (0..4)
	ld a,(x_hi)
	or a
	jr nz,.bar4
	ld a,(x_lo)
	rrca
	rrca
	rrca
	rrca
	rrca
	rrca
	and 3
	jr .pal
.bar4:
	ld a,4
.pal:
	ld hl,palette5
	add a,l
	ld l,a
	ld a,(hl)
	ld (de),a
	inc de
	; x = (x + 1) mod 320
	ld a,(x_lo)
	inc a
	ld (x_lo),a
	jr nz,.nowrap
	ld a,(x_hi)
	inc a
	ld (x_hi),a
.nowrap:
	ld a,(x_hi)
	cp 1
	jr nz,.next
	ld a,(x_lo)
	cp 64
	jr nz,.next
	xor a
	ld (x_lo),a
	ld (x_hi),a
.next:
	dec bc
	ld a,b
	or c
	jr nz,.byte
	ld a,(cur_page)
	inc a
	ld (cur_page),a
	cp 5
	jr c,.page
	ret

test_l2_scroll:
	call cls
	ld hl,msg_l2_scroll
	call print
	call delay_long
	call l2_reset_regs
	call l2_fill_256
	ld bc,#105B
	ld a,#09
	out (c),a
	xor a
	ld (scroll_x),a
	ld (scroll_y),a
.loop:
	ld bc,#145B
	ld a,(scroll_x)
	out (c),a
	ld bc,#155B
	xor a
	out (c),a
	ld bc,#165B
	ld a,(scroll_y)
	out (c),a
	ld a,(scroll_x)
	inc a
	ld (scroll_x),a
	ld a,(scroll_y)
	inc a
	ld (scroll_y),a
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.loop
	; restore zero scroll and disable
	ld bc,#145B
	xor a
	out (c),a
	ld bc,#155B
	xor a
	out (c),a
	ld bc,#165B
	xor a
	out (c),a
	call l2_off
	jp menu

; ---------------------------------------------------------------------------
; Sprite tests
; ---------------------------------------------------------------------------

test_spr_pattern:
	call cls
	call bg_blue
	ld hl,msg_spr_pattern
	call print
	; sprite 0: "F" pattern, transparent colour 0
	ld a,0
	ld hl,pat_f
	call spr_upload
	ld bc,#275B
	xor a
	out (c),a		; transparent colour = 0
	ld bc,#205B
	ld a,#0B		; enable + transparency, level 1
	out (c),a
	ld a,0
	ld d,80
	ld e,60
	ld b,#04		; visible, scale 1
	call spr_set
	; sprite 1: solid red block, partially behind sprite 0
	ld a,1
	ld e,2			; palette colour 2 = red
	call spr_solid
	ld a,1
	ld d,88
	ld e,64
	ld b,#04
	call spr_set
	call wait_space
	call spr_reset
	jp menu

test_spr_move:
	call cls
	call bg_blue
	ld hl,msg_spr_move
	call print
	ld a,0
	ld hl,pat_f
	call spr_upload
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#0B
	out (c),a
	xor a
	ld (spr_x_lo),a
	ld (spr_x_hi),a
	ld a,40
	ld (spr_y_lo),a
	xor a
	ld (spr_y_hi),a
.loop:
	; index 0
	ld bc,#215B
	xor a
	out (c),a
	; X low, Y low
	ld bc,#225B
	ld a,(spr_x_lo)
	out (c),a
	ld bc,#235B
	ld a,(spr_y_lo)
	out (c),a
	; attr = X8 | Y8<<1 | visible
	ld a,(spr_x_hi)
	and 1
	ld e,a
	ld a,(spr_y_hi)
	and 1
	rlca
	or e
	or #04
	ld bc,#245B
	out (c),a
	; advance X, 9 bits, modulo 512
	ld a,(spr_x_lo)
	inc a
	ld (spr_x_lo),a
	jr nz,.no_x8
	ld a,(spr_x_hi)
	inc a
	and 1
	ld (spr_x_hi),a
.no_x8:
	; advance Y slowly
	ld a,(spr_y_lo)
	inc a
	ld (spr_y_lo),a
	jr nz,.no_y8
	ld a,(spr_y_hi)
	inc a
	and 1
	ld (spr_y_hi),a
.no_y8:
	ld bc,#2B5B
	out (c),c		; commit: new positions take effect at the next vblank
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.loop
	call spr_reset
	jp menu

test_spr_mirror:
	call cls
	call bg_blue
	ld hl,msg_spr_mirror
	call print
	ld a,0
	ld hl,pat_f
	call spr_upload
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#0B
	out (c),a
	; 0 normal, 1 hflip, 2 vflip, 3 both
	ld a,0
	ld d,50
	ld e,50
	ld b,#04
	call spr_set
	ld a,1
	ld d,130
	ld e,50
	ld b,#0C		; hflip
	call spr_set
	ld a,2
	ld d,50
	ld e,120
	ld b,#14		; vflip
	call spr_set
	ld a,3
	ld d,130
	ld e,120
	ld b,#1C		; hflip + vflip
	call spr_set
	call wait_space
	call spr_reset
	jp menu

test_spr_rotate:
	call cls
	call bg_blue
	ld hl,msg_spr_rotate
	call print
	ld a,0
	ld hl,pat_f
	call spr_upload
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#0B
	out (c),a
	ld a,0
	ld d,60
	ld e,80
	ld b,#04
	call spr_set
	ld a,1
	ld d,150
	ld e,80
	ld b,#24		; rotate 90
	call spr_set
	call wait_space
	call spr_reset
	jp menu

test_spr_scale:
	call cls
	call bg_blue
	ld hl,msg_spr_scale
	call print
	ld a,0
	ld hl,pat_f
	call spr_upload
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#0B
	out (c),a
	; scale 1, 2, 4 and 8
	ld a,0
	ld d,8
	ld e,40
	ld b,#04
	call spr_set
	ld a,1
	ld d,40
	ld e,40
	ld b,#44		; scale 2 (01 << 6)
	call spr_set
	ld a,2
	ld d,80
	ld e,40
	ld b,#84		; scale 4 (10 << 6)
	call spr_set
	ld a,3
	ld d,120
	ld e,40
	ld b,#C4		; scale 8 (11 << 6)
	call spr_set
	call wait_space
	call spr_reset
	jp menu

test_spr_layers:
	call cls
	call bg_blue
	ld hl,msg_spr_layers
	call print
	call delay_long
	; ULA visible at level 0, layer 2 test pattern at level 1,
	; sprites at level 2 with transparency.
	ld bc,#005B
	ld a,#01		; ULA visible, level 0
	out (c),a
	ld bc,#135B
	ld a,#80		; 256x192 test pattern, transparency off
	out (c),a
	ld bc,#105B
	ld a,#09		; layer 2 display on, level 1
	out (c),a
	; three overlapping solid sprites, 0 on top
	ld a,0
	ld e,2			; red
	call spr_solid
	ld a,1
	ld e,4			; green
	call spr_solid
	ld a,2
	ld e,1			; blue
	call spr_solid
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#13		; enable + transparency, level 2
	out (c),a
	ld a,0
	ld d,100
	ld e,80
	ld b,#04
	call spr_set
	ld a,1
	ld d,108
	ld e,88
	ld b,#04
	call spr_set
	ld a,2
	ld d,116
	ld e,96
	ld b,#04
	call spr_set
	call wait_space
	call spr_reset
	call l2_off
	call ula_on
	jp menu

; ---------------------------------------------------------------------------
; Tilemap tests
; ---------------------------------------------------------------------------

; Sprite count test: 1, 4, 8 ... 32 visible sprites, then back to 1.
; Each count hides the rest, so the sprite count changes cleanly each step.
test_spr_count:
	call cls
	call bg_blue
	ld hl,msg_spr_count
	call print
	ld bc,#275B
	xor a
	out (c),a		; transparent colour 0
	ld bc,#205B
	ld a,#13		; enable + transparency, level 2
	out (c),a
	xor a
	ld (t_i),a
.up:
	ld a,(t_i)
	ld hl,pat_f
	call spr_upload
	ld a,(t_i)
	inc a
	ld (t_i),a
	cp 32
	jr nz,.up
	ld a,1
	ld (t_cnt),a
.step:
	xor a
	ld (t_i),a
.draw:
	ld a,(t_i)
	ld hl,t_cnt
	cp (hl)
	jr c,.vis
	ld a,(t_i)
	ld d,0
	ld e,0
	ld b,0			; hidden
	call spr_set
	jr .next
.vis:
	ld a,(t_i)
	and 7
	ld c,a
	ld b,0
	ld hl,x_tab
	add hl,bc
	ld d,(hl)
	ld a,(t_i)
	srl a
	srl a
	srl a
	ld c,a
	ld b,0
	ld hl,y_tab
	add hl,bc
	ld e,(hl)
	ld a,(t_i)
	ld b,#04		; visible, scale 1
	call spr_set
.next:
	ld a,(t_i)
	inc a
	ld (t_i),a
	cp 32
	jr nz,.draw
	ld a,21
	ld (cur_row),a
	xor a
	ld (cur_col),a
	ld hl,msg_cnt_lbl
	call print
	ld a,(t_cnt)
	ld c,0
.tens:
	cp 10
	jr c,.ones
	sub 10
	inc c
	jr .tens
.ones:
	ld (t_col),a
	ld a,c
	or a
	jr z,.noten
	add a,'0'
	call putchar
.noten:
	ld a,(t_col)
	add a,'0'
	call putchar
	ld a,' '
	call putchar
	call putchar
	call putchar
	call delay_long
	call scan_key_nb
	cp ' '
	jr z,.exit
	ld a,(t_cnt)
	cp 32
	jr z,.wrap
	cp 1
	jr nz,.add
	ld a,4
	jr .store
.add:
	add a,4
	jr .store
.wrap:
	ld a,1
.store:
	ld (t_cnt),a
	jp .step
.exit:
	call wait_release
	call spr_reset
	jp menu

; Sprite mode check: one sprite per mode, pattern with four different
; quarters (top-left red, top-right green, bottom-left blue, bottom-right grey).
; Top row: normal, H mirror, V mirror, HV mirror, rotate 90.
; Bottom: scale 4 (left), scale 2 (middle), scale 8 (right, top).
test_spr_modes:
	call cls
	call bg_blue
	ld hl,msg_spr_modes
	call print
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#13
	out (c),a
	xor a
	ld (t_i),a
.up:
	ld a,(t_i)
	ld hl,pat_quad
	call spr_upload
	ld a,(t_i)
	inc a
	ld (t_i),a
	cp 8
	jr nz,.up
	ld a,0
	ld d,20
	ld e,40
	ld b,#04
	call spr_set
	ld a,1
	ld d,52
	ld e,40
	ld b,#0C
	call spr_set
	ld a,2
	ld d,84
	ld e,40
	ld b,#14
	call spr_set
	ld a,3
	ld d,116
	ld e,40
	ld b,#1C
	call spr_set
	ld a,4
	ld d,148
	ld e,40
	ld b,#24
	call spr_set
	ld a,5
	ld d,12
	ld e,96
	ld b,#84
	call spr_set
	ld a,6
	ld d,84
	ld e,96
	ld b,#44
	call spr_set
	ld a,7
	ld d,124
	ld e,60
	ld b,#C4
	call spr_set
	call wait_space
	call spr_reset
	jp menu

; ULA 128x96, 4 bits per pixel: 6144 bytes at 0x4000, 64 bytes per row,
; left pixel in the high nibble.  Colour = (column/4 + row/8) & 15, so the
; picture shows 16 colour bands that move down every 8 rows.
; Layer 2, 256x192, 16 colours (4 bits per pixel): 24576 bytes, 128 bytes
; per row, left pixel in the high nibble.  Colour = (column/8 + row/8) & 15.
; Rows 0..127 go to capture page 0, rows 128..191 to page 1.
test_l2_16:
	call l2_reset_regs
	ld bc,#115B
	xor a
	out (c),a		; capture base C000
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#02		; 256x192, 4 bits per pixel, main screen
	out (c),a
	xor a
	ld (t_row),a
	ld bc,#105B
	ld a,#0C		; capture, page 0, display off while filling
	out (c),a
	ld hl,#C000
.row:
	ld a,(t_row)
	cp 128
	jr nz,.nopage
	ld bc,#105B
	ld a,#2C		; capture, page 1
	out (c),a
	ld hl,#C000
.nopage:
	ld e,0
.byte:
	ld a,e
	srl a
	srl a
	srl a
	ld d,a
	ld a,(t_row)
	srl a
	srl a
	srl a
	add a,d
	and #0F
	ld d,a
	rlca
	rlca
	rlca
	rlca
	or d
	ld (hl),a
	inc hl
	inc e
	ld a,e
	cp 128
	jr nz,.byte
	ld a,(t_row)
	inc a
	ld (t_row),a
	cp 192
	jr nz,.row
	call delay_long		; let the capture FIFO drain before capture is switched off
	ld bc,#105B
	ld a,#09		; display on, level 1, capture off
	out (c),a
	ld bc,#135B
	xor a
	out (c),a
	call wait_space
	call l2_off
	jp menu

; Diagnostic for the 16-colour mode: every row has one solid colour,
; colour = row & 15, so a lost or misplaced page shows up as a wrong or
; noisy band at a known row number.  Same capture layout as test L.
test_l2_diag:
	call l2_reset_regs
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#02
	out (c),a
	xor a
	ld (t_row),a
	ld bc,#105B
	ld a,#0C
	out (c),a
	ld hl,#C000
.row:
	ld a,(t_row)
	cp 128
	jr nz,.nopage
	ld bc,#105B
	ld a,#2C
	out (c),a
	ld hl,#C000
.nopage:
	ld a,(t_row)
	and #0F
	ld d,a
	rlca
	rlca
	rlca
	rlca
	or d
	ld e,128
.byte:
	ld (hl),a
	inc hl
	dec e
	jr nz,.byte
	ld a,(t_row)
	inc a
	ld (t_row),a
	cp 192
	jr nz,.row
	call delay_long		; let the capture FIFO drain before capture is switched off
	ld bc,#105B
	ld a,#09
	out (c),a
	ld bc,#135B
	xor a
	out (c),a
	call wait_space
	call l2_off
	jp menu

; Diagnostic: the whole 16-colour screen is one colour (3, magenta).  Any
; band, half-screen split or noise shows a write or read problem.
test_l2_uniform:
	call l2_reset_regs
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#02
	out (c),a
	ld bc,#105B
	ld a,#0C
	out (c),a
	ld hl,#C000
	ld b,64
	ld a,#33
.p0:
	push bc
	ld b,0
.p0a:
	ld (hl),a
	inc hl
	djnz .p0a
	pop bc
	djnz .p0
	ld bc,#105B
	ld a,#2C
	out (c),a
	ld hl,#C000
	ld b,32
.p1:
	push bc
	ld b,0
.p1a:
	ld (hl),a
	inc hl
	djnz .p1a
	pop bc
	djnz .p1
	call delay_long
	ld bc,#105B
	ld a,#09
	out (c),a
	ld bc,#135B
	xor a
	out (c),a
	call wait_space
	call l2_off
	jp menu

; ULA 128x96 4 bits: main and shadow screen.  Main (page 5, 0x4000) gets the
; diagonal band pattern of test I; shadow (page 7 through 0xC000) gets solid
; colour 6.  Then #7FFD D3 flips the displayed screen once per second.
; No stack is used while page 7 is mapped at 0xC000.
test_ula4_shadow:
	ld bc,#015B
	ld a,#01
	out (c),a
	ld hl,#4000
	xor a
	ld (t_row),a
.mrow:
	ld e,0
.mbyte:
	ld a,e
	srl a
	srl a
	ld d,a
	ld a,(t_row)
	srl a
	srl a
	srl a
	add a,d
	and #0F
	ld d,a
	rlca
	rlca
	rlca
	rlca
	or d
	ld (hl),a
	inc hl
	inc e
	ld a,e
	cp 64
	jr nz,.mbyte
	ld a,(t_row)
	inc a
	ld (t_row),a
	cp 96
	jr nz,.mrow
	ld bc,#7FFD
	ld a,#07		; page 7 at 0xC000, display bit off
	out (c),a
	ld hl,#C000
	ld bc,6144
	ld a,#66
.shadow:
	ld (hl),a
	inc hl
	dec bc
	ld a,b
	or c
	ld a,#66
	jr nz,.shadow
	ld bc,#7FFD
	xor a
	out (c),a		; back to page 0 at 0xC000, main displayed
	xor a
	ld (t_map),a
.loop:
	ld a,(t_map)
	xor 1
	ld (t_map),a
	ld bc,#7FFD
	or a
	jr z,.main
	ld a,#08		; D3 = shadow screen
	out (c),a
	jr .wait
.main:
	xor a
	out (c),a
.wait:
	call delay_long
	call scan_key_nb
	cp ' '
	jr nz,.loop
	ld bc,#7FFD
	xor a
	out (c),a
	ld bc,#015B
	out (c),a
	call cls
	jp menu

; Attribute check for the crop bug: attribute row r (0..23) gets paper colour
; r & 7 on the whole screen.  First shown without crop, then cropped to
; 40..215 x 30..160.  Expected: horizontal bands 8 cell rows high, no change
; inside the crop window.
test_attr_crop:
	ld hl,#5800
	ld bc,768
.a:
	ld a,l
	and #E0
	rrca
	rrca
	ld (hl),a
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,.a
	call wait_space		; first picture: no crop, SPACE applies the crop
	ld bc,#055B
	ld a,40
	out (c),a
	ld bc,#065B
	xor a
	out (c),a
	ld bc,#075B
	ld a,215
	out (c),a
	ld bc,#085B
	xor a
	out (c),a
	ld bc,#095B
	ld a,30
	out (c),a
	ld bc,#0A5B
	ld a,160
	out (c),a
	call wait_space
	ld bc,#055B
	xor a
	out (c),a
	ld bc,#075B
	ld a,255
	out (c),a
	ld bc,#095B
	xor a
	out (c),a
	ld bc,#0A5B
	ld a,191
	out (c),a
	call cls
	jp menu

test_ula4:
	ld hl,#4000
	xor a
	ld (t_row),a
.row:
	ld e,0
.byte:
	ld a,e
	srl a
	srl a
	ld d,a
	ld a,(t_row)
	srl a
	srl a
	srl a
	add a,d
	and #0F
	ld d,a
	rlca
	rlca
	rlca
	rlca
	or d
	ld (hl),a
	inc hl
	inc e
	ld a,e
	cp 64
	jr nz,.byte
	ld a,(t_row)
	inc a
	ld (t_row),a
	cp 96
	jr nz,.row
	ld bc,#015B
	ld a,#01		; 128x96, 4 bits per pixel, palette window 0
	out (c),a
	call wait_space
	ld bc,#015B
	xor a
	out (c),a		; standard ULA screen again
	call cls
	jp menu

; ULA scroll: standard screen, X and Y move one pixel per step.
test_ula_scroll:
	call cls
	call bg_blue
	ld hl,msg_ula_scroll
	call print
	xor a
	ld (scroll_x),a
	ld (scroll_y),a
.loop:
	ld bc,#025B
	ld a,(scroll_x)
	out (c),a
	ld bc,#035B
	xor a
	out (c),a
	ld bc,#045B
	ld a,(scroll_y)
	out (c),a
	ld a,(scroll_x)
	inc a
	ld (scroll_x),a
	ld a,(scroll_y)
	inc a
	ld (scroll_y),a
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.loop
	ld bc,#025B
	xor a
	out (c),a
	ld bc,#035B
	xor a
	out (c),a
	ld bc,#045B
	xor a
	out (c),a
	jp menu

; ULA crop: viewport 40..215 x 30..160 (inclusive), outside shows the border.
test_ula_crop:
	call cls
	call bg_blue
	ld hl,msg_ula_crop
	call print
	ld bc,#055B
	ld a,40
	out (c),a
	ld bc,#065B
	xor a
	out (c),a
	ld bc,#075B
	ld a,215
	out (c),a
	ld bc,#085B
	xor a
	out (c),a
	ld bc,#095B
	ld a,30
	out (c),a
	ld bc,#0A5B
	ld a,160
	out (c),a
	call wait_space
	ld bc,#055B
	xor a
	out (c),a
	ld bc,#075B
	ld a,255
	out (c),a
	ld bc,#095B
	xor a
	out (c),a
	ld bc,#0A5B
	ld a,191
	out (c),a
	jp menu

; Diagnostic: every map entry is tile 5 and tile 5 is one solid colour.  A
; checker pattern or a split at a known row points at the map or pattern read.
test_tile_uniform:
	call tile_upload_patterns
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#345B
	xor a
	out (c),a
	ld bc,#3E5B
	ld de,1200
.fill:
	ld a,5
	out (c),a
	dec de
	ld a,d
	or e
	jr nz,.fill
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
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#345B
	ld a,#10
	out (c),a
	ld bc,#305B
	ld a,#11
	out (c),a
	ld bc,#3F5B
	out (c),c
	call wait_space
	call tile_reset
	jp menu

; Diagnostic S: load all 256 patterns with the same solid colour 5, then fill
; the map with tile index 5. This removes pattern-address/data variation as a
; possible cause of the horizontal bands seen in test R.
test_tile_same_patterns:
	call tile_reset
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
	ld de,8192
	ld a,#55			; both pixels = palette index 5
.pat:
	out (c),a
	dec de
	ld a,d
	or e
	ld a,#55
	jr nz,.pat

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
	ld de,1200
.map:
	ld a,5
	out (c),a
	dec de
	ld a,d
	or e
	jr nz,.map

	ld bc,#345B
	ld a,#10			; palette window 1, main map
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
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#305B
	ld a,#11			; display on, level 2
	out (c),a
	ld bc,#3F5B
	out (c),c
	call wait_space
	call tile_reset
	jp menu

; Edge Grinder geometry: centred 320x200 in the 320x240 tile window.
; Playfield = 160 lines (rows 0..19 of the game image), panel = 40 lines
; (rows 20..24). The CPC geometry bit in MODE enables the 20-line top offset
; and freezes the panel during both horizontal and vertical scroll.
test_panel:
	call tile_build
	ld bc,#3C5B
	ld a,#20		; map index 20*40 = 800 = 0x320
	out (c),a
	ld bc,#3D5B
	ld a,#03
	out (c),a
	ld bc,#345B
	xor a
	out (c),a		; main map, write map
	ld bc,#3E5B
	ld de,200
.panel:
	ld a,13
	out (c),a
	dec de
	ld a,d
	or e
	jr nz,.panel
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
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#345B
	ld a,#14		; palette window 1, CPC geometry, main map
	out (c),a
	ld bc,#305B
	ld a,#11		; display on, level 2
	out (c),a
	ld bc,#3F5B
	out (c),c		; commit
	xor a
	ld (scroll_y),a
.scroll:
	ld bc,#335B
	ld a,(scroll_y)
	out (c),a
	ld bc,#3F5B
	out (c),c
	ld a,(scroll_y)
	inc a
	cp 160
	jr c,.keep
	xor a
.keep:
	ld (scroll_y),a
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.scroll
	call tile_reset
	jp menu

test_tile_grid:
	call cls
	call bg_blue
	ld hl,msg_tile_grid
	call print
	call tile_build
	call tile_show
	call wait_space
	call tile_reset
	jp menu

test_tile_scroll:
	call cls
	call bg_blue
	ld hl,msg_tile_scroll
	call print
	call tile_build
	call tile_show
	xor a
	ld (scroll_x),a
	ld (scroll_y),a
.loop:
	ld bc,#315B
	ld a,(scroll_x)
	out (c),a
	ld bc,#325B
	xor a
	out (c),a
	ld bc,#335B
	ld a,(scroll_y)
	out (c),a
	ld a,(scroll_x)
	inc a
	ld (scroll_x),a
	ld a,(scroll_y)
	inc a
	ld (scroll_y),a
	ld bc,#3F5B
	out (c),c		; commit: new scroll at the next vblank
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.loop
	call tile_reset
	jp menu

test_tile_swap:
	xor a
	ld (t_map),a
.loop:
	ld a,(t_map)
	xor 1
	ld (t_map),a
	call cls
	call bg_blue
	ld hl,msg_tile_swap
	call print
	ld a,(t_map)
	or a
	ld hl,msg_map_main
	jr z,.show
	ld hl,msg_map_shadow
.show:
	call print
	call tile_show
	ld a,(t_map)
	or #10			; keep palette window 1
	ld bc,#345B
	out (c),a
	ld bc,#3F5B
	out (c),c		; commit: switch the displayed map at the next vblank
	call delay_long
	call scan_key_nb
	cp ' '
	jr nz,.loop
	call tile_reset
	jp menu

test_tile_crop:
	call cls
	call bg_blue
	ld hl,msg_tile_crop
	call print
	call tile_build
	call tile_show
	xor a
	ld (t_x),a
.loop:
	ld a,(t_x)
	ld bc,#365B
	out (c),a		; crop left low = x
	ld bc,#375B
	xor a
	out (c),a
	ld a,#3F
	ld hl,t_x
	sub (hl)		; right low = 0x3F - x
	ld e,a
	ld a,1
	sbc a,0			; right high = 1 - borrow
	ld d,a
	ld bc,#385B
	ld a,e
	out (c),a
	ld bc,#395B
	ld a,d
	out (c),a
	ld bc,#3F5B
	out (c),c		; commit the new crop at the next vblank
	ld a,(t_x)
	cp 160
	jr c,.inc
	xor a
	ld (t_x),a
	jr .next
.inc:
	inc a
	ld (t_x),a
.next:
	call delay
	call scan_key_nb
	cp ' '
	jr nz,.loop
	call tile_reset
	jp menu

test_all_layers:
	call cls
	ld hl,msg_all
	call print
	call delay_long
	call tile_build
	; layer 2: test pattern, 256x192, level 1, cropped below the text
	ld bc,#1C5B
	ld a,88
	out (c),a
	ld bc,#135B
	ld a,#80
	out (c),a
	ld bc,#105B
	ld a,#09
	out (c),a
	; tilemap: same crop, level 2
	call tile_show
	; sprites: level 3, on top of everything
	ld a,0
	ld e,2
	call spr_solid
	ld a,1
	ld e,4
	call spr_solid
	ld bc,#275B
	xor a
	out (c),a
	ld bc,#205B
	ld a,#1B		; enable + transparency, level 3
	out (c),a
	ld a,0
	ld d,100
	ld e,100
	ld b,#04
	call spr_set
	ld a,1
	ld d,110
	ld e,110
	ld b,#04
	call spr_set
	call wait_space
	call spr_reset
	call tile_reset
	call l2_off
	call ula_on
	jp menu

; ---------------------------------------------------------------------------
; Sprite helpers
; ---------------------------------------------------------------------------

; A = sprite index, HL = 128-byte 4bpp pattern (two pixels per byte,
; left pixel in bits 7:4)
spr_upload:
	ld (tmp_idx),a
	ld bc,#215B
	out (c),a
	ld bc,#265B
	xor a
	out (c),a		; pattern offset 0
	ld bc,#255B
	ld e,128
.up:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.up
	ret

; A = sprite index, E = colour index -> 128 identical bytes
spr_solid:
	ld (tmp_idx),a
	ld a,e
	and #0F
	ld d,a
	add a,a
	add a,a
	add a,a
	add a,a
	or d
	ld (tmp_col),a		; colour in both nibbles
	ld a,(tmp_idx)
	ld bc,#215B
	out (c),a
	ld bc,#265B
	xor a
	out (c),a
	ld bc,#255B
	ld e,128
	ld a,(tmp_col)
.loop:
	out (c),a
	dec e
	jr nz,.loop
	ret

; A = index, D = X low, E = Y low, B = attribute byte
spr_set:
	ld (tmp_idx),a
	ld a,b
	ld (tmp_attr),a
	ld a,(tmp_idx)
	ld bc,#215B
	out (c),a
	ld a,d
	ld bc,#225B
	out (c),a
	ld a,e
	ld bc,#235B
	out (c),a
	ld a,(tmp_attr)
	ld bc,#245B
	out (c),a
	ld bc,#2B5B
	out (c),c		; commit at the next vblank
	ret

spr_reset:
	ld bc,#205B
	xor a
	out (c),a		; disabled, level 0
	ld bc,#2A5B
	xor a
	out (c),a		; palette window 0
	ret

; ---------------------------------------------------------------------------
; Layer 2 helpers
; ---------------------------------------------------------------------------

l2_off:
	ld bc,#105B
	ld a,#08		; disabled, level 1
	out (c),a
	ret

l2_reset_regs:
	ld bc,#105B
	ld a,#08
	out (c),a
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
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
	ld bc,#175B
	xor a
	out (c),a
	ld bc,#185B
	xor a
	out (c),a
	ld bc,#195B
	xor a
	out (c),a
	ld bc,#1A5B
	ld a,#FF
	out (c),a
	ld bc,#1B5B
	ld a,#FF
	out (c),a
	ld bc,#1C5B
	xor a
	out (c),a
	ld bc,#1D5B
	ld a,#FF
	out (c),a
	ld bc,#135B
	xor a
	out (c),a
	ret

ula_on:
	ld bc,#005B
	ld a,#09		; visible, level 1
	out (c),a
	ret

; ---------------------------------------------------------------------------
; Palette helpers
; ---------------------------------------------------------------------------

; Program the global 256-entry palette: window 0 = entries 0..15 with
; pal16_a, window 1 = entries 16..31 with pal16_b.  Entry write auto-increments.
pal_init:
	ld bc,#285B
	xor a
	out (c),a		; palette index 0
	ld bc,#295B
	ld hl,pal_table
	ld e,32
.loop:
	ld a,(hl)
	out (c),a
	inc hl
	dec e
	jr nz,.loop
	ret

; ---------------------------------------------------------------------------
; Tilemap helpers
; ---------------------------------------------------------------------------

tile_reset:
	ld bc,#305B
	xor a
	out (c),a		; display off
	ld bc,#315B
	xor a
	out (c),a
	ld bc,#325B
	xor a
	out (c),a
	ld bc,#335B
	xor a
	out (c),a
	ld bc,#345B
	xor a
	out (c),a		; main map, writes to map, window 0
	ld bc,#355B
	xor a
	out (c),a
	ld bc,#365B
	xor a
	out (c),a
	ld bc,#375B
	xor a
	out (c),a
	ld bc,#385B
	ld a,#3F		; right = 319
	out (c),a
	ld bc,#395B
	ld a,1
	out (c),a
	ld bc,#3A5B
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3F5B
	out (c),c		; commit at the next vblank
	ret

; Display the tilemap at level 2 in the area below the text lines.
tile_show:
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
	ld a,88			; leave the top 11 text rows to the ULA
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#345B
	ld a,#10		; palette window 1, main map
	out (c),a
	ld bc,#305B
	ld a,#11		; display on, level 2
	out (c),a
	ld bc,#3F5B
	out (c),c		; commit at the next vblank
	ret

; Build the tile pattern and map memory used by the tile tests.
tile_build:
	call tile_upload_patterns
	call tile_map_main
	call tile_map_shadow
	ret

; 256 tiles, tile n = 32 bytes of colour index (n & 15).
tile_upload_patterns:
	ld bc,#345B
	ld a,#02		; write patterns
	out (c),a
	xor a
	ld (t_ptr),a
	ld (t_ptr+1),a
	ld (t_tile),a
.tile:
	ld bc,#3C5B
	ld a,(t_ptr)
	out (c),a
	ld bc,#3D5B
	ld a,(t_ptr+1)
	out (c),a
	ld a,(t_tile)
	and #0F
	ld d,a
	rlca
	rlca
	rlca
	rlca
	or d			; same colour in both nibbles (left, right pixel)
	ld (t_col),a
	ld bc,#3E5B
	ld e,32
.byte:
	ld a,(t_col)
	out (c),a
	dec e
	jr nz,.byte
	; pointer += 32
	ld a,(t_ptr)
	add a,32
	ld (t_ptr),a
	ld a,(t_ptr+1)
	adc a,0
	ld (t_ptr+1),a
	ld a,(t_tile)
	inc a
	ld (t_tile),a
	jr nz,.tile		; 256 tiles
	ret

; Main map: entry = (row + column) & 255, a diagonal colour gradient.
tile_map_main:
	ld bc,#345B
	xor a			; main map, write map, window 0
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3E5B
	xor a
	ld (t_base),a
	ld a,30
	ld (t_rows),a
.row:
	xor a
	ld (t_cols),a
.col:
	ld hl,t_base
	ld a,(t_cols)
	add a,(hl)
	out (c),a
	ld a,(t_cols)
	inc a
	ld (t_cols),a
	cp 40
	jr nz,.col
	ld hl,t_base
	inc (hl)
	ld a,(t_rows)
	dec a
	ld (t_rows),a
	jr nz,.row
	ret

; Shadow map: every entry is tile 8 (a plain colour field).
tile_map_shadow:
	ld bc,#345B
	ld a,#01		; shadow map, write map
	out (c),a
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3E5B
	ld a,8
	ld e,30
.row:
	ld d,40
.col:
	out (c),a
	dec d
	jr nz,.col
	dec e
	jr nz,.row		; 30 rows
	ret

; ---------------------------------------------------------------------------
; Screen / keyboard helpers
; ---------------------------------------------------------------------------

cls:
	ld hl,#4000
	ld de,#4001
	ld bc,#17FF
	ld (hl),0
	ldir
	ld hl,#5800
	ld de,#5801
	ld bc,#02FF
	ld (hl),#47
	ldir
	xor a
	ld (cur_row),a
	ld (cur_col),a
	ret

bg_blue:
	ld hl,#5800
	ld de,#5801
	ld bc,#02FF
	ld (hl),#0F		; white ink on blue paper
	ldir
	ret

; HL = zero terminated string, CR (13) starts a new line.
print:
	ld a,(hl)
	or a
	ret z
	inc hl
	cp 13
	jr z,.cr
	cp 32
	jr c,print
	push hl
	call putchar
	pop hl
	jr print
.cr:
	xor a
	ld (cur_col),a
	ld a,(cur_row)
	inc a
	ld (cur_row),a
	jr print

; A = character, drawn at cur_row/cur_col, white on black attribute.
putchar:
	push af
	push bc
	push de
	push hl
	sub 32
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,font8x8		; embedded ZX character set
	add hl,de
	ex de,hl		; DE = font, HL = destination
	; ZX pixel address for character row r (0..23), first pixel line:
	;   010 r4 r3 r2 r1 r0 000 -> screen third (2048 bytes) from r4..r3,
	;   pixel line inside the third from r2..r0 (32 bytes per char row),
	;   pixel line inside the cell adds 256 (inc h).
	;   H = 0x40 + (r & 0x18)
	;   L = (r & 7) << 5, + column
	ld a,(cur_row)
	ld c,a
	and #18
	add a,#40
	ld h,a
	ld a,c
	and 7
	rrca
	rrca
	rrca			; (r & 7) << 5
	ld l,a
	ld a,(cur_col)
	add a,l
	ld l,a
	ld b,8
.pix:
	ld a,(de)
	ld (hl),a
	inc de
	inc h			; next pixel row inside the cell
	djnz .pix
	; attribute address = 0x5800 + row*32 + col
	ld a,(cur_row)
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld a,(cur_col)
	add a,l
	ld l,a
	ld a,h
	add a,#58
	ld h,a
	ld (hl),#47
	ld a,(cur_col)
	inc a
	cp 32
	jr c,.colok
	xor a
	ld (cur_col),a
	ld a,(cur_row)
	inc a
	ld (cur_row),a
	jr .done
.colok:
	ld (cur_col),a
.done:
	pop hl
	pop de
	pop bc
	pop af
	ret

; Non-blocking key scan.  Returns '1'..'9', '0', 'A'..'F', ' ' or 0.
scan_key_nb:
	ld bc,#F7FE
	in a,(c)
	and #1F
	cp #1F
	jp nz,.row15
	ld bc,#EFFE
	in a,(c)
	and #1F
	cp #1F
	jp nz,.row06
	ld bc,#FDFE
	in a,(c)
	and #1F
	cp #1F
	jr nz,.row_asdfg
	ld bc,#FBFE
	in a,(c)
	and #1F
	cp #1F
	jp nz,.row_qwert
	ld bc,#FEFE
	in a,(c)
	and #1F
	cp #1F
	jp nz,.row_shift
	ld bc,#BFFE
	in a,(c)
	and #1F
	cp #1F
	jr z,.no_h
	bit 4,a
	jr nz,.no_h
	ld a,'H'
	ret
.no_h:
	ld bc,#BFFE
	in a,(c)
	and #1F
	bit 3,a
	jr nz,.no_j
	ld a,'J'
	ret
.no_j:
	bit 2,a
	jr nz,.no_k
	ld a,'K'
	ret
.no_k:
	bit 1,a
	jr nz,.no_l
	ld a,'L'
	ret
.no_l:
	ld bc,#DFFE
	in a,(c)
	and #1F
	bit 2,a
	jr nz,.no_i
	ld a,'I'
	ret
.no_i:
	bit 1,a
	jr nz,.no_o
	ld a,'O'
	ret
.no_o:
	bit 0,a
	jr nz,.no_p
	ld a,'P'
	ret
.no_p:
	ld bc,#7FFE
	in a,(c)
	bit 0,a
	jr z,.space
	bit 4,a
	jr z,.kB
	bit 2,a
	jr nz,.no_m
	ld a,'M'
	ret
.no_m:
	bit 3,a
	jr nz,.no_n
	ld a,'N'
	ret
.no_n:
	xor a
	ret
.row_asdfg:
	bit 0,a
	jr z,.kA
	bit 1,a
	jr z,.kS
	bit 2,a
	jr z,.kD
	bit 3,a
	jr z,.kF
	bit 4,a
	jr z,.kG
	xor a
	ret
.kG:
	ld a,'G'
	ret
.kS:
	ld a,'S'
	ret
.row_qwert:
	bit 0,a
	jr nz,.no_q
	ld a,'Q'
	ret
.no_q:
	bit 3,a
	jr nz,.no_r
	ld a,'R'
	ret
.no_r:
	bit 2,a
	jr z,.kE
	xor a
	ret
.row_shift:
	bit 3,a
	jr z,.kC
	xor a
	ret
.kA:
	ld a,'A'
	ret
.kB:
	ld a,'B'
	ret
.kC:
	ld a,'C'
	ret
.kD:
	ld a,'D'
	ret
.kE:
	ld a,'E'
	ret
.kF:
	ld a,'F'
	ret
.space:
	ld a,' '
	ret
.row15:
	bit 0,a
	jr z,.k1
	bit 1,a
	jr z,.k2
	bit 2,a
	jr z,.k3
	bit 3,a
	jr z,.k4
	bit 4,a
	jr z,.k5
	xor a
	ret
.k1:
	ld a,'1'
	ret
.k2:
	ld a,'2'
	ret
.k3:
	ld a,'3'
	ret
.k4:
	ld a,'4'
	ret
.k5:
	ld a,'5'
	ret
.row06:
	bit 0,a
	jr z,.k0
	bit 1,a
	jr z,.k9
	bit 2,a
	jr z,.k8
	bit 3,a
	jr z,.k7
	bit 4,a
	jr z,.k6
	xor a
	ret
.k0:
	ld a,'0'
	ret
.k9:
	ld a,'9'
	ret
.k8:
	ld a,'8'
	ret
.k7:
	ld a,'7'
	ret
.k6:
	ld a,'6'
	ret

wait_release:
	call scan_key_nb
	or a
	jr nz,wait_release
	ret

wait_space:
	call scan_key_nb
	cp ' '
	jr nz,wait_space
	call wait_release
	ret

; About 20 ms at 3.5 MHz.
delay:
	ld de,#0800
.d1:
	dec de
	ld a,d
	or e
	jr nz,.d1
	ret

; About 1 s.
delay_long:
	ld b,16
.d1:
	push bc
	call delay
	call delay
	call delay
	pop bc
	djnz .d1
	ret

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
cur_row:	db 0
cur_col:	db 0
cur_page:	db 0
scroll_x:	db 0
scroll_y:	db 0
x_lo:		db 0
x_hi:		db 0
spr_x_lo:	db 0
spr_x_hi:	db 0
spr_y_lo:	db 0
spr_y_hi:	db 0
tmp_idx:	db 0
tmp_col:	db 0
tmp_attr:	db 0
t_ptr:		dw 0
t_tile:		db 0
t_col:		db 0
t_cnt:		db 0
t_rows:		db 0
t_cols:		db 0
t_base:		db 0
t_map:		db 0
t_x:		db 0
t_i:		db 0
t_row:		db 0

; Sprite grid: 8 columns x 4 rows, pitch 28 x 32 pixels.
x_tab:	db 16,44,72,100,128,156,184,212
y_tab:	db 40,72,104,136

palette8:
	db #00,#03,#E0,#E3,#1C,#1F,#FC,#FF
palette5:
	db #03,#1C,#E0,#FC,#FF

; 32 palette entries: window 0 (0..15) for sprites, window 1 (16..31) for
; tiles.  RRRGGGBB.
pal_table:
	db #00,#03,#E0,#E3,#1C,#1F,#FC,#FF
	db #49,#92,#B6,#DB,#24,#6D,#49,#92
	db #00,#2F,#F4,#F7,#3E,#3F,#FD,#FF
	db #6D,#92,#DB,#B6,#7E,#E7,#F9,#FE

msg_title:
	db "DIVGMX L2 / SPRITE / TILE TEST",13
	db "------------------------------",13,13,0
msg_menu:
	db "1 L2 256x192 BARS",13
	db "2 L2 320x240 BARS",13
	db "3 L2 SCROLL",13
	db "4 L2 MAIN/SHADOW",13
	db "5 SPR 4BPP PATTERN",13
	db "6 SPR MOVE+WRAP",13
	db "7 SPR MIRROR H/V",13
	db "8 SPR ROTATE 90",13
	db "9 SPR SCALE 1/2/4/8",13
	db "A SPR ORDER + PRIORITY",13
	db "B TILE GRID",13
	db "C TILE SCROLL",13
	db "D TILE MAIN/SHADOW",13
	db "E TILE CROP",13
	db "F ALL LAYERS",13
	db "G SPR COUNT 1..32 STEP 4",13
	db "H SPR MODE CHECK",13
	db "I ULA 4BPP J SCROLL K CROP",13
	db "0 EXIT Q PANEL",13
	db "R TILE DIAG S PAT DIAG",13,0
msg_help:
	db "SPACE = BACK TO MENU",13,0

msg_l2_256:	db 13,"L2 256X192: BARS + WHITE FRAME",13,"STARTING...",0
msg_l2_320:	db 13,"L2 320X240: VERTICAL BARS",13,"STARTING...",0
msg_l2_scroll:	db 13,"L2 SCROLL X/Y, SPACE = BACK",13,"STARTING...",0
msg_l2_swap:	db 13,"L2 MAIN/SHADOW TOGGLE",13,0
msg_spr_pattern: db 13,"SPR 0 = 4BPP F, 1 = RED BLOCK",13,"SPACE = MENU",0
msg_spr_move:	db 13,"SPR MOVE + WRAP AT EDGE",13,"SPACE = MENU",0
msg_spr_mirror:	db 13,"SPR MIRROR: NORMAL H V HV",13,"SPACE = MENU",0
msg_spr_rotate:	db 13,"SPR ROTATE: NORMAL / 90 DEG",13,"SPACE = MENU",0
msg_spr_scale:	db 13,"SPR SCALE 1 2 4 8",13,"SPACE = MENU",0
msg_spr_layers:	db 13,"ULA 0 < L2 1 < SPR 2, SPR 0 ON TOP",13,"SPACE = MENU",0
msg_spr_count:	db 13,"SPR COUNT 1,4,8..32 (STEP 4)",13,"SPACE = MENU",0
msg_cnt_lbl:	db "SPRITES: ",0
msg_ula_scroll: db 13,"ULA SCROLL X/Y, SPACE = MENU",0
msg_ula_crop:	db 13,"ULA CROP 40..215 X 30..160",13,"SPACE = MENU",0
msg_spr_modes:	db 13,"TOP: N H V HV R  BOT: S4 S2 S8",13,"SPACE = MENU",0
msg_tile_grid:	db 13,"TILES: 40X30 SOLID COLOUR TILES",13,"SPACE = MENU",0
msg_tile_scroll: db 13,"TILE SCROLL X/Y, SPACE = MENU",13,"STARTING...",0
msg_tile_swap:	db 13,"TILE MAP TOGGLE",13,0
msg_map_main:	db 13,"NOW: MAIN MAP",13,"SPACE = MENU",0
msg_map_shadow:	db 13,"NOW: SHADOW MAP",13,"SPACE = MENU",0
msg_tile_crop:	db 13,"TILE CROP WINDOW",13,"SPACE = MENU",0
msg_all:	db 13,"L2 1 + TILES 2 + SPRITES 3",13,"SPACE = MENU",0

; 16x16 "F" in 4bpp, 128 bytes: two pixels per byte, colour 0xF on
; background 0x0 (0 is the transparent colour).
pat_f:
	db #FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db #FF,#FF,#FF,#FF,#FF,#FF,#FF,#FF
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#FF,#FF,#FF,#FF,#00,#00
	db #FF,#FF,#FF,#FF,#FF,#FF,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#FF,#FF,#FF,#FF,#00,#00
	db #FF,#FF,#FF,#FF,#FF,#FF,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00
	db #FF,#FF,#00,#00,#00,#00,#00,#00

; 16x16 in 4bpp: top-left colour 2, top-right 4, bottom-left 1, bottom-right 15.
pat_quad:
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #22,#22,#22,#22,#44,#44,#44,#44
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF
	db #11,#11,#11,#11,#FF,#FF,#FF,#FF

; 16x16 chequerboard of colour 6 / 5, useful for scroll and crop tests.
pat_check:
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56
	db #65,#65,#65,#65,#65,#65,#65,#65
	db #56,#56,#56,#56,#56,#56,#56,#56

; Embedded 8x8 font so the test never depends on the machine's ROM mapping.
; Standard ZX 8x8 character set (chars 32..127), generated from 82.rom #3D00.
font8x8:
    db 0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00
    db 0x00,0x10,0x10,0x10,0x10,0x00,0x10,0x00
    db 0x00,0x24,0x24,0x00,0x00,0x00,0x00,0x00
    db 0x00,0x24,0x7e,0x24,0x24,0x7e,0x24,0x00
    db 0x00,0x08,0x3e,0x28,0x3e,0x0a,0x3e,0x08
    db 0x00,0x62,0x64,0x08,0x10,0x26,0x46,0x00
    db 0x00,0x10,0x28,0x10,0x2a,0x44,0x3a,0x00
    db 0x00,0x08,0x10,0x00,0x00,0x00,0x00,0x00
    db 0x00,0x04,0x08,0x08,0x08,0x08,0x04,0x00
    db 0x00,0x20,0x10,0x10,0x10,0x10,0x20,0x00
    db 0x00,0x00,0x14,0x08,0x3e,0x08,0x14,0x00
    db 0x00,0x00,0x08,0x08,0x3e,0x08,0x08,0x00
    db 0x00,0x00,0x00,0x00,0x00,0x08,0x08,0x10
    db 0x00,0x00,0x00,0x00,0x3e,0x00,0x00,0x00
    db 0x00,0x00,0x00,0x00,0x00,0x18,0x18,0x00
    db 0x00,0x00,0x02,0x04,0x08,0x10,0x20,0x00
    db 0x00,0x3c,0x46,0x4a,0x52,0x62,0x3c,0x00
    db 0x00,0x18,0x28,0x08,0x08,0x08,0x3e,0x00
    db 0x00,0x3c,0x42,0x02,0x3c,0x40,0x7e,0x00
    db 0x00,0x3c,0x42,0x0c,0x02,0x42,0x3c,0x00
    db 0x00,0x08,0x18,0x28,0x48,0x7e,0x08,0x00
    db 0x00,0x7e,0x40,0x7c,0x02,0x42,0x3c,0x00
    db 0x00,0x3c,0x40,0x7c,0x42,0x42,0x3c,0x00
    db 0x00,0x7e,0x02,0x04,0x08,0x10,0x10,0x00
    db 0x00,0x3c,0x42,0x3c,0x42,0x42,0x3c,0x00
    db 0x00,0x3c,0x42,0x42,0x3e,0x02,0x3c,0x00
    db 0x00,0x00,0x00,0x10,0x00,0x00,0x10,0x00
    db 0x00,0x00,0x10,0x00,0x00,0x10,0x10,0x20
    db 0x00,0x00,0x04,0x08,0x10,0x08,0x04,0x00
    db 0x00,0x00,0x00,0x3e,0x00,0x3e,0x00,0x00
    db 0x00,0x00,0x10,0x08,0x04,0x08,0x10,0x00
    db 0x00,0x3c,0x42,0x04,0x08,0x00,0x08,0x00
    db 0x00,0x3c,0x4a,0x56,0x5e,0x40,0x3c,0x00
    db 0x00,0x3c,0x42,0x42,0x7e,0x42,0x42,0x00
    db 0x00,0x7c,0x42,0x7c,0x42,0x42,0x7c,0x00
    db 0x00,0x3c,0x42,0x40,0x40,0x42,0x3c,0x00
    db 0x00,0x78,0x44,0x42,0x42,0x44,0x78,0x00
    db 0x00,0x7e,0x40,0x7c,0x40,0x40,0x7e,0x00
    db 0x00,0x7e,0x40,0x7c,0x40,0x40,0x40,0x00
    db 0x00,0x3c,0x42,0x40,0x4e,0x42,0x3c,0x00
    db 0x00,0x42,0x42,0x7e,0x42,0x42,0x42,0x00
    db 0x00,0x3e,0x08,0x08,0x08,0x08,0x3e,0x00
    db 0x00,0x02,0x02,0x02,0x42,0x42,0x3c,0x00
    db 0x00,0x44,0x48,0x70,0x48,0x44,0x42,0x00
    db 0x00,0x40,0x40,0x40,0x40,0x40,0x7e,0x00
    db 0x00,0x42,0x66,0x5a,0x42,0x42,0x42,0x00
    db 0x00,0x42,0x62,0x52,0x4a,0x46,0x42,0x00
    db 0x00,0x3c,0x42,0x42,0x42,0x42,0x3c,0x00
    db 0x00,0x7c,0x42,0x42,0x7c,0x40,0x40,0x00
    db 0x00,0x3c,0x42,0x42,0x52,0x4a,0x3c,0x00
    db 0x00,0x7c,0x42,0x42,0x7c,0x44,0x42,0x00
    db 0x00,0x3c,0x40,0x3c,0x02,0x42,0x3c,0x00
    db 0x00,0xfe,0x10,0x10,0x10,0x10,0x10,0x00
    db 0x00,0x42,0x42,0x42,0x42,0x42,0x3c,0x00
    db 0x00,0x42,0x42,0x42,0x42,0x24,0x18,0x00
    db 0x00,0x42,0x42,0x42,0x42,0x5a,0x24,0x00
    db 0x00,0x42,0x24,0x18,0x18,0x24,0x42,0x00
    db 0x00,0x82,0x44,0x28,0x10,0x10,0x10,0x00
    db 0x00,0x7e,0x04,0x08,0x10,0x20,0x7e,0x00
    db 0x00,0x0e,0x08,0x08,0x08,0x08,0x0e,0x00
    db 0x00,0x00,0x40,0x20,0x10,0x08,0x04,0x00
    db 0x00,0x70,0x10,0x10,0x10,0x10,0x70,0x00
    db 0x00,0x10,0x38,0x54,0x10,0x10,0x10,0x00
    db 0x00,0x00,0x00,0x00,0x00,0x00,0x00,0xff
    db 0x00,0x1c,0x22,0x78,0x20,0x20,0x7e,0x00
    db 0x00,0x00,0x38,0x04,0x3c,0x44,0x3c,0x00
    db 0x00,0x20,0x20,0x3c,0x22,0x22,0x3c,0x00
    db 0x00,0x00,0x1c,0x20,0x20,0x20,0x1c,0x00
    db 0x00,0x04,0x04,0x3c,0x44,0x44,0x3c,0x00
    db 0x00,0x00,0x38,0x44,0x78,0x40,0x3c,0x00
    db 0x00,0x0c,0x10,0x18,0x10,0x10,0x10,0x00
    db 0x00,0x00,0x3c,0x44,0x44,0x3c,0x04,0x38
    db 0x00,0x40,0x40,0x78,0x44,0x44,0x44,0x00
    db 0x00,0x10,0x00,0x30,0x10,0x10,0x38,0x00
    db 0x00,0x04,0x00,0x04,0x04,0x04,0x24,0x18
    db 0x00,0x20,0x28,0x30,0x30,0x28,0x24,0x00
    db 0x00,0x10,0x10,0x10,0x10,0x10,0x0c,0x00
    db 0x00,0x00,0x68,0x54,0x54,0x54,0x54,0x00
    db 0x00,0x00,0x78,0x44,0x44,0x44,0x44,0x00
    db 0x00,0x00,0x38,0x44,0x44,0x44,0x38,0x00
    db 0x00,0x00,0x78,0x44,0x44,0x78,0x40,0x40
    db 0x00,0x00,0x3c,0x44,0x44,0x3c,0x04,0x06
    db 0x00,0x00,0x1c,0x20,0x20,0x20,0x20,0x00
    db 0x00,0x00,0x38,0x40,0x38,0x04,0x78,0x00
    db 0x00,0x10,0x38,0x10,0x10,0x10,0x0c,0x00
    db 0x00,0x00,0x44,0x44,0x44,0x44,0x38,0x00
    db 0x00,0x00,0x44,0x44,0x28,0x28,0x10,0x00
    db 0x00,0x00,0x44,0x54,0x54,0x54,0x28,0x00
    db 0x00,0x00,0x44,0x28,0x10,0x28,0x44,0x00
    db 0x00,0x00,0x44,0x44,0x44,0x3c,0x04,0x38
    db 0x00,0x00,0x7c,0x08,0x10,0x20,0x7c,0x00
    db 0x00,0x0e,0x08,0x30,0x08,0x08,0x0e,0x00
    db 0x00,0x08,0x08,0x08,0x08,0x08,0x08,0x00
    db 0x00,0x70,0x10,0x0c,0x10,0x10,0x70,0x00
    db 0x00,0x14,0x28,0x00,0x00,0x00,0x00,0x00
    db 0x3c,0x42,0x99,0xa1,0xa1,0x99,0x42,0x3c

end:
    savebin "l2spr.bin", start, end-start
; l2spr.tap is produced by build_tap.ps1, which wraps l2spr.bin in a
; BASIC loader so the tape auto-runs after LOAD "".
