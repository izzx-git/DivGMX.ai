# Edge Grinder asset and platform inventory

Source roots:

- CPC original: `External/EdgeGrinder/Amstrad CPC source code/`
- Scorpion GMX adaptation: `External/EdgeGrinder/EGGMX/`
- Port work: this directory, `EdgeGrinder_ZX/`

## What is in the CPC source

`README.txt` identifies the main pieces:

- `Compiled_Main3.asm`: game logic, interrupt/frame code, collisions, animation, movement, zoom, wave data.
- `EG_Panel.asm`: title/panel fonts, tables and panel data.
- `BackgroundBank.asm`: tile writer, level map and tile data.
- `CompiledSpriteBank2.asm`: player/laser sprite frames and wave data; other banks hold normal/strobed sprite frames.
- `Music/EDGEA.SKS`, `Music/WON4.SKS`: original Arkos/AY songs.

Measured source tables:

- `EG_Tiles_Formatted.asm`: 4096 data bytes.
- `EG_Map_Formatted.asm`: 1510 `defb` values, including the end marker appended by `BackgroundBank.asm`.
- `Char_Graphic5.ASM`: 4096 data bytes.
- `EG_Panel.asm`: 2566 explicit `defb` bytes plus reserved/fill regions.

The CPC table sizes and writer address pattern indicate:

- `Char_Graphic5.ASM`: 4096 bytes = 256 characters × 16 bytes. Each character is 4 CPC pixels wide × 8 pixels high in Mode 0 (two packed bytes per raster row).
- `EG_Tiles_Formatted.asm`: 4096 bytes = 256 tiles × 16 character IDs (4×4 characters). Each source tile is 16×32 CPC pixels.
- Duplicating each CPC pixel horizontally turns one 4×8 character into one 8×8 logical hardware tile. Thus the 256 source characters fit exactly in the card's 256 tile-pattern slots.
- A CPC tile becomes a 4×4 block of hardware tiles. The game playfield is 5 source tiles high = 160 pixels; the panel fills the remaining 40 of the 200 raster lines.
- Tilemap MODE b2 now selects CPC geometry: a 320×200 frame centered vertically in the 320×240 output, with 20-line top/bottom margins, a 160-line scrolling playfield, and tile rows 20..24 fixed for the 40-pixel panel.
- CPC character raster rows are stored in order 1,2,4,3,7,8,6,5; the converter now restores logical row order. `Block_Writer4.asm` also applies `RRCA` to the second byte of each pair, so the two CPC pixels are swapped on alternating stored rows.

The first ten CPC map columns (starting at the original `Map+40` pointer) expand to an 800-entry hardware playfield map and reference 94 distinct character IDs. This is a useful first-screen sanity check; later streamed columns may use more of the 256-pattern set.

The first conversion run has generated:

- `EdgeGrinder_ZX/build/assets/tile_patterns_4bpp.bin` — 8192 bytes.
- `EdgeGrinder_ZX/build/assets/initial_map_40x30.bin` — 1200 bytes.
- `EdgeGrinder_ZX/build/assets/panel_patterns_4bpp.bin` — 5120 bytes (160 patterns from original CPC panel data).
- `EdgeGrinder_ZX/build/assets/panel_map_40x30.bin` — 1200 bytes.
- `EdgeGrinder_ZX/build/assets/level_map_columns_5tiles.bin` — 1470 bytes, 294 CPC map columns starting at `Map+40`.
- `EdgeGrinder_ZX/build/assets/level_column_char_ids.bin` — 23520 bytes, 80 source character IDs per map column.
- `EdgeGrinder_ZX/build/assets/tile_char_ids.bin` — 4096 bytes, 256 tiles × 16 character IDs (`[tile][charY*4+charX]`) for the runtime column streamer.
- `EdgeGrinder_ZX/build/assets/char_pixels_8bpp.bin` — 8192 bytes, 256 characters × 4 CPC pixel columns × 8 raster rows of RRRGGGBB bytes (`[char][pixel][row]`); verified against the packed initial viewport (all 51200 pixels match).
- `EdgeGrinder_ZX/build/assets/cpc_palette_codes.bin` and `game_palette_rrrgggbb.bin` — 16 bytes each.
- `EdgeGrinder_ZX/build/assets/player_frames_cpc_mode0.bin` — 924 bytes, seven 12×22 CPC player frames (six Mode-0 bytes per raster row).
- `EdgeGrinder_ZX/build/assets/player_frames_hw_4sprite.bin` — 3584 bytes, seven frames × four 16×16 4bpp quadrants (patterns 0..27).
- `EdgeGrinder_ZX/build/assets/player_frame0_hw_4sprite.bin` — 512 bytes, frame 0 only.
- `EdgeGrinder_ZX/build/assets/player_frames_preview.png` — scaled preview of the converted frames.

