param(
    [string]$Sym = "assets_demo_game.sym",
    [string]$ExplosionBin = "build\game_data.bin",
    [string]$EnemyBin = "build\enemy_data.bin",
    [string]$OutputDir = "build"
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot | Split-Path -Parent
$assets = Join-Path $root "build/assets"
$main = [System.IO.File]::ReadAllBytes((Join-Path $root "assets_demo_game.bin"))
$symText = [System.IO.File]::ReadAllText((Join-Path $root $Sym))
$explosions = [System.IO.File]::ReadAllBytes((Join-Path $root $ExplosionBin))
$enemies = [System.IO.File]::ReadAllBytes((Join-Path $root $EnemyBin))

if ($main.Length -gt 16384) {
    throw "Main game code/state must fit the fixed bank-2 16 KB window, got $($main.Length) bytes"
}
if ($symText -notmatch "(?m)^main_image_end:\s+EQU\s+0x([0-9A-Fa-f]+)\s*$") {
    throw "main_image_end not found in $Sym; rebuild the game with symbols first"
}
if ($explosions.Length -ne 5120) { throw "Expected 5120 explosion bytes, got $($explosions.Length)" }
if ($enemies.Length -ne 8192) { throw "Expected 8192 enemy phase-1 bytes, got $($enemies.Length)" }
if ([Convert]::ToInt32($Matches[1], 16) -gt 0xC000) {
    throw "Main game image extends into the switchable #C000 window"
}

function Add-Bytes($list, [byte[]]$bytes) {
    $list.AddRange($bytes)
}

# Bank 1 C000 window: palette and renderer tables used while bank 0 is
# temporarily paged out of the CPU write-capture window.
$tables = New-Object 'System.Collections.Generic.List[byte]'
Add-Bytes $tables ([System.IO.File]::ReadAllBytes((Join-Path $assets "game_palette_rrrgggbb.bin")))
Add-Bytes $tables ([System.IO.File]::ReadAllBytes((Join-Path $assets "char_pixels_8bpp.bin")))
Add-Bytes $tables ([System.IO.File]::ReadAllBytes((Join-Path $assets "level_map_columns_5tiles.bin")))
Add-Bytes $tables ([System.IO.File]::ReadAllBytes((Join-Path $assets "tile_char_ids.bin")))
if ($tables.Count -ne 13774) { throw "Runtime table layout changed: got $($tables.Count) bytes" }

# Bank 3 C000 window: startup uploads, CPC glyphs, and the original grind
# frames. Grind art is swapped into the player's existing 28 pattern slots.
$uploads = New-Object 'System.Collections.Generic.List[byte]'
Add-Bytes $uploads ([System.IO.File]::ReadAllBytes((Join-Path $assets "panel_patterns_4bpp.bin")))
Add-Bytes $uploads ([System.IO.File]::ReadAllBytes((Join-Path $assets "panel_map_40x30.bin")))
Add-Bytes $uploads ([System.IO.File]::ReadAllBytes((Join-Path $assets "player_frames_hw_4sprite.bin")))
Add-Bytes $uploads ([System.IO.File]::ReadAllBytes((Join-Path $assets "laser_hw.bin")))
for ($i = 0; $i -lt 5; $i++) {
    $pattern = New-Object byte[] 128
    $pattern[0] = 0xAA
    Add-Bytes $uploads $pattern
}
for ($i = 0; $i -lt 5; $i++) {
    $pattern = New-Object byte[] 128
    $pattern[0] = 0x44
    Add-Bytes $uploads $pattern
}

$digits = New-Object 'System.Collections.Generic.List[byte]'
foreach ($line in [System.IO.File]::ReadAllLines((Join-Path $root "panel_digits.asmdata"))) {
    if ($line -match '^\s*db\s+([0-9,]+)\s*$') {
        foreach ($value in ($Matches[1] -split ',')) {
            $digits.Add([byte]([int]$value -band 255))
        }
    }
}
if ($digits.Count -ne 416) { throw "Expected 416 panel digit/life bytes, got $($digits.Count)" }
Add-Bytes $uploads $digits.ToArray()
$grindFrames = [System.IO.File]::ReadAllBytes((Join-Path $assets "player_grind_frames_hw_4sprite.bin"))
if ($grindFrames.Length -ne 3584) { throw "Expected 3584 grind-frame bytes, got $($grindFrames.Length)" }
Add-Bytes $uploads $grindFrames
if ($uploads.Count -ne 15440) { throw "Upload data layout changed: got $($uploads.Count) bytes" }

# Bank 4 C000 window: BASIC-safe art staging. The first 5120 bytes (explosions)
# are copied to fixed bank 5 at startup; enemy phase 0 stays at bank 4 #D400.
# explosions (5120) + enemy phase 0 (8192) = 13312 bytes.
$phase0 = [System.IO.File]::ReadAllBytes((Join-Path $assets "enemy_wave_phase0.bin"))
if ($phase0.Length -ne 8192) { throw "Expected 8192 enemy phase-0 bytes, got $($phase0.Length)" }
$art = New-Object 'System.Collections.Generic.List[byte]'
Add-Bytes $art $explosions
Add-Bytes $art $phase0
if ($art.Count -ne 13312) { throw "Art staging block must be 13312 bytes, got $($art.Count)" }

# Bank 6 C000 window: enemy phase 1 frames, paged in only during uploads.
$phase1Block = New-Object 'System.Collections.Generic.List[byte]'
Add-Bytes $phase1Block $enemies
if ($phase1Block.Count -ne 8192) { throw "Enemy phase-1 bank must be 8192 bytes, got $($phase1Block.Count)" }

$out = Join-Path $root $OutputDir
[System.IO.Directory]::CreateDirectory($out) | Out-Null
[System.IO.File]::WriteAllBytes((Join-Path $out "game_tables.bin"), $tables.ToArray())
[System.IO.File]::WriteAllBytes((Join-Path $out "game_uploads.bin"), $uploads.ToArray())
[System.IO.File]::WriteAllBytes((Join-Path $out "game_art_stage.bin"), $art.ToArray())
[System.IO.File]::WriteAllBytes((Join-Path $out "game_enemy_phase1.bin"), $phase1Block.ToArray())
Write-Host "Wrote bank-1 runtime tables: $($tables.Count) bytes"
Write-Host "Wrote bank-3 upload/panel data: $($uploads.Count) bytes"
Write-Host "Wrote bank-4 art staging (explosions+phase0): $($art.Count) bytes"
Write-Host "Wrote bank-6 enemy phase-1: $($phase1Block.Count) bytes"
