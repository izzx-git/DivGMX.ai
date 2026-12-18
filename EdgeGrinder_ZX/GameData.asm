; Edge Grinder ZX - explosion payload for the bank-4 BASIC-safe art stage.
; Startup copies it to fixed bank-5 address #4000 after the loader exits.

	org #4000

	incbin "build/assets/enemy_frames_hw_4sprite.bin",0,5120

	assert $ = #5400
