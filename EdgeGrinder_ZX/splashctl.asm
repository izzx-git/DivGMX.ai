	DEVICE ZXSPECTRUM48
	org #8000
start:
	; A = mode: 0=init L2 for splash screen0, 1=chunk1,2,3,4, 5=show+wait key+cleanup
	ld a,(#5C3A) ; not reliable; instead use entry points
	jr init
init:
	; called as USR 32768: setup L2 on, capture screen0 page0, clear/show
	di
	ld bc,#7FFD
	ld a,16
	out (c),a
	ld bc,#105B
	ld a,#0C
	out (c),a
	ld bc,#135B
	ld a,#01
	out (c),a
	; display off while loading? but want to show
	ld a,#0D
	ld (ctrl),a
	ld bc,#105B
	out (c),a
	ld a,#61
	ld bc,#135B
	out (c),a
	ld bc,#1F5B
	out (c),c
	ret
