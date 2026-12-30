# Edge Grinder ZX prototype

This folder is separate from the videocard firmware. Current milestone: the CPC
playfield streams smoothly in Layer 2 at 50 Hz with vblank-atomic commits, the
tilemap layer shows the fixed status panel, and the original CPC player and enemy
sprites are displayed by the hardware sprite layer. Full game logic and sound
are not ported yet.

## Build asset data

From this directory:

```powershell
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcAssets.ps1
```

Outputs are written to `build\assets\`:

- `tile_patterns_4bpp.bin` — 256 8×8 patterns, 32 bytes each.
- `initial_map_40x30.bin` — initial CPC viewport expanded to the 40×30 hardware map; rows 20–29 use the reserved blank character.
- `playfield_160x160_cpc4bpp.bin` — packed CPC Mode 0 pixel indices for the first 160×160 playfield.
- `level_map_columns_5tiles.bin` — 294 CPC map columns × 5 tile IDs (1470 bytes).
- `level_column_char_ids.bin` — 80 source character IDs per map column (23520 bytes).
- `tile_char_ids.bin` — 256 tiles × 16 character IDs (`[tile][charY*4+charX]`, 4096 bytes), used by the runtime streamer.
- `char_pixels_8bpp.bin` — 256 characters × 4 CPC pixel columns × 8 rows of RRRGGGBB bytes (`[char][pixel][row]`, 8192 bytes). Self-checked against the packed initial viewport: all 51200 pixels match.
- `panel_patterns_4bpp.bin` / `panel_map_40x30.bin` — original CPC panel art and fixed tilemap.
- `cpc_palette_codes.bin` — source CPC hardware palette codes.
- `game_palette_rrrgggbb.bin` — closest DivGMX RRRGGGBB values for those 16 pens.
- `manifest.txt` — geometry and format notes.

## Build and run the assets demo

```powershell
& ..\External\ESCR-Test\sjasmplus.exe --raw=assets_demo.bin AssetsDemo.asm
powershell -ExecutionPolicy Bypass -File .\build_tap.ps1
```

Load `assets_demo.tap` on the Spectrum. It expands the CPC playfield horizontally
and writes the 320×160 8bpp image into Layer 2 at logical Y=20..179. The tilemap
shows the original CPC panel blocks in the bottom 32 lines; an 8-line spacer
separates it from the playfield. Scores/lives are not dynamic yet.

The converter restores CPC character raster order `1,2,4,3,7,8,6,5` and
applies the writer's alternating-byte rule, swapping the two pixels in every
second stored raster row. The current `assets_demo.tap` includes this correction.
Main gameplay pixels are Layer 2; tilemap is reserved for the fixed status
panel, converted from the original CPC `EG_Panel.asm` data.
In CPC geometry the fixed panel wraps to tilemap rows 1..4 (row 0 is its
8-pixel spacer). Panel blocks use CPC screen-interleaved row order and direct
Mode-0 pixel packing, without the character-writer swap. Tilemap colour 0 is
transparent so unused map cells leave Layer 2 visible.

The demo expects the currently programmed DivGMX SOF with CPC geometry
(`#345B` MODE bit 2) and tilemap commit (`#3F5B`).

## Build and run the player sprite prototype

```powershell
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcPlayerSprites.ps1
& ..\External\ESCR-Test\sjasmplus.exe --raw=assets_demo_player.bin AssetsDemo_Player.asm
powershell -ExecutionPolicy Bypass -File .\build_tap.ps1 -Bin assets_demo_player.bin -Tap assets_demo_player.tap
```

`assets_demo_player.tap` shows the same playfield and panel plus original CPC
player frame 0 on the hardware sprite layer, centered in the 320×240 output.
Each 12×22 CPC frame is doubled horizontally to 24×22 and split into four 16×16
sprite quadrants (patterns 0..27 for the seven frames), with palette index 0
transparent. The sprite layer runs at priority 3, so it draws above both Layer 2
and the tilemap panel.

## Build the enemy sprite data

```powershell
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcEnemySprites.ps1
```

