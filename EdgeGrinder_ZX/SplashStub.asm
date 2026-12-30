	DEVICE ZXSPECTRUM48
	org #8000

; Initialise Layer-2 capture before BASIC streams the splash image directly
; into video RAM at #C000. The image itself is never copied into CPU RAM.
splash_init:
	ld bc,#105B
	xor a
	out (c),a				; capture off, display off while configuring
	ld bc,#115B
	xor a
	out (c),a				; capture base low = #00
	ld bc,#125B
	xor a
	out (c),a				; capture base high = #00 (window #0000)
	ld bc,#135B
	ld a,#01
	out (c),a				; 320x240, main display/capture, no transparency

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
	ld a,#01
	out (c),a
	ld bc,#1C5B
	xor a
	out (c),a
	ld bc,#1D5B
	ld a,#FF
	out (c),a

	ld bc,#005B
	ld a,#09
	out (c),a				; keep ULA visible at level 1 under Layer 2
	ld bc,#205B
	xor a
	out (c),a				; sprites off
	ld bc,#305B
	out (c),a				; tilemap off
	out (#FE),a

	ld bc,#285B
	xor a
	out (c),a				; global palette index 0
	ld bc,#295B
	ld hl,palette
	ld d,16
.palette:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.palette

	ld bc,#145B
	xor a
	out (c),a
	ld bc,#155B
	out (c),a
	ld bc,#165B
	out (c),a
	ld bc,#105B
	ld a,#15				; display on, capture on, level 2, page 0 (above ULA)
	out (c),a
	ld bc,#1F5B
	out (c),c				; commit active L2 registers
	; Wait for real frames (IM1) so vblank commit is applied.
	ei
	halt
	ld bc,#1F5B
	out (c),c
	halt
	ld bc,#1F5B
	out (c),c
	ret

palette:
	; Loader128k.asm .LoadScrCols in pen 0..15 order (CPC firmware RGB -> RRRGGGBB).
	db #00,#80,#F0,#1C,#E0,#10,#FC,#01
	db #81,#11,#13,#F3,#F1,#03,#1F,#FF

	ds #8100-$,0

; Show page 0, wait for a key, then hide Layer-2 before game modules load.
splash_wait:
	ld bc,#105B
	ld a,#0D
	out (c),a
.wait_press:
	xor a
	in a,(#FE)
	cpl
	and #1F
	jr z,.wait_press
.wait_release:
	xor a
	in a,(#FE)
	cpl
	and #1F
	jr nz,.wait_release
	; Hide Layer-2 completely before BASIC loads the game modules. With the
	; layer visible, the startup clear of bank 0 / #C000 would show the game
	; screen being prepared over the splash. Leave ULA visible underneath.
	ld bc,#105B
	xor a
	out (c),a			; display off, capture off
	ld bc,#1F5B
	out (c),c			; commit active L2 registers on vblank
	ei
	halt
	ld bc,#1F5B
	out (c),c
	halt
	ret
	end splash_init
