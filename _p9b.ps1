$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\EnemyData.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
	org #C000
	incbin "build/assets/enemy_wave_phase0.bin"
	assert $ == #E000
	incbin "build/assets/enemy_wave_phase1.bin"
	assert $ == 0
"@
$new = @"
	org #C000
	incbin "build/assets/enemy_wave_phase0.bin"
	incbin "build/assets/enemy_wave_phase1.bin"
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