The converter reads `SPRITES.BIN` and `SPRITESS.BIN` directly from the original
`edge_build.dsk`, resolves the interleaved sectors through the AMSDOS catalogue,
and writes to `build\assets\`:

- `enemy_frames_cpc_mode0.bin` / `enemy_frames_strobed_cpc_mode0.bin` -- the
  original 128 frames x 128 bytes (126 bytes of art plus two zero bytes).
- `enemy_frames_hw_4sprite.bin` / `enemy_frames_strobed_hw_4sprite.bin` --
  each 12x21 Mode-0 frame expanded to 24x21 pixels and split into four
  transparent 16x16 hardware patterns (512 bytes per frame).
- `enemy_demo_patterns.bin` -- nine selected frames in the demo pattern order.
- `enemy_wave_frames_all.bin` -- sixteen base frames in CPC wave-data sprite ID order 0..15 (`SpriteLookup` frames 19, 24, 30, 34, 40, 46, 52, 58, 65, 71, 77, 85, 93, 101, 107, 113).
- `enemy_wave_phase0.bin` / `enemy_wave_phase1.bin` -- each ID's base frame and the following CPC animation frame (8192 bytes each). Phase 0 stays in bank 4 at `#D400` after staging; phase 1 is loaded into bank 6 at `#C000`.
- `enemy_frames_preview.png` -- the whole bank decoded with the CPC palette.

A stored frame has ten raster-row pairs, each pair written bottom row first
(`byte 12*p + 2*c`), top row second (`byte 12*p + 2*c + 1`), followed by the
21st row at bytes 120..125. The first ten frames are explosions; frames 19..118
are the sixteen normal enemy animations listed by `SpriteLookup`.

## Build and run the streaming scroll prototype

```powershell
& ..\External\ESCR-Test\sjasmplus.exe --raw=assets_demo_scroll.bin AssetsDemo_Scroll.asm
powershell -ExecutionPolicy Bypass -File .\build_tap.ps1 -Bin assets_demo_scroll.bin -Tap assets_demo_scroll.tap
```

`assets_demo_scroll.tap` keeps the playfield in a 320×160 Layer-2 ring buffer and
streams one CPC pixel column (two ZX pixels) into it every second 50 Hz interrupt
(25 fps), using `#145B/#155B` horizontal scroll modulo 320. Every 16 game steps
it fetches the next 5-tile map column and rebuilds the 20-character lookup table
for the new character column. The initial 160 CPC pixel columns are generated
with the same routine, so no packed 320×160 bitmap is needed in memory. Source
tables (`game_palette_rrrgggbb.bin`, `char_pixels_8bpp.bin`,
`level_map_columns_5tiles.bin`) stay below `#C000`; `tile_char_ids.bin` moved to
the page-5 block (`#6A00`) when the enemy data took its place. The CPU's own stack
is moved to `#7F00` so pushes are not
captured into Layer 2 while capture stays enabled. The fixed panel and centered
player sprite are included.

The scroll demo uses Layer-2 double buffering via the main and shadow screens:

- Both screens are initialized with the initial viewport while Layer-2 display is
  disabled (`#105B` bit 0 = 0).
- During gameplay `#135B` bit 3 selects the visible display screen and bit 6
  selects the capture target; they are always opposite. All drawing goes into the
  hidden screen only, so the visible screen is never written while scanned.
- A hidden screen misses the previous and current ring columns, so both columns
  are written into it before the flip. Then scroll, display screen and capture
  screen are published together and committed on the next monitor vblank by
  writing `#1F5B`, alternating visible main/shadow.

`assets_demo_scroll50.tap` (`AssetsDemo_Scroll50.asm`) is the 1 ZX pixel / 50 Hz
variant: it advances the Layer-2 scroll by 1 pixel on every 50 Hz interrupt and
writes one 1-pixel-wide column per step (one ZX pixel = half a CPC pixel because
CPC pixels are doubled horizontally). Horizontal speed is unchanged (50 ZX
px/s = 25 CPC px/s); a new map column is fetched every 32 interrupts and the
character lookup table is rebuilt every 8 interrupts.

The 50 Hz variant uses three Layer-2 screens (0 -> 1 -> 2 -> 0). The screen that
was displayed three steps ago is free, so it misses the previous two 1-pixel
columns and the current one; all three are written into it before the commit.
Scroll and display screen are published together and latched on the next monitor
vblank (`#1F5B`), so the visible picture never changes mid-frame. Simulated
viewport checks pass for 480 steps (25 fps / 2 px) and 960 steps (50 Hz / 1 px),
including all 16 KB page crossings.

