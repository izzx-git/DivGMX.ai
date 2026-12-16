; ULA layer transparency test for DivGMX.
;
; Layer 2 shows its built-in test pattern (diagonal stripes, bright frame and
; a blue 32-pixel grid) in 320x240.  The ULA layer sits above it at level 2
; and uses the black paper colour as a transparent key (#0B5B = #00, enabled
; by MODE bit5 of #015B).  The ULA screen is filled with vertical 8-pixel
; white bars on black paper, so:
;   - the white bars must stay visible (ULA wins),
;   - the black gaps must let the Layer 2 test pattern through,
;   - the border stays opaque black.
; If MODE bit5 is cleared (write #00 to #015B) the whole 256x192 ULA window
; turns into a black rectangle over the test pattern.

	device ZXSPECTRUM128
	org #8000

start:
	di
	ld sp,#7F00

	; All layers off while the ULA screen is drawn.
	ld bc,#005B
	xor a
	out (c),a
	ld bc,#205B
	out (c),a
	ld bc,#105B
	out (c),a
	ld bc,#305B
	out (c),a

	; ULA screen (page 5, #4000..#5AFF): 8 pixels of ink, 24 pixels of paper.
	ld hl,#4000
	ld b,192
.row:
	push bc
	ld de,stripe32
	ld c,32
.copy:
	ld a,(de)
	ld (hl),a
	inc hl
	inc de
	dec c
	jr nz,.copy
	pop bc
	djnz .row

	; Attributes: ink 7 (white), paper 0 (black), no bright, no flash.
	ld hl,#5800
	ld de,#5801
	ld bc,767
	ld (hl),#07
	ldir

	; Layer 2: built-in test pattern, 320x240, display screen 0.
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#81			; bit7 test pattern, bits2:0 = 001 (320x240)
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

	; ULA transparent key: black (#00), enabled by MODE bit5.
	ld bc,#0B5B
	xor a
	out (c),a
	ld bc,#015B
	ld a,#20			; transparent key enable, mode 00 (256x192)
	out (c),a

	; Layer 2 below (level 1), ULA above (level 2).
	ld bc,#105B
	ld a,#09			; display enable, level 1
	out (c),a
	; Commit: Layer 2 registers only become active at the next vblank
	; after a write to #1F5B.
	ld bc,#1F5B
	xor a
	out (c),a
	ld bc,#005B
	ld a,#11			; visible, level 2
	out (c),a

	ei
.idle:
	halt
	jr .idle

	; 8 white pixels then 24 black ones.
stripe32:
	ds 8,#FF
	ds 24,0
