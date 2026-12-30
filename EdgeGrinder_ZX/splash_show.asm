	DEVICE ZXSPECTRUM48
PAGE0	equ 16
PAGE1	equ 17
PAGE3	equ 19
PAGE4	equ 20
PAGE6	equ 22
PAGE7	equ 23
	org #8000
start:
	di
	ld sp,#5FF0
	; Layer2 on, capture screen0 page0, 320x240
	ld bc,#7FFD
	ld a,PAGE0
	out (c),a
	ld bc,#105B
	ld a,#0C	; capture on, display off
	out (c),a
	ld bc,#135B
	ld a,#01	; 320x240
	out (c),a
	; clear/fill screen0 by copying chunks
	ld de,0		; dest offset in L2 linear
	ld a,PAGE1
	ld hl,#C000
	ld bc,16384
	call copy_chunk
	ld a,PAGE3
	ld hl,#C000
	ld bc,16384
	call copy_chunk
	ld a,PAGE4
	ld hl,#C000
	ld bc,16384
	call copy_chunk
	ld a,PAGE6
	ld hl,#C000
	ld bc,16384
	call copy_chunk
	ld a,PAGE7
	ld hl,#C000
	ld bc,11264
	call copy_chunk
	; set splash palette
	ld bc,#7FFD
	ld a,PAGE0
	out (c),a
	call set_palette
	; show L2 screen0
	ld bc,#105B
	ld a,#0D	; display on, capture page0
	out (c),a
	ld bc,#135B
	ld a,#61	; 320x240, capture screen0 bit6=0, display screen0
	out (c),a
	ld bc,#1F5B
	out (c),c
	; disable ULA/tilemap/sprites
	xor a
	ld bc,#005B
	out (c),a
	ld bc,#205B
	out (c),a
	ld bc,#305B
	out (c),a
.wait_key:
	xor a
	in a,(#FE)
	cpl
	and #1F
	jr z,.wait_key
.wait_release:
	xor a
	in a,(#FE)
	cpl
	and #1F
	jr nz,.wait_release
	; hide layer2 before real game loads graphics
	ld bc,#105B
	xor a
	out (c),a
	ld bc,#135B
	out (c),a
	ld bc,#1F5B
	out (c),c
	ld bc,#7FFD
	ld a,PAGE0
	out (c),a
	ei
	ret

; A=source bank, HL=source, BC=len, DE=linear L2 offset
copy_chunk:
	push bc
	push hl
	ld bc,#7FFD
	out (c),a
	pop hl
	pop bc
	push af
.loop:
	push bc
	; map L2 capture window: use screen0, page = DE/16384
	ld a,d
	and #C0
	rlca
	rlca
	rlca
	rlca
	; page in bits 7:5 of ctrl = page*32, plus capture on bit2
	and #03
	; compute ctrl for screen0
	; page 0 -> #0C, page1 #2C, page2 #4C, page3 #6C, page4 #8C
	ld b,a
	ld a,#0C
.page_mul:
	bit 0,b
	jr z,.no1
	add a,#20
.no1:
	bit 1,b
	jr z,.no2
	add a,#40
.no2:
	ld bc,#105B
	out (c),a
	ld a,#01
	ld bc,#135B
	out (c),a
	; addr = #C000 + (DE & 0x3FFF)
	ld a,e
	ld c,a
	ld a,d
	and #3F
	or #C0
	ld b,a
	; copy one byte
	pop bc
	ld a,(hl)
	ld (bc),a	; wrong register use
	inc hl
	inc de
	dec bc
	ld a,b
	or c
	jr nz,.loop
	pop af
	ret
set_palette:
	ld hl,palette
	ld c,0
.p:
	ld a,c
	ld b,#28
	out (c),a
	ld a,(hl)
	ld b,#29
	out (c),a
	inc hl
	inc c
	ld a,c
	cp 16
	jr nz,.p
	ret
ctrl: db 0
palette:
	db #00,#12,#1F,#AF,#11,#0D,#AB,#02,#01,#1B,#1E,#A2,#A0,#0F,#A1,#BB
	end start