`assets_demo_game.tap` adds player control, stars, animated enemy waves and combat
to the 50 Hz streamer. Game logic/animation run at 25 fps while the map scroll
advances one ZX pixel per 50 Hz interrupt. Heavy sprite/panel pattern uploads are
limited to one per 50 Hz frame so scroll speed stays stable during deaths and
explosions. BASIC first loads a tiny machine-code
stub at `#8000`; the stub configures Layer-2 capture, writes the splash palette
and later waits for a key. BASIC then loads the converted CPC loading screen
directly into video memory in 16 KB chunks at `#C000` (the image is never copied
into CPU RAM), waits for a key, then loads code into bank 2 at `#8000`, renderer
tables into bank 1, upload assets into bank 3, stages explosions and enemy phase
0 in bank 4 (only explosions are copied to fixed bank 5 at startup), and loads
enemy phase 1 directly into bank 6.

```powershell
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcPlayerSprites.ps1
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcEnemySprites.ps1
powershell -ExecutionPolicy Bypass -File .\Tools\Convert-CpcPanelDynamics.ps1
& ..\External\ESCR-Test\sjasmplus.exe --raw=build\game_data.bin --sym=build\game_data.sym GameData.asm
& ..\External\ESCR-Test\sjasmplus.exe --raw=build\enemy_data.bin --sym=build\enemy_data.sym EnemyData.asm
& ..\External\ESCR-Test\sjasmplus.exe --raw=assets_demo_game.bin --sym=assets_demo_game.sym AssetsDemo_Game.asm
powershell -ExecutionPolicy Bypass -File .\Tools\Build-GameLoadBlocks.ps1
powershell -ExecutionPolicy Bypass -File .\build_splash.ps1
& ..\External\ESCR-Test\sjasmplus.exe --raw=build\splash_stub.bin --sym=build\splash_stub.sym SplashStub.asm
powershell -ExecutionPolicy Bypass -File .\build_tap.ps1 -Bin assets_demo_game.bin -Tap assets_demo_game.tap -SplashStub build\splash_stub.bin -SplashStubAddr 32768 -SplashWaitAddr 33024 -Splash0 build\assets\splash_l2\splash_0.bin -Splash1 build\assets\splash_l2\splash_1.bin -Splash2 build\assets\splash_l2\splash_2.bin -Splash3 build\assets\splash_l2\splash_3.bin -Splash4 build\assets\splash_l2\splash_4.bin -Bin2 build\game_tables.bin -Addr2 49152 -Page2 17 -Bin3 build\game_uploads.bin -Addr3 49152 -Page3 19 -Bin4 build\game_art_stage.bin -Addr4 49152 -Page4 20 -Bin5 build\game_enemy_phase1.bin -Addr5 49152 -Page5 22 -MainAddr 32768 -MainPage 18 -FinalPage 16
```

The BASIC loader uses `CLEAR 24575` and follows this sequence:

The TAP builder encodes `OUT` with the 128K BASIC token `#DF` (`#D3` is `OPEN #`).

```basic
10 CLEAR 24575
20 OUT 32765,16
30 LOAD "" CODE 32768: RANDOMIZE USR 32768 : REM L2 setup + palette (bank 0 scratch at #C000)
50 OUT 4187,13: LOAD "" CODE 49152  : REM splash chunk 0 -> L2 page 0
70 OUT 4187,45: LOAD "" CODE 49152  : REM chunk 1 -> page 1
90 OUT 4187,77: LOAD "" CODE 49152  : REM chunk 2 -> page 2
110 OUT 4187,109: LOAD "" CODE 49152 : REM chunk 3 -> page 3
130 OUT 4187,141: LOAD "" CODE 49152 : REM chunk 4 -> page 4
150 RANDOMIZE USR 33024                : REM show, wait key, hide Layer-2
160 OUT 32765,17: LOAD "" CODE 49152 : REM game tables
180 OUT 32765,19: LOAD "" CODE 49152 : REM uploads/panel
200 OUT 32765,20: LOAD "" CODE 49152 : REM explosions+enemy phase0
220 OUT 32765,22: LOAD "" CODE 49152 : REM enemy phase1
240 OUT 32765,18: LOAD "" CODE 32768 : REM main code
260 OUT 32765,16: RANDOMIZE USR 32768
```

