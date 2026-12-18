$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\EnemyData.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
; Edge Grinder ZX - CPC enemy base frames appended to the bank-4 art stage.
; Startup copies them to fixed bank-5 address #6000 after the loader exits.
; Sprite IDs 0..15 use the same order as the original CPC SpriteLookup.

	org #6000

	incbin "build/assets/enemy_wave_anim2_all.bin"

	assert $ = #8000
"@
$new = @"
; Edge Grinder ZX - enemy animation payload for bank 4.
; 16 IDs x 2 phases x 512 bytes = 16384 bytes. Paged in only during uploads.

	org #C000

	incbin "build/assets/enemy_wave_anim2_all.bin"

	assert $ = #0000
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
