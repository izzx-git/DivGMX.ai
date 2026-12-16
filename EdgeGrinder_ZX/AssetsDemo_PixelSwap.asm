; Edge Grinder asset pipeline smoke test for DivGMX.
; Main CPC playfield -> Layer 2 (320x160 inside the centered 320x200 frame).
; Bottom status area -> tilemap (black placeholder for now).

	device ZXSPECTRUM128
	org #8000

start:
	di
	; Keep the underlying Spectrum/ULA and sprites out of this test.
	ld bc,#005B
	xor a
	out (c),a
	ld bc,#205B
	out (c),a
	ld bc,#105B
	ld a,#08
	out (c),a			; Layer 2 disabled, capture off
	ld bc,#305B
	xor a
	out (c),a			; Tilemap disabled

	; Layer 2: 320x240 8bpp, main screen, CPU capture base = C000.
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#01			; 320x240, main screen
	out (c),a
	ld bc,#145B
	xor a
	out (c),a			; reset L2 scroll X low
	ld bc,#155B
	xor a
	out (c),a			; reset L2 scroll X high
	ld bc,#165B
	xor a
	out (c),a			; reset L2 scroll Y

	; CPC source viewport is 160x160.  Each CPC pixel is doubled in X,
	; producing 320x160 = 51200 output bytes.  Place it at y=20..179.
	; Page 0: offsets 6400..16383 = 9984 bytes = 2496 packed CPC bytes.
	ld bc,#105B
	ld a,#0C			; capture page 0, display disabled
	out (c),a
	ld de,#D900			; C000 + 6400
	ld ix,playfield_packed
	ld bc,2496
	call emit_chunk

	; Pages 1 and 2: 16384 output bytes each = 4096 packed CPC bytes.
	ld bc,#105B
	ld a,#2C
	out (c),a
	ld de,#C000
	ld bc,4096
	call emit_chunk

	ld bc,#105B
	ld a,#4C
	out (c),a
	ld de,#C000
	ld bc,4096
	call emit_chunk

	; Page 3: remaining 8448 output bytes = 2112 packed CPC bytes.
	ld bc,#105B
	ld a,#6C
	out (c),a
	ld de,#C000
	ld bc,2112
	call emit_chunk

	; Stop CPU capture.  Crop Layer 2 to the 320x160 playfield.
	ld bc,#105B
	ld a,#08			; disabled, level 1, capture off
	out (c),a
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

	; Set the CPC game palette in global entries 16..31.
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

	; Initialize reserved pattern 255 as a solid transparent-looking black
	; panel tile (pattern RAM may retain data from an earlier test).
	ld bc,#345B
	ld a,#02			; pattern RAM write mode
	out (c),a
	ld bc,#3C5B
	ld a,#E0			; 255 * 32 = 8160 = 0x1FE0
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

	; Tilemap RAM: upload the initial 40x30 map.  The unconverted panel rows
	; use reserved pattern 255. CPC geometry crops this layer to the panel
	; rows (game Y=160..199), centered at monitor Y=180..219.
	ld bc,#345B
	xor a				; main map, map write mode
	out (c),a
	ld bc,#315B
	xor a
	out (c),a			; reset tile scroll X low
	ld bc,#325B
	xor a
	out (c),a			; reset tile scroll X high
	ld bc,#335B
	xor a
	out (c),a			; reset tile scroll Y
	ld bc,#3C5B
	xor a
	out (c),a
	ld bc,#3D5B
	xor a
	out (c),a
	ld bc,#3E5B
	ld hl,initial_map
	ld de,1200
.map:
	ld a,(hl)
	out (c),a
	inc hl
	dec de
	ld a,d
	or e
	jr nz,.map

	; Tilemap appears only over the fixed status-panel area.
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
	ld a,160
	out (c),a
	ld bc,#3B5B
	ld a,199
	out (c),a
	ld bc,#345B
	ld a,#14			; palette window 1 + CPC geometry, main map
	out (c),a

	; Turn on Layer 2 and panel, then atomically commit the tilemap state.
	ld bc,#105B
	ld a,#09			; Layer 2 display, level 1
	out (c),a
	ld bc,#305B
	ld a,#11			; Tilemap display, level 2
	out (c),a
	ld bc,#3F5B
	out (c),c
	ei
.idle:
	halt
	jr .idle

; Input: IX = CPC packed-pixel stream, DE = CPU address in current 16K
; capture window, BC = number of packed bytes. Each input byte is two CPC
; 4bpp pixels; each expands to two horizontal 8bpp Layer-2 pixels.
emit_chunk:
.loop:
	ld a,(ix+0)
	inc ix
	push af
	and #F0
	rrca
	rrca
	rrca
	rrca
	call palette_lookup
	ld (de),a
	inc de
	ld (de),a
	inc de
	pop af
	and #0F
	call palette_lookup
	ld (de),a
	inc de
	ld (de),a
	inc de
	dec bc
	ld a,b
	or c
	jr nz,.loop
	ret

; A = CPC palette slot 0..15, returns the packed RRRGGGBB byte.
palette_lookup:
	push de
	ld e,a
	ld d,0
	ld hl,game_palette
	add hl,de
	ld a,(hl)
	pop de
	ret

playfield_packed:
	incbin "build/assets/playfield_160x160_pair_swap.bin"
initial_map:
	incbin "build/assets/initial_map_40x30.bin"
game_palette:
	incbin "build/assets/game_palette_rrrgggbb.bin"
