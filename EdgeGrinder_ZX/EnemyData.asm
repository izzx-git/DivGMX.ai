; Edge Grinder ZX - enemy animation phase 1 for bank 6.
; Phase 0 is staged in bank 4 and copied to fixed bank 5 at startup.

	org #C000
	incbin "build/assets/enemy_wave_phase1.bin"
