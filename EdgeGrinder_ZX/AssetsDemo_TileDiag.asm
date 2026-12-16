; Tilemap hardware diagnostic:
; disable other layers and cover the full 320x240 logical screen with
; tile 0, whose pixels all select palette entry 6.

	device ZXSPECTRUM128
	org #8000

start:
	di
	; Disable ULA, sprites, and Layer 2.
	ld bc,#005B
	xor a
	out (c),a
	ld bc,#205B
	out (c),a
	ld bc,#105B
	ld a,#08
	out (c),a

	; Global palette entries 16..31, used by tilemap palette window 1.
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

	; Fill tile 0 with pixel index 6 (packed as 0x66).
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
	ld e,32
	ld a,#66
.pattern:
	out (c),a
	dec e
	jr nz,.pattern

	; Fill the entire 40x30 map with tile 0.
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
	xor a
.map:
	out (c),a
	dec de
	ld a,d
	or e
	jr z,.map_done
	xor a				; restore map entry 0
	jr .map
.map_done:

	; Full viewport, no CPC game geometry, palette window 1.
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
	out (c),a			; right = 0x013F = 319
	ld bc,#3A5B
	xor a
	out (c),a
	ld bc,#3B5B
	ld a,239
	out (c),a
	ld bc,#345B
	ld a,#10			; palette window 1, no CPC geometry
	out (c),a
	ld bc,#305B
	ld a,#19			; enable tilemap at priority 3
	out (c),a
	ld bc,#3F5B
	out (c),c			; commit on next vblank

	ei
.idle:
	halt
	jr .idle

game_palette:
	incbin "build/assets/game_palette_rrrgggbb.bin"