`EdgeGrinder_ZX/assets_demo.tap` expands the packed CPC playfield into 8bpp Layer 2 and uses the tilemap for the original CPC panel art. It is a static format test; dynamic score/lives and gameplay scrolling are not ported yet.
Character ID 255 is not referenced by the CPC tile table. The converter reserves pattern 255 as an all-zero tile for unused rows; the demo enables tilemap colour-0 transparency so these unused rows do not cover Layer 2. The CPC panel blocks are extracted from original `EG_Panel.asm`, not the Scorpion binaries. Their eight blocks are screen-interleaved (source block = raster row modulo 8) and are decoded as direct Mode-0 bytes, without the character writer's alternating-pixel swap. They are tiled into map rows 1..4; row 0 is the 8-pixel spacer. CPC geometry wraps the fixed panel's game Y=168..199 to those tilemap rows.

The decoded initial playfield preview contains an intentional black interval at source rows 48..95; a second small ship/artwork is present lower down in the source image. `assets_demo_l2_diag.tap` disables the tilemap to determine whether that lower artwork is being hidden by layer mixing or is missing from Layer-2 output itself.

The Layer-2 capture loop writes through CPU addresses `#C000..#FFFF`, which also modify ordinary Spectrum RAM. Any lookup table read during capture must therefore remain below `#C000`; the demo's RRRGGGBB palette table is placed before the playfield bitmap for this reason. Dynamic panel digits must also be pixel-aligned across 8×8 tile boundaries, not constrained to whole tiles.

Horizontal stream format: one CPC map column is five tile IDs, 16 CPC pixels wide and 160 pixels high. It expands to four 8×8 character columns × twenty rows (80 character IDs), then to 32×160 Layer-2 pixels. `Block_Writer4.asm` advances `MapPointer` by five bytes every 16 CPC scroll steps. The first ten exported columns were compared with the initial viewport conversion: all 800 character IDs match.

`EdgeGrinder_ZX/assets_demo_player.tap` adds the original CPC player sprite (centered in the 320×240 output). The frames come from the compiled CPC code in `EG_Sprites_Player.asm`: each frame is eleven `ld l,(ix+0)` row-pair groups, and `res/set 3,h` selects the top or bottom raster row of the pair, so the source is 22 raster rows × six Mode-0 bytes (12 pixels). Doubling each CPC pixel gives 24×22, split into four 16×16 hardware sprites with palette index 0 filling the unused area; sprite transparent index 0 and palette window 1 (`#2A5B` = 1) make those pixels see-through, so the sprite reuses the same 16 game colours as Layer 2. The parsed CPC source was verified byte-for-byte against `EGGMX/ConvertGFX/SpritesPartPlayer.bin` (128-byte frames, 21-row order: odd offsets = top row of pair, even offsets = bottom row, last row = bytes 120..125).

`EdgeGrinder_ZX/assets_demo_scroll.tap` is the horizontal streaming prototype. It fills the 320×160 Layer-2 ring window with the first 160 CPC pixel columns and then, on every second 50 Hz interrupt (25 fps), advances the hardware Layer-2 scroll by 2 ZX pixels (one CPC pixel) and redraws the wrapped-in 32-pixel column from `tile_char_ids.bin` and `char_pixels_8bpp.bin`. Every 16 steps a new 5-tile map column is fetched from `level_map_columns_5tiles.bin`. All streaming tables and variables live below `#C000`; the Layer-2 capture page is reset per column and incremented on each 16 KB page boundary, and the stack is moved to `#7F00` so stack writes are not captured.

The scroll demo is double-buffered across the Layer-2 main and shadow screens: both screens are initialized with the viewport while display is off, then every frame is built and written only into the hidden screen (capture target bit 6 of `#135B` opposite to visible display bit 3). Because a hidden screen misses the previous and current ring columns, both are written into it before flipping display/capture bits together (`xor #48`). The visible screen is never modified during scanout. Scroll, display and capture registers are published together and latched on monitor vblank via `#1F5B`.

`EdgeGrinder_ZX/assets_demo_scroll50.tap` / `AssetsDemo_Scroll50.asm` is the 1 ZX pixel per 50 Hz interrupt variant (same speed: 50 ZX px/s; one ZX pixel is half a CPC pixel). It writes 1-pixel-wide columns, fetches a new map column every 32 interrupts and rebuilds the character table every 8 interrupts. It uses three Layer-2 screens cycling 0 -> 1 -> 2 -> 0; the screen shown three steps ago is rebuilt with the previous two columns plus the current one, then scroll and display screen are published and committed on monitor vblank (`#1F5B`). The column/scroll logic of both variants was verified with full-viewport simulations (480 steps for 25 fps / 2 px and 960 steps for 50 Hz / 1 px), including every 16 KB page-boundary alignment. The 50 Hz build was verified on hardware on 16.12.2026: smooth scroll, no right-edge strips, no left-edge strip and no debug bands, with the panel and player sprite correctly placed.

