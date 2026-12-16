; Edge Grinder ZX - data for page 5 (#4000..#7FFF), loaded by the second
; tape block.  Bank 5 is fixed at #4000 on the 128K, so the main program can
; read this data at any time, including while Layer-2 capture is active.
;
; Layout (the main program repeats these addresses as constants):
;   #6000  enemy_base_frames   5 frames x 512 bytes (one base frame per sprite
;                              ID used by waves 1..4; quadrants TL,TR,BL,BR)
;   #6A00  tile_char_ids       256 tiles x 16 character IDs (streamed map)
;   #7A00  end of data; the machine stack sits at #7F00.
;
; The second block is loaded above BASIC's RAMTOP (CLEAR 24575), so the loader
; program never touches it.

	org #6000

enemy_base_frames:
	incbin "build/assets/enemy_wave_frames.bin"

tile_char_ids:
	incbin "build/assets/tile_char_ids.bin"
