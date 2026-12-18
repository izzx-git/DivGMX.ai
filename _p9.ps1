$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\EnemyData.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
; Edge Grinder ZX - enemy animation payload for bank 4.
; 16 IDs x 2 phases x 512 bytes = 16384 bytes. Paged in only during uploads.

	org #C000

	incbin "build/assets/enemy_wave_phase0.bin"
	assert $ == #E000
	incbin "build/assets/enemy_wave_phase1.bin"
	assert $ == 0
"@
$new = @"
; Edge Grinder ZX - enemy animation payload for bank 4.
; Phase 0 at #C000, phase 1 at #E000 (16 IDs x 512 bytes each).

	org #C000
	incbin "build/assets/enemy_wave_phase0.bin"
	incbin "build/assets/enemy_wave_phase1.bin"
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