These are strong deductions from byte counts and `Block_Writer4.asm`; the converter should still validate them with a decoded sample before converting the full level.

The CPC tile/map path is not a direct bitmap renderer:

- `Block_Writer4.asm` builds a vertical column buffer, selects alternating left/right source pixels according to `scroll_step`, and writes a new column at scroll boundaries.
- It processes 5 map tiles per vertical column; each tile contributes 4 character rows. The map pointer advances by 5 when a new tile column is needed.
- The source comments state the CPC screen is 20 character rows high. The scroll/update cadence is one column per 16-pixel movement.
- This column writer is a good reference for game logic and scroll cadence, but the ZX port should feed the hardware tilemap instead of composing CPC screen bytes.

## Important Scorpion conversion references

- `EGGMX/ConvertGFX/Source/ConvertEG/Program.cs` shows CPC Mode 0's 2-pixels-per-byte bit order and the 27 firmware/hardware colour tables. It remaps those 27 colours down to the normal Spectrum 8-colour palette, so its final palette reduction is not suitable for DivGMX.
- `EGGMX/ConvertGFX/Source/ConvertEG2/Program.cs` reorders CPC sprite data into the older Scorpion sprite layout (128 records, 128 bytes each). Reuse only the byte-order explanation as needed; our sprite patterns are 16x16 4bpp, 128 bytes each, with left/even pixel in the high nibble.
- `EGGMX/ConvertGFX/GamePalette.asm` contains the 16 CPC hardware palette entries chosen for gameplay:

  `54 5C 43 44 56 4C 47 58 5F 4B 59 5E 53 57 5D 54`

  These should be converted to our 8-bit `RRRGGGBB` palette, preserving 16 simultaneous colours. The same index order must be used by background tiles, player/enemy sprites, and the panel.
- `EGGMX/ArkosTrackerPlayer_CPC_MSX.asm` has a GMX-specific AY output branch: register select at `#FFFD`, data at `#BFFD`. It is a useful starting point for AY output but must be checked for timing and bank/page interactions on a standard ZX Spectrum 128K.
- `EGGMX/EG_Move3.asm` scans the Kempston joystick with `IN A,(31)` and reads keyboard rows into `KBmatrixbuf` from the interrupt. `ReadJoystick` prioritizes Kempston, then QAOP, then cursor keys; fire is debounced to avoid auto-fire. The key matrix scan is Spectrum-like, but its interrupt buffer and special Scorpion keys/page state are platform-specific.
- Scorpion memory paging (for example `#78FD` and the `DEVICE ZXSPECTRUM256` layout) is not compatible with the standard ZX 128K paging register. Keep the game data banking abstracted and implement a separate standard-ZX loader/page map.

## Existing asset sizes in EGGMX

| Asset | Bytes | Notes |
|---|---:|---|
| `GamePalette.bin` | 16 | 16 selected CPC colours |
| `char_graphic5.bin` | 4096 | Character/tile graphic data |
| `SPRITES.bin` | 16384 | Compiled sprite data |
| `SPRITESS.bin` | 16384 | Alternate/strobed sprite set |
| `SpritesPartPlayer.bin` | 896 | Player sprite pieces |
| `SpritesPartPlayerGrind.bin` | 896 | Grind animation pieces |
| `SpritesPartLaser.bin` | 768 | Laser pieces |
| `PanelBlock0..7.bin` | 8 × 320 | Panel data blocks |
| `EG_GameFont.bin` | 224 | Game font |
| `LOADSCR.bin` | 16384 | Scorpion loader/title screen data; inspect format before reuse |

These are Scorpion-converted outputs, not yet validated as source assets for the DivGMX renderer. Prefer the original CPC source/data where available, and write a converter that emits our tilemap, sprite-pattern, and palette formats.

## Planned conversion

1. Decode each CPC Mode 0 byte into two 4-bit colour indices. For source byte bits `b7..b0`, the first/left CPC pixel has index bits `(b7,b3,b5,b1)` as bits `(0,1,2,3)`; the second/right pixel has `(b6,b2,b4,b0)` as bits `(0,1,2,3)`. This is the permutation used by `ConvertEG`.
2. Expand each CPC pixel horizontally by 2 to produce the 320-pixel gameplay width. For the 8bpp layer-2 target, map each CPC palette index to an `RRRGGGBB` byte; preserve the selected 16-colour palette.
3. Decode the 256 character patterns into 8×8 hardware tiles and each 4×4-character source tile into a 4×4 block of hardware map entries. Stream the scrolling columns into the hardware's 40×30 ring map; reserve 20 map rows for the 160-line playfield and five rows for the panel.
4. Convert 16x16 CPC sprite frames into our 16x16 4bpp sprite patterns. Since CPC source pixels become two adjacent logical X pixels, verify whether packing can be done without a shifted variant; only one sprite alignment should be necessary.
5. Prototype one stationary screen, then horizontal scrolling, then player animation and panel updates.
