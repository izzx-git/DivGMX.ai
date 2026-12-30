$p='AssetsDemo_Game.asm'; $t=[IO.File]::ReadAllText($p)
$old = "tick_50:`r`n`tcall stream_step`r`n`tld hl,(ring_x)`r`n`tdec hl`r`n`tcall draw_stars`r`n`tcall read_input`r`n`tcall player_tick`r`n`tcall commit_sprites`r`n`tcall update_panel`r`n`tjp game_tick_25"
$new = "tick_50:`r`n`t; 25 fps: run two 1px scroll steps + game logic every other 50 Hz frame.`r`n`tld a,(game_div)`r`n`txor 1`r`n`tld (game_div),a`r`n`tjp nz,.gfx_only`r`n`tcall stream_step`r`n`tcall stream_step`r`n`tld hl,(ring_x)`r`n`tdec hl`r`n`tcall draw_stars`r`n`tcall read_input`r`n`tcall player_tick`r`n`tcall commit_sprites`r`n`tcall update_panel`r`n`tjp game_tick_25`r`n.gfx_only:`r`n`tcall commit_sprites`r`n`tret"
if(-not $t.Contains($old)){
  # try lf
  $old2 = $old.Replace("`r`n","`n"); $new2=$new.Replace("`r`n","`n")
  if(-not $t.Contains($old2)){'NOT FOUND'; exit 1}
  [IO.File]::WriteAllText($p,$t.Replace($old2,$new2)); 'ok-lf'
} else {
  [IO.File]::WriteAllText($p,$t.Replace($old,$new)); 'ok'
}
