; Edge Grinder asset pipeline smoke test for DivGMX.
; Main CPC playfield -> Layer 2 (320x160 inside the centered 320x200 frame).
; Original CPC panel blocks -> tilemap (four 8-pixel rows + one 8-pixel gap).

	device ZXSPECTRUM128
	org #8000

start:
	di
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

	; Layer-2 geometry and capture window.
	ld bc,#115B
	xor a
	out (c),a
	ld bc,#125B
	ld a,#C0
	out (c),a
	ld bc,#135B
	ld a,#01			; 320x240 8bpp, main screen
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

	; Upload the tilemap; CPC fixed-panel wrapping reads panel tiles from rows 1..4.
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

	; Tilemap shows only the CPC panel: game Y=168..199.  CPC MODE b2
	; centers the 320x200 frame (Y=20..219) and fixes the panel area.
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
	xor a				; transparent palette index 0 for blank map/panel pixels
	out (c),a

	; Upload the seven original CPC player frames. Each frame is split into
	; four 16x16 hardware sprites to preserve CPC's 2:1 pixel aspect ratio.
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
	xor a				; sprite transparent colour = palette index 0
	out (c),a
	ld bc,#2A5B
	ld a,1				; share palette window 1 (global entries 16..31)
	out (c),a

	; Layer-2 capture: CPC source image is 160x160 4bpp, expanded to
	; 320x160 8bpp and placed at logical Y=20..179.
	ld bc,#105B
	ld a,#0C			; capture page 0, display disabled
	out (c),a
	ld de,#D900			; CPU base C000 + byte offset 6400 (Y=20)
	ld ix,playfield_packed
	ld bc,2496			; page 0: 9984 output bytes / 4
	call emit_chunk

	ld bc,#105B
	ld a,#2C			; page 1
	out (c),a
	ld de,#C000
	ld bc,4096
	call emit_chunk

	ld bc,#105B
	ld a,#4C			; page 2
	out (c),a
	ld de,#C000
	ld bc,4096
	call emit_chunk

	ld bc,#105B
	ld a,#6C			; page 3
	out (c),a
	ld de,#C000
	ld bc,2112			; 8448 output bytes / 4
	call emit_chunk

	; Stop capture; crop Layer 2 to its 320x160 playfield.
	ld bc,#105B
	ld a,#08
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

	; Show Layer 2 below the higher-priority tilemap panel.
	ld bc,#105B
	ld a,#09			; display, priority 1, capture off
	out (c),a
	; Four quadrants of player frame 0, positioned near the lower playfield.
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
	ld bc,#305B
	ld a,#13			; tilemap panel, transparent index 0, priority 2
	out (c),a
	ld bc,#3F5B
	out (c),c
	ei
.idle:
	halt
	jr .idle

; IX = packed CPC pixels, DE = CPU address in current capture window,
; BC = input byte count. Each CPC byte contains two pixels; expand each
; horizontally by 2 and look up its RRRGGGBB value.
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

; A = CPC palette slot 0..15, returns packed RRRGGGBB.
palette_lookup:
	push de
	ld e,a
	ld d,0
	ld hl,game_palette
	add hl,de
	ld a,(hl)
	pop de
	ret

; Keep the lookup table below #C000: CPU writes in #C000..#FFFF are also
; captured into Layer 2 and can overwrite the Spectrum RAM at those addresses.
game_palette:
	incbin "build/assets/game_palette_rrrgggbb.bin"
; Read after the Layer-2 capture, so it must stay below #C000: the capture
; overwrites RAM at #C000..#FFFF with playfield pixel bytes.
player_positions:
	db 148,109,164,109,148,125,164,125
playfield_packed:
	incbin "build/assets/playfield_160x160_cpc4bpp.bin"
panel_patterns:
	incbin "build/assets/panel_patterns_4bpp.bin"
panel_map:
	incbin "build/assets/panel_map_40x30.bin"
player_patterns:
	incbin "build/assets/player_frames_hw_4sprite.bin"