`build_splash.ps1` converts the original CPC Mode-0 `LOADSCR.bin`
(8 interleaved 2048-byte blocks, 200 raster rows x 80 bytes, de-interleaved as
`(y mod 8)*2048 + floor(y/8)*80`). Each Mode-0 byte holds two 4-bit pen indices
(left = bits 7,3,5,1; right = bits 6,2,4,0), matching `ConvertEG/Program.cs`
and `Tools/Convert-CpcAssets.ps1`; each CPC pixel is doubled horizontally and
centered at y=20 in 320x240. The palette comes from `LoaderPalette.bin` /
`Loader128k.asm .LoadScrCols` as CPC firmware colour numbers 0..26 (not GA
hardware codes), quantized to the card's RRRGGGBB using the same levels as
`Tools/Convert-CpcAssets.ps1`.

The 128K paging values keep ROM 1 selected while BASIC is running. Bank 2 is
loaded at `#C000`, which is the same physical RAM as its fixed `#8000` window;
the game code and variables fit below `#C000`. Banks 1 and 3 hold the runtime
map tables and upload-only art. Bank 4 holds explosions at `#C000` and enemy
phase 0 at `#D400`; bank 6 holds enemy phase 1 at `#C000`. No BASIC load writes
to page 5, so its ULA bitmap and system variables at `#5B00..#5FFF` remain
untouched during loading.

After BASIC exits, startup disables capture and copies only the explosion block
from bank 4 `#C000` to fixed page-5 `#4000..#53FF`. Enemy phase 0 is **not**
copied over `#6000..#7FFF`: that region holds terrain/star history at `#5400`,
the IM2 vector at `#5BFF` and the stack at `#5FF0`. At runtime, code pages bank 1
only while reading renderer tables, then restores bank 0 before Layer-2 capture
writes through `#C000`. It pages bank 4 while uploading enemy phase 0, bank 6
while uploading enemy phase 1, and bank 3 while updating panel digits.
Explosions remain directly accessible in fixed bank 5. The temporary `EI/RET`
handler stays in fixed bank 2 below `#C000`.

The player movement step is 4 ZX pixels horizontally and 4 raster rows
vertically per game tick; game logic and animation run at 25 fps.
The seven original CPC frames advance every second game tick (12.5 Hz). All 28
player patterns are uploaded once; each frame is shown by positioning its four
quadrants and setting their visible bit, then committing the sprite table with
`#2B5B`. Enemy patterns start at 28: each of the six CPC enemy slots owns four
patterns (28 + slot*4), 52..53 hold the laser and 54..63 the stars. Input is Kempston (`#1F`), QAOP +
Space, or the Sinclair 1 key set (`6` left, `7` right, `8` down, `9` up, `0`
fire). Release fire between shots; only one laser can be active. The
24×21 player art is kept inside the 320×160 playfield and the ship may cross the
whole 320-pixel field (X 0..296), matching the Scorpion GMX version of the game.

## Enemy wave engine

`ProcessWave` and the enemy part of `MoveSprites` from `EG_WaveList2.asm` /
`EG_Move3.asm` are ported. Six 16-byte slot records are used (X, Y, move 1, move
2, rocker, timer reset, sprite ID, shield, movement timer, art index, upload
state, pattern block, visible flag). A slot is free when X has bit 7 set, exactly
like the CPC `cp a,128`.

- Both playfields start black. Layer-2 uses double buffering (screens 0 and 1),
  so each 50 Hz step writes only the previous and current 1-pixel columns into
  the capture target before arming the `#1F5B` vblank commit. The first map
  column is blank (32 ZX pixels), so the player, ten stars and panel appear
  before terrain enters from the right. Stars use CPC positions and two green
  pens; terrain masks them using ten rows of samples in disabled ULA RAM
  (`#5400..#5A3F`).
