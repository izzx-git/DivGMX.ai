$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$t=$t.Replace('ENEMY_ANIM_BASE	equ #C000','ENEMY_BASE_FRAMES	equ #6000')
[IO.File]::WriteAllText($p,$t); 'ok'
