$p='C:\Users\Admin\Documents\GitHub\DivGMX.ai\EdgeGrinder_ZX\AssetsDemo_Game.asm'
$t=[IO.File]::ReadAllText($p)
$old = @"
PAGE4_VALUE		equ 20		; bank 4, staging for bank-5 art
"@
$new = @"
PAGE4_VALUE		equ 20		; bank 4, BASIC-safe staging for bank-5 art
PAGE5_VALUE		equ 21		; fixed bank 5 holds explosions and enemy phase 0
PAGE6_VALUE		equ 22		; bank 6 holds enemy animation phase 1
"@
if(-not $t.Contains($old)){'NOT FOUND'; exit 1}
[IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