- `process_wave` runs at 25 Hz. The CPC `WaveDelay` starts at 23; this port adds
  17 startup ticks so the map has begun entering from the right before the first
  enemy appears. All waits in the wave records remain byte-for-byte unchanged.
  When the delay reaches zero the next wave entry
  is spawned, `wait = 0` spawns the following entry in the same tick, and an entry
  that cannot be spawned because all slots are busy is skipped with its wait
  value applied.
- `move_enemies` runs every second 50 Hz interrupt, independently of player
  input; the map advances two ZX pixels in that same interval, matching one CPC
  pixel per wave/movement tick. It adds 2 to the movement timer (CPC runs at
  25 Hz, the timer is written twice per frame there), resets it when it passes
  the entry's reset
  point, then selects move 2 when the timer is above the rocker value and move 1
  otherwise. X steps by `(move & 7) - 2` CPC byte columns, Y by `(move >> 3) - 8`
  raster rows. Leaving X 11..101 or Y 2..191 frees the slot (`Y = 0`, `X = 128`),
  also as in the CPC original.
- The full `EG_Wave_Data_Converted.asm` list is embedded byte for byte (201
  wave entries followed by its two CPC `#FE` end-marker records). The demo
  restarts the list after 72 ticks instead of running the CPC end-of-game
  sequence.
- Art: each CPC wave-data sprite ID 0..15 uses the original `SpriteLookup`
  order and has two phases: the original base frame in bank 4 at `#D400` and
  the next CPC frame in bank 6 at `#C000`. Each frame is four 128-byte
  quadrants. On spawn, and on every phase change, a slot loads the current
  frame into its own four patterns (`#215B` index, `#265B = 0`, 128 bytes
  through `#255B` per quadrant). A shared budget allows up to three 512-byte
  uploads per 50 Hz interrupt (three, with active explosions taking priority). Slots stay visible across routine phase
  uploads (hiding them on scroll-only frames would make them flicker);
  spawn, explosion and removal hide the quadrants explicitly.
- Drawing: X is `(X_cpc - 16) * 4`. Player, enemy and laser sprite Y is
  rendered 10 rows above its CPC logic coordinate; movement and wave data remain
  unchanged. Stars retain their separate CPC-screen centering offset.
- Firmware (`zx_videocard/rtl/video/sprites.vhd`): sprite X wraps at 512.
  In 320x240, 0..319 is on screen, 320..511 represents -192..-1,
  and pixels outside 0..319 are clipped instead of wrapping. A sprite
  at X = 318 shows the leftmost two pixels of its art, and at X = 492..508
  (-20..-4) shows the right-hand part of its art clipped at the left edge.
  Enemies therefore appear and disappear smoothly at both edges: the game maps
  X_cpc 11..15 to -20..-4, 16..95 to 0..316 and hides 96..101 (320..340).
  This needs the rebuilt `output_files/divgmx_ep4ce10e22c8n.sof` / `.jic`
  (16.12.2026 14:22, 0 errors, setup slack +0.437 ns, hold slack +0.405 ns,
  5 981 registers).

Normal enemies toggle between the two original CPC frames every four 25 Hz game
ticks (6.25 Hz, half the previous rate). The alternate frame is streamed into the slot's existing four
patterns, so six concurrent slots still fit in the 64 sprite patterns. The
player ship is hidden immediately on death; all six fragments get their ten
explosion frames (fixed bank 5 `#4000 + frame*512`) within the same three-upload
budget, so the explosion clears after 20 game ticks (0.8 s) as on the CPC.

## Combat

`Combat.asm` uses the full CPC `LaserFrame0` with hardware clipping. A shot
starts at ship Y + 2. The first collision check is at the ship on launch,
then the shot advances six CPC bytes. Subsequent ticks use two six-byte
steps, each with a collision check. Chipping hits strobe-hide the enemy for
two ticks and score +40;
destruction scores +400. Score is stored in three base-100 bytes. The current
score is drawn into the original CPC panel tiles 47..52. High score starts at
the CPC default `012345`, is raised only when exceeded, and uses tiles 67..72.
The three life markers use tile pairs 97/98, 99/100 and 101/102. All patterns
come from the original `EG_Gamefont.asm` via `Convert-CpcPanelDynamics.ps1`.

