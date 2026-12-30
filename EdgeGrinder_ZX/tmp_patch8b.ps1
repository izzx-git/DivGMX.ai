$p='AssetsDemo_Game.asm'; $t=[IO.File]::ReadAllText($p)
$marker = "	; 25 fps game tick: two 1px scroll steps = one CPC pixel / 25 Hz."
if(-not $t.Contains($marker)) { 'NOT FOUND'; exit 1 }
# insert tick_50 label before marker
$t = $t.Replace($marker, "tick_50:`r`n$marker")
[IO.File]::WriteAllText($p,$t); 'ok'
