; TR-DOS loader for Edge Grinder (DivGMX).
; BASIC loads this CODE at 24576 and does RANDOMIZE USR 24576.
; Uses TR-DOS #3D13 to load code files by name.

	DEVICE ZXSPECTRUM128
	ORG #6000

PAGE0	equ 16
PAGE1	equ 17
PAGE2	equ 18
PAGE3	equ 19
PAGE4	equ 20
PAGE6	equ 22
PAGE7	equ 23

start:
	di
	ld sp,#5FF0
	xor a
	ld (#5B5C),a		; no BASIC error handling
	ld c,#18			; init TR-DOS system variables
	call #3D13

	; ---- Init Layer 2 capture through window #C000 ----
	ld bc,#105B
	xor a
	out (c),a			; capture off, display off
	ld bc,#115B
	xor a
	out (c),a			; capture base low = #00
	ld bc,#125B
	ld a,#C0
	out (c),a			; capture base high = #C0 (window #C000)
	ld bc,#135B
	ld a,#01
	out (c),a			; 320x240

	ld bc,#185B
	xor a
	out (c),a
	ld bc,#195B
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
	out (c),a			; ULA visible under L2
	ld bc,#205B
	xor a
	out (c),a			; sprites off
	ld bc,#305B
	out (c),a			; tilemap off
	out (#FE),a

	; Set palette (global, pens 0..15).
	ld bc,#285B
	xor a
	out (c),a
	ld bc,#295B
	ld hl,palette
	ld d,16
.pal:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.pal

	ld bc,#145B
	xor a
	out (c),a
	ld bc,#155B
	out (c),a
	ld bc,#165B
	out (c),a

	; ---- Load splash chunks to #C000 with L2 capture enabled ----
	; Writing to the paged RAM window avoids the ROM/system writes that
	; corrupt a #0000 capture window while TR-DOS is running.

	; chunk 0
	ld a,PAGE0
	call set_page
	ld bc,#105B
	ld a,#15			; display on, capture on, page 0
	out (c),a
	ld hl,name_s0
	ld de,#C000
	call load_file

	; chunk 1
	ld a,PAGE1
	call set_page
	ld bc,#105B
	ld a,#35			; capture page 1
	out (c),a
	ld hl,name_s1
	ld de,#C000
	call load_file

	; chunk 2
	ld a,PAGE2
	call set_page
	ld bc,#105B
	ld a,#55
	out (c),a
	ld hl,name_s2
	ld de,#C000
	call load_file

	; chunk 3
	ld a,PAGE3
	call set_page
	ld bc,#105B
	ld a,#75
	out (c),a
	ld hl,name_s3
	ld de,#C000
	call load_file

	; chunk 4
	ld a,PAGE4
	call set_page
	ld bc,#105B
	ld a,#95
	out (c),a
	ld hl,name_s4
	ld de,#C000
	call load_file

	; Show splash (display on, capture off, page 0).
	ld a,PAGE0
	call set_page
	ld bc,#105B
	ld a,#09
	out (c),a
	ld bc,#1F5B
	out (c),c
	ei
	halt
	ld bc,#1F5B
	out (c),c
	halt
	di

	; Wait for any key press + release (all 8 keyboard matrix rows).
.wait_press:
	call key_pressed
	jr z,.wait_press
.wait_release:
	call key_pressed
	jr nz,.wait_release

	; Hide ULA and Layer 2 before loading game modules. Bank 5 holds BASIC
	; screen junk, which would show through transparent tilemap pixels on the
	; title screen if the ULA stayed visible.
	ld bc,#005B
	xor a
	out (c),a
	ld bc,#105B
	out (c),a
	ld bc,#1F5B
	out (c),c
	ei
	halt
	ld bc,#1F5B
	out (c),c
	di

	; ---- Load game modules ----
	; tables -> bank 1 at #C000
	ld a,PAGE1
	call set_page
	ld hl,name_tables
	ld de,#C000
	call load_file

	; Initialize global palette window 1 (used by tilemap and sprites).
	; The first 16 bytes of tables C are the original CPC game palette.
	ld bc,#285B
	ld a,16
	out (c),a
	ld bc,#295B
	ld hl,#C000
	ld d,16
.pal1:
	ld a,(hl)
	out (c),a
	inc hl
	dec d
	jr nz,.pal1

	; uploads -> bank 3 at #C000
	ld a,PAGE3
	call set_page
	ld hl,name_uploads
	ld de,#C000
	call load_file

	; art staging -> bank 4 at #C000
	ld a,PAGE4
	call set_page
	ld hl,name_artstg
	ld de,#C000
	call load_file

	; enemy phase 1 -> bank 6 at #C000
	ld a,PAGE6
	call set_page
	ld hl,name_enemy1
	ld de,#C000
	call load_file

	; title -> bank 7 at #C000
	ld a,PAGE7
	call set_page
	ld hl,name_title7
	ld de,#C000
	call load_file

	; main game -> #8000 (bank 2 fixed), page 2 selected for safety
	ld a,PAGE2
	call set_page
	ld hl,name_main
	ld de,#8000
	call load_file

	; Music tracks -> fixed bank 5 at #6300 (WON4 at #6300, EDGEA at #6600).
	; #6300 is above the loader (#6000..#6263) and above the stack (top #5FF0,
	; grows down) and below #8000 main code. Page 2 window mapping is untouched.
	ld hl,name_music
	ld de,#6300
	call load_file

	; Final page 0 and jump to main.
	ld a,PAGE0
	call set_page
	jp #8000

; ---------------------------------------------------------------------------
; Set 128K page at #C000. A = #10+#page. Preserves HL/DE.
; ---------------------------------------------------------------------------
set_page:
	push bc
	ld bc,#7FFD
	out (c),a
	pop bc
	ret

; ---------------------------------------------------------------------------
; Load file from TR-DOS.
; HL = pointer to filename (8 name + 1 ext), DE = load address
; ---------------------------------------------------------------------------
load_file:
	push de
	ld c,#13		; move file name to sys vars
	call #3D13
	ld a,c
	cp #FF
	jr z,.failed
	ld c,#0A		; find file
	call #3D13
	ld a,c
	cp #FF
	jr z,.failed
	ld c,#08		; read file descriptor
	call #3D13
	ld a,c
	cp #FF
	jr z,.failed
	pop hl			; load address
	ld de,(#5CEB)		; track/sector position
	ld a,(#5CEA)		; sector count
	ld b,a
	ld c,#05		; read sectors
	call #3D13
	ld a,c
	cp #FF
	ret nz
.failed:
	ld a,#02		; red border on TR-DOS error
	out (#FE),a
	di
.halt:
	halt
	jr .halt

; ---------------------------------------------------------------------------
; NZ if any keyboard key is pressed.
; ---------------------------------------------------------------------------
key_pressed:
	ld bc,#FEFE
	ld d,8
.row:
	in a,(c)
	cpl
	and #1F
	ret nz
	rlc b
	dec d
	jr nz,.row
	xor a
	ret

palette:
	db #00,#80,#F0,#1C,#E0,#10,#FC,#01
	db #81,#11,#13,#F3,#F1,#03,#1F,#FF

; TR-DOS filenames (8 name + 1 ext), space padded.
name_s0:	db "splash0 C"
name_s1:	db "splash1 C"
name_s2:	db "splash2 C"
name_s3:	db "splash3 C"
name_s4:	db "splash4 C"
name_tables:	db "tables  C"
name_uploads:	db "uploads C"
name_artstg:	db "artstg  C"
name_enemy1:	db "enemy1  C"
name_title7:	db "title7  C"
name_main:	db "main    C"
name_music:	db "music   C"

	assert $ <= #6300
	savebin "build/loader_trd.bin", #6000, $-#6000
	end start