The player has three lives and 50 ticks of protection after a hit. When all
three are lost, the test build restores only the lives after the original
100-tick game-over delay; score, wave pointer and map scroll continue unchanged.
Explosion frames 0..9 are loaded at `#4000..#53FF` through bank-5 alias `#C000`.
Simultaneous fragments share the upload budget and may skip animation frames.

## ULA layer

The ULA layer reads the live ZX screen mirror directly (no snapshot bank), so
its tearing behaviour matches a real Spectrum. The 7 M9K blocks that the old
snapshot buffer used now belong to the sprite pattern memory.

ULA registers (port low byte `#5B`, address bits 15..12 = 0):

- `#005B` CTRL — bit0 visible, bits4:3 layer level (0..3). Default `#09`.
- `#015B` MODE — bits1:0: `00` = 256×192 2-colour ULA, `01` = 128×96 4bpp;
  bit5 transparent key enable; bits7:4 global palette window (4-bit mode).
- `#025B/#035B` scroll X, `#045B` scroll Y, `#055B/#065B` crop left,
  `#075B/#085B` crop right, `#095B` crop top, `#0A5B` crop bottom.
- `#0B5B` transparent key colour in RRRGGGBB. Keying works exactly like
  Layer 2's `#175B`: when MODE bit5 is set, pixels of the 256×192 window whose
  colour equals the key become transparent (`o_visible = 0`), so any layer with
  an equal or higher priority shows through. Border pixels (outside the window)
  are never keyed. Default is `#00` with the key disabled, so existing ULA
  programs are unaffected.

`assets_demo_ula_trans.tap` (`AssetsDemo_UlaTrans.asm`) checks this on hardware:
Layer 2 shows its built-in test pattern (320×240, `#135B = #81`), the ULA screen
above it holds 8-pixel white bars on black paper with attribute `#07`, and the
ULA uses black as the transparent key. White bars must stay visible and the black
gaps must show the test pattern; the ULA border stays black. Layer 2 registers
are write-side only: the program writes `#1F5B` to arm the commit and the
configuration becomes active on the next monitor vblank.

## Hardware verification

Verified on the DivGMX card on 15–16.12.2026:

- Panel, centered player sprite and streaming scroll are correct.
- The 50 Hz / 1-pixel scroll (`assets_demo_scroll50.tap`) is smooth enough that a
  faster step is not considered necessary.
- No right-edge strips, no 1-pixel left strip on Layer 2 or the tilemap layer,
  and no debug bands at the top of the picture.
- `assets_demo_game.tap`: player input (QAOP+Space, Kempston, Sinclair 1),
  movement in X/Y, animation and 25 fps scroll are correct.
- An earlier `assets_demo_game.tap` build showed two animated enemies (patterns
  28..63) with correct pattern switching and transparency; that build is replaced
  by the wave engine described above.
- ULA screen from the live VRAM mirror (no snapshot bank) looks normal, and the
  64-slot sprite firmware shows no stray sprites with `assets_demo_game.tap`.
- `assets_demo_ula_trans.tap` (ULA transparent key) verified: white ULA bars
  stay visible, black ULA pixels are transparent and show the Layer 2 test
  pattern, the Layer 2 pattern's own 64×64 centre window shows black, and the
  ULA border (outside 256×192) stays opaque black over the Layer 2 pattern.
  Note: Layer 2 registers are write-side only; the test writes `#1F5B` to arm
  the commit before expecting the pattern.

## Known limitations

- Terrain contact uses a 1-bit shadow sampled every second raster row and
  updated alongside streamed columns. Movement is never blocked inside the
  playfield: edge contact selects the original CPC grind frames and scores one
  point per 50 Hz tick while sliding, while center-row contact takes a life.
  Music is still pending. The Layer-2 SDRAM renderer has no CPU readback port,
  so this shadow avoids invasive framebuffer-readback hardware changes.
- The full wave list is present and restarts at its `#FE` marker; the original
  end-of-game sequence is not implemented.
- ZX interrupts are 50 Hz and not phase-locked to the 60 Hz monitor. Layer-2
  scroll/screen changes are now committed on monitor vblank (`#1F5B`), and sprite
  and tilemap commits work the same way, so tearing is avoided at the register
  level; frame pacing still shows the usual 2-3-2-3 monitor cadence.
- The 16 CPC colours are quantized to the card's RRRGGGBB (3:3:2) format.
