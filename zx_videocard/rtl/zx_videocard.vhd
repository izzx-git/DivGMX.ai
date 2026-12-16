library IEEE; 
use IEEE.std_logic_1164.all; 
use IEEE.std_logic_unsigned.all;
use IEEE.numeric_std.all; 

entity zx_videocard is
port (
	-- Clock (50MHz)
	CLK_50MHZ	: in std_logic;
	-- HDMI
	TMDS		: out std_logic_vector(7 downto 0);
	-- ZXBUS
	BUF_NRESET	: in std_logic;
	BUF_NINT	: in std_logic;
	BUF_DIR		: out std_logic_vector(1 downto 0);
	BUS_D		: inout std_logic_vector(7 downto 0);
	BUS_A		: inout std_logic_vector(15 downto 0);
	BUS_NMREQ	: inout std_logic;
	BUS_NIORQ	: inout std_logic;
	BUS_NRD		: inout std_logic;
	BUS_NWR		: inout std_logic;
	BUS_NM1		: inout std_logic;
	BUS_NRFSH	: inout std_logic;
	BUS_NINT	: inout std_logic;
	BUS_NWAIT	: out std_logic;
	BUS_NBUSRQ	: out std_logic;
	BUS_NROMOE	: out std_logic;
	BUS_NIORQGE	: out std_logic;
	-- Unused but present on board
	NCSO		: out std_logic;
	ASDO		: out std_logic;
	DCLK		: out std_logic;
	DATA0		: in std_logic;
	SD_NDET		: in std_logic;
	SD_NCS		: out std_logic;
	DRAM_DQ		: inout std_logic_vector(7 downto 0);
	DRAM_A		: out std_logic_vector(12 downto 0);
	DRAM_BA		: out std_logic_vector(1 downto 0);
	DRAM_DQM	: out std_logic;
	DRAM_CLK	: out std_logic;
	DRAM_NWE	: out std_logic;
	DRAM_NCAS	: out std_logic;
	DRAM_NRAS	: out std_logic;
	OUT_L		: out std_logic;
	OUT_R		: out std_logic;
	USB_IO3		: in std_logic;
	USB_TXD		: in std_logic;
	I2C_SCL		: inout std_logic;
	I2C_SDA		: inout std_logic);
end zx_videocard;

architecture rtl of zx_videocard is

signal clk_bus		: std_logic;
signal clk_vga		: std_logic;
signal clk_tmds		: std_logic;

-- ZXBUS synchronizers (clk_bus domain)
signal a_s0, a_s1	: std_logic_vector(15 downto 0) := (others => '0');
signal d_s0, d_s1	: std_logic_vector(7 downto 0) := (others => '0');
signal mreq_s0, mreq_s1	: std_logic := '1';
signal iorq_s0, iorq_s1	: std_logic := '1';
signal wr_s0, wr_s1	: std_logic := '1';
signal rd_s0, rd_s1	: std_logic := '1';
signal int_s0, int_s1	: std_logic := '1';

-- 3-sample stable-low strobe for bus writes
signal wr_mreq_s	: std_logic_vector(2 downto 0) := (others => '1');
signal wr_iorq_s	: std_logic_vector(2 downto 0) := (others => '1');
signal mem_wr_stb	: std_logic := '0';
signal io_wr_stb	: std_logic := '0';
signal mem_wr_fired	: std_logic := '0';
signal io_wr_fired	: std_logic := '0';

-- Latched ZX ports/state (clk_bus domain)
signal port_7ffd	: std_logic_vector(7 downto 0) := (others => '0');
signal port_fe		: std_logic_vector(7 downto 0) := (others => '0');
signal lock_7ffd	: std_logic := '0';

-- Ports synchronized into clk_vga domain (avoid metastability on screen/bank switch)
signal port_7ffd_v0	: std_logic_vector(7 downto 0) := (others => '0');
signal port_7ffd_v1	: std_logic_vector(7 downto 0) := (others => '0');
signal port_fe_v0	: std_logic_vector(7 downto 0) := (others => '0');
signal port_fe_v1	: std_logic_vector(7 downto 0) := (others => '0');

-- VRAM write (port A, clk_bus) into the internal snapshot mirror
signal vram_wa		: std_logic_vector(13 downto 0) := (others => '0');
signal vram_wd		: std_logic_vector(7 downto 0) := (others => '0');
signal vram_we		: std_logic := '0';
signal screen_wr_stb	: std_logic := '0';

-- #FE write strobe and ZX INT falling edge (clk_bus)
signal fe_wr_stb	: std_logic := '0';
signal int_fall		: std_logic := '0';
signal int_prev		: std_logic := '1';

-- Framegrabber debug
signal fb_snap		: std_logic := '0';
signal fb_dbuf		: std_logic := '0';
signal fb_line_ticks	: std_logic_vector(15 downto 0) := (others => '0');
signal fb_int_seen	: std_logic := '0';
signal fb_init_done	: std_logic := '0';
signal buf_nint_v	: std_logic := '1';

-- Debug capture status
signal dbg_mem_wr	: std_logic := '0';
signal dbg_io_wr	: std_logic := '0';
signal dbg_7ffd_wr	: std_logic := '0';
signal dbg_fe_wr	: std_logic := '0';
signal dbg_scr_wr	: std_logic := '0';
signal dbg_any_wr	: std_logic := '0';
signal dbg_cnt		: std_logic_vector(23 downto 0) := (others => '0');
signal dbg_7ffd_cnt	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_7ffd_locked	: std_logic := '0'; -- write to 7FFD while lock D5=1

signal dbg_mem_wr_v	: std_logic := '0';
signal dbg_io_wr_v	: std_logic := '0';
signal dbg_7ffd_wr_v	: std_logic := '0';
signal dbg_fe_wr_v	: std_logic := '0';
signal dbg_scr_wr_v	: std_logic := '0';
signal dbg_any_wr_v	: std_logic := '0';
signal dbg_cnt_v	: std_logic_vector(23 downto 0) := (others => '0');
signal dbg_7ffd_cnt_v	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_7ffd_locked_v: std_logic := '0';
signal dbg_last_wa	: std_logic_vector(13 downto 0) := (others => '0');
signal dbg_last_wd	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_scr_cnt	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_upper_p5	: std_logic := '0'; -- sticky: upper-window write while RAM page 5 selected
signal dbg_last_wa_v0	: std_logic_vector(13 downto 0) := (others => '0');
signal dbg_last_wa_v1	: std_logic_vector(13 downto 0) := (others => '0');
signal dbg_last_wd_v0	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_last_wd_v1	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_scr_cnt_v0	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_scr_cnt_v1	: std_logic_vector(7 downto 0) := (others => '0');
signal dbg_upper_p5_v0	: std_logic := '0';
signal dbg_upper_p5_v1	: std_logic := '0';
signal dbg_sync0	: std_logic := '0';
signal dbg_sync1	: std_logic := '0';

-- lock flag synchronized to clk_vga
signal lock_7ffd_v0	: std_logic := '0';
signal lock_7ffd_v1	: std_logic := '0';

-- Video signals
signal sync_hsync	: std_logic;
signal sync_vsync	: std_logic;
signal sync_blank	: std_logic;
signal sync_h		: std_logic_vector(9 downto 0);
signal sync_hcnt	: std_logic_vector(9 downto 0);
signal sync_vcnt	: std_logic_vector(9 downto 0);
signal sync_flash	: std_logic;
signal sync_vtotal	: std_logic_vector(9 downto 0);
signal sync_intperiod	: std_logic_vector(9 downto 0);
signal vga_r		: std_logic_vector(7 downto 0);
signal vga_g		: std_logic_vector(7 downto 0);
signal vga_b		: std_logic_vector(7 downto 0);
signal zx_r		: std_logic_vector(7 downto 0);
signal zx_g		: std_logic_vector(7 downto 0);
signal zx_b		: std_logic_vector(7 downto 0);

-- audio (silent)
signal audio_l		: std_logic_vector(15 downto 0) := (others => '0');
signal audio_r		: std_logic_vector(15 downto 0) := (others => '0');

-- Layer 2 (external SDRAM)
signal l2_r		: std_logic_vector(7 downto 0);
signal l2_g		: std_logic_vector(7 downto 0);
signal l2_b		: std_logic_vector(7 downto 0);
signal l2_visible	: std_logic;
signal l2_level		: std_logic_vector(1 downto 0);
signal l2_mode		: std_logic_vector(7 downto 0);

-- Sprites (internal BRAM patterns, port range 0x205B..0x2F5B)
signal spr_r		: std_logic_vector(7 downto 0);
signal spr_g		: std_logic_vector(7 downto 0);
signal spr_b		: std_logic_vector(7 downto 0);
signal spr_visible	: std_logic;
signal spr_level	: std_logic_vector(1 downto 0);

-- Tilemap (internal BRAM patterns and maps, port range 0x305B..0x3F5B)
signal tm_r		: std_logic_vector(7 downto 0);
signal tm_g		: std_logic_vector(7 downto 0);
signal tm_b		: std_logic_vector(7 downto 0);
signal tm_visible	: std_logic;
signal tm_level		: std_logic_vector(1 downto 0);

-- Global 256-colour palette: index at 0x285B, data at 0x295B
-- (auto-increment).  A free-running sweep broadcasts the entries so the
-- sprite and tilemap layers only keep their own 16-entry window in registers.
signal pal_sweep	: unsigned(7 downto 0) := (others => '0');
signal pal_idx		: std_logic_vector(7 downto 0) := (others => '0');
signal pal_q		: std_logic_vector(7 downto 0) := (others => '0');
signal pal_sweep_d	: unsigned(7 downto 0) := (others => '0');
signal pal_we		: std_logic := '0';
signal pal_wa		: std_logic_vector(7 downto 0) := (others => '0');
signal pal_wd		: std_logic_vector(7 downto 0) := (others => '0');
type pal_t is array (0 to 255) of std_logic_vector(7 downto 0);
signal pal_ram		: pal_t := (others => (others => '0'));
attribute ramstyle : string;
attribute ramstyle of pal_ram : signal is "M9K";

-- ULA layer control #005B: bit0 visible, bits4:3 level.  Default 0x09 is
-- the same as the old "level 1" default, but with the ULA shown.
signal ula_ctrl		: std_logic_vector(7 downto 0) := x"09";
signal ula_ctrl_v0	: std_logic_vector(7 downto 0) := x"09";
signal ula_ctrl_v1	: std_logic_vector(7 downto 0) := x"09";
-- ULA mode, scroll, crop and transparent key (#015B..#0B5B).  Window is 256x192.
signal ula_mode	: std_logic_vector(7 downto 0) := x"00";
signal ula_sx	: std_logic_vector(8 downto 0) := (others => '0');
signal ula_sy	: std_logic_vector(7 downto 0) := (others => '0');
signal ula_cl	: std_logic_vector(8 downto 0) := (others => '0');
signal ula_cr	: std_logic_vector(8 downto 0) := "011111111";
signal ula_ct	: std_logic_vector(7 downto 0) := (others => '0');
signal ula_cb	: std_logic_vector(7 downto 0) := "10111111";
signal ula_trans	: std_logic_vector(7 downto 0) := x"00";
signal zx_visible	: std_logic;

-- Computer reset (active-low, buffered ZX RESET), synchronized per clock
-- domain.  Used to put every card port back into its power-on default.
signal reset_n_b0	: std_logic := '1';
signal reset_n_b1	: std_logic := '1';

-- Bus write address/data latched for the layer-2 capture logic.
signal mem_addr_lat	: std_logic_vector(15 downto 0) := (others => '0');
signal mem_data_lat	: std_logic_vector(7 downto 0) := (others => '0');
signal io_addr_lat	: std_logic_vector(15 downto 0) := (others => '0');
signal io_data_lat	: std_logic_vector(7 downto 0) := (others => '0');

begin

-- ZX bus capture clock: 50 MHz -> 112.5 MHz
U1: entity work.altpll0
port map (
	areset		=> '0',
	locked		=> open,
	inclk0		=> CLK_50MHZ,
	c0		=> open,
	c1		=> open,
	c2		=> clk_bus,
	c3		=> open);

-- Monitor clock: 50 MHz -> 25.2 MHz pixel, 126 MHz TMDS (640x480@60)
U1B: entity work.altpll640
port map (
	areset		=> '0',
	locked		=> open,
	inclk0		=> CLK_50MHZ,
	c0		=> clk_vga,
	c1		=> clk_tmds,
	c2		=> open,
	c3		=> open);

-- HDMI encoder: 640x480@60, 25.2MHz pixel clock, 48kHz audio
U2: entity work.hdmi
generic map (
	FREQ		=> 25200000,
	FS		=> 48000,
	CTS		=> 25200,
	N		=> 6144)
port map (
	I_CLK_VGA	=> clk_vga,
	I_CLK_TMDS	=> clk_tmds,
	I_HSYNC		=> sync_hsync,
	I_VSYNC		=> sync_vsync,
	I_BLANK		=> sync_blank,
	I_RED		=> vga_r,
	I_GREEN		=> vga_g,
	I_BLUE		=> vga_b,
	I_AUDIO_PCM_L 	=> audio_l,
	I_AUDIO_PCM_R	=> audio_r,
	O_TMDS		=> TMDS);

-- Fixed 640x480@60 monitor timing. ZX INT is not used for the monitor.
U3: entity work.sync640
port map (
	I_CLK		=> clk_vga,
	I_EN		=> '1',
	I_INT_N		=> '1',
	O_H		=> sync_h,
	O_HCNT		=> sync_hcnt,
	O_VCNT		=> sync_vcnt,
	O_INT		=> open,
	O_FLASH		=> sync_flash,
	O_BLANK		=> sync_blank,
	O_HSYNC		=> sync_hsync,
	O_VSYNC		=> sync_vsync,
	O_VTOTAL	=> sync_vtotal,
	O_INTPERIOD	=> sync_intperiod);

-- Full 320x240 framegrabber with double buffering in SDRAM.
U4: entity work.fb640
port map (
	clk_bus		=> clk_bus,
	clk_vga		=> clk_vga,
	i_wr_stb	=> screen_wr_stb,
	i_wr_addr	=> vram_wa,
	i_wr_data	=> vram_wd,
	i_fe_wr		=> fe_wr_stb,
	i_fe_data	=> port_fe,
	i_int_fall	=> int_fall,
	i_page		=> port_7ffd(3),
	i_ula_mode	=> ula_mode,
	i_sx		=> ula_sx,
	i_sy		=> ula_sy,
	i_cl		=> ula_cl,
	i_cr		=> ula_cr,
	i_ct		=> ula_ct,
	i_cb		=> ula_cb,
	i_trans_col	=> ula_trans,
	i_pal_idx	=> std_logic_vector(pal_sweep_d),
	i_pal_data	=> pal_q,
	i_hcnt		=> sync_hcnt,
	i_vcnt		=> sync_vcnt,
	i_blank		=> sync_blank,
	i_flash		=> sync_flash,
	o_r		=> zx_r,
	o_g		=> zx_g,
	o_b		=> zx_b,
	o_visible	=> zx_visible,
	o_snap_active	=> fb_snap,
	o_display_buf	=> fb_dbuf,
	o_line_ticks	=> fb_line_ticks,
	o_int_seen	=> fb_int_seen,
	o_init_done	=> fb_init_done);

-- Layer 2: 256x192x8 from the external SDRAM, mixed with the ULA above.
U5: entity work.layer2
port map (
	clk_bus		=> clk_bus,
	clk_vga		=> clk_vga,
	i_reset_n	=> reset_n_b1,
	i_io_wr		=> io_wr_stb,
	i_io_addr	=> io_addr_lat,
	i_io_data	=> io_data_lat,
	i_mem_wr	=> mem_wr_stb,
	i_mem_addr	=> mem_addr_lat,
	i_mem_data	=> mem_data_lat,
	i_hcnt		=> sync_hcnt,
	i_vcnt		=> sync_vcnt,
	i_blank		=> sync_blank,
	DRAM_DQ		=> DRAM_DQ,
	DRAM_A		=> DRAM_A,
	DRAM_BA		=> DRAM_BA,
	DRAM_DQM	=> DRAM_DQM,
	DRAM_CLK	=> DRAM_CLK,
	DRAM_NWE	=> DRAM_NWE,
	DRAM_NCAS	=> DRAM_NCAS,
	DRAM_NRAS	=> DRAM_NRAS,
	o_r		=> l2_r,
	o_g		=> l2_g,
	o_b		=> l2_b,
	o_visible	=> l2_visible,
	o_level		=> l2_level,
	o_mode		=> l2_mode,
	i_pal_idx	=> std_logic_vector(pal_sweep_d),
	i_pal_data	=> pal_q);

-- Sprites: 16x16x4 patterns from internal BRAM, mixed above the other layers.
U6: entity work.sprites
port map (
	clk_bus		=> clk_bus,
	clk_vga		=> clk_vga,
	i_reset_n	=> reset_n_b1,
	i_io_wr		=> io_wr_stb,
	i_io_addr	=> io_addr_lat,
	i_io_data	=> io_data_lat,
	i_mode		=> l2_mode,
	i_pal_idx	=> std_logic_vector(pal_sweep_d),
	i_pal_data	=> pal_q,
	i_hcnt		=> sync_hcnt,
	i_vcnt		=> sync_vcnt,
	i_blank		=> sync_blank,
	o_r		=> spr_r,
	o_g		=> spr_g,
	o_b		=> spr_b,
	o_visible	=> spr_visible,
	o_level		=> spr_level);

-- Tilemap: 256 tiles of 8x8x4 from internal BRAM, 40x30 map, two banks.
U7: entity work.tilemap
port map (
	clk_bus		=> clk_bus,
	clk_vga		=> clk_vga,
	i_reset_n	=> reset_n_b1,
	i_io_wr		=> io_wr_stb,
	i_io_addr	=> io_addr_lat,
	i_io_data	=> io_data_lat,
	i_pal_idx	=> std_logic_vector(pal_sweep_d),
	i_pal_data	=> pal_q,
	i_hcnt		=> sync_hcnt,
	i_vcnt		=> sync_vcnt,
	i_blank		=> sync_blank,
	o_r		=> tm_r,
	o_g		=> tm_g,
	o_b		=> tm_b,
	o_visible	=> tm_visible,
	o_level		=> tm_level);


-- Debug: transfer capture flags to VGA domain
process (clk_vga)
begin
	if rising_edge(clk_vga) then
		dbg_sync0 <= dbg_any_wr;
		dbg_sync1 <= dbg_sync0;
		port_7ffd_v0 <= port_7ffd;
		port_7ffd_v1 <= port_7ffd_v0;
		lock_7ffd_v0 <= lock_7ffd;
		lock_7ffd_v1 <= lock_7ffd_v0;
		port_fe_v0 <= port_fe;
		port_fe_v1 <= port_fe_v0;
		dbg_7ffd_cnt_v <= dbg_7ffd_cnt;
		dbg_7ffd_locked_v <= dbg_7ffd_locked;
		dbg_last_wa_v0 <= dbg_last_wa;
		dbg_last_wa_v1 <= dbg_last_wa_v0;
		dbg_last_wd_v0 <= dbg_last_wd;
		dbg_last_wd_v1 <= dbg_last_wd_v0;
		dbg_scr_cnt_v0 <= dbg_scr_cnt;
		dbg_scr_cnt_v1 <= dbg_scr_cnt_v0;
		dbg_upper_p5_v0 <= dbg_upper_p5;
		dbg_upper_p5_v1 <= dbg_upper_p5_v0;
		dbg_mem_wr_v <= dbg_mem_wr;
		dbg_io_wr_v <= dbg_io_wr;
		dbg_7ffd_wr_v <= dbg_7ffd_wr;
		dbg_fe_wr_v <= dbg_fe_wr;
		dbg_scr_wr_v <= dbg_scr_wr;
		dbg_any_wr_v <= dbg_any_wr;
		dbg_cnt_v <= dbg_cnt;
		buf_nint_v <= BUF_NINT;
		ula_ctrl_v0 <= ula_ctrl;
		ula_ctrl_v1 <= ula_ctrl_v0;
	end if;
end process;

-- Global palette.  The CPU writes entries through 0x285B (index) and 0x295B
-- (data, index auto-increments).  A free-running sweep presents every entry
-- to the sprite and tilemap layers, which latch the ones inside their own
-- 16-entry window.  256x8 does not fit an MLAB (32 words), so it takes one M9K.
process (clk_bus)
begin
	if rising_edge(clk_bus) then
		pal_we <= '0';
		if reset_n_b1 = '0' then
			pal_idx <= (others => '0');
		elsif io_wr_stb = '1' and io_addr_lat(7 downto 0) = x"5B" and
		      io_addr_lat(15 downto 12) = x"2" then
			case io_addr_lat(11 downto 8) is
				when x"8" =>
					pal_idx <= io_data_lat;
				when x"9" =>
					pal_wa <= pal_idx;
					pal_wd <= io_data_lat;
					pal_we <= '1';
					pal_idx <= pal_idx + 1;
				when others =>
					null;
			end case;
		end if;
		pal_q <= pal_ram(to_integer(pal_sweep));
		pal_sweep_d <= pal_sweep;
		pal_sweep <= pal_sweep + 1;
		if pal_we = '1' then
			pal_ram(to_integer(unsigned(pal_wa))) <= pal_wd;
		end if;
	end if;
end process;

-- Final mixer: combine the ULA, Layer 2, tilemap and sprite layers.
process (sync_hcnt, sync_vcnt, sync_blank, zx_r, zx_g, zx_b, zx_visible,
         l2_r, l2_g, l2_b, l2_visible, l2_level, ula_ctrl_v1,
         tm_r, tm_g, tm_b, tm_visible, tm_level,
         spr_r, spr_g, spr_b, spr_visible, spr_level)
	variable ula_vis : std_logic;
	variable ula_lvl : unsigned(1 downto 0);
	variable best_r, best_g, best_b : std_logic_vector(7 downto 0);
	variable best_vis : std_logic;
	variable best_lvl : unsigned(1 downto 0);
begin
	-- ULA visibility: #005B bit0, further gated by the per-pixel transparent
	-- key (MODE bit5 + #0B5B).  Layer priority: bits4:3 of #005B.
	ula_vis := ula_ctrl_v1(0) and zx_visible;
	ula_lvl := unsigned(ula_ctrl_v1(4 downto 3));

	-- Priority: a higher 2-bit level wins.  At equal level sprites win over
	-- layer 2, and layer 2 wins over the ULA.  The ULA defaults to
	-- visible/level 1, layer 2 to level 1 but disabled and sprites to level
	-- 0 but disabled, so the stable ULA output is unchanged until 0x105B or
	-- 0x205B bit0 is set.
	best_r := zx_r; best_g := zx_g; best_b := zx_b;
	best_vis := ula_vis;
	if ula_vis = '1' then
		best_lvl := ula_lvl;
	else
		-- Hidden ULA: nothing to compare against, black background.
		best_lvl := (others => '0');
	end if;

	if l2_visible = '1' and unsigned(l2_level) >= best_lvl then
		best_r := l2_r; best_g := l2_g; best_b := l2_b;
		best_vis := '1';
		best_lvl := unsigned(l2_level);
	end if;

	-- Tilemap sits above layer 2 at equal level and below the sprites.
	if tm_visible = '1' and unsigned(tm_level) >= best_lvl then
		best_r := tm_r; best_g := tm_g; best_b := tm_b;
		best_vis := '1';
		best_lvl := unsigned(tm_level);
	end if;

	-- Sprites win ties, so a sprite at the same level as layer 2 stays on
	-- top, and sprite 0 is painted last by the sprite layer itself.
	if spr_visible = '1' and unsigned(spr_level) >= best_lvl then
		best_r := spr_r; best_g := spr_g; best_b := spr_b;
		best_vis := '1';
		best_lvl := unsigned(spr_level);
	end if;

	if best_vis = '1' then
		vga_r <= best_r; vga_g <= best_g; vga_b <= best_b;
	else
		vga_r <= (others => '0');
		vga_g <= (others => '0');
		vga_b <= (others => '0');
	end if;
end process;

-- Synchronize ZXBUS into clk_bus domain
process (clk_bus)
begin
	if rising_edge(clk_bus) then
		a_s0 <= BUS_A;      a_s1 <= a_s0;
		d_s0 <= BUS_D;      d_s1 <= d_s0;
		mreq_s0 <= BUS_NMREQ; mreq_s1 <= mreq_s0;
		iorq_s0 <= BUS_NIORQ; iorq_s1 <= iorq_s0;
		wr_s0 <= BUS_NWR;     wr_s1 <= wr_s0;
		rd_s0 <= BUS_NRD;     rd_s1 <= rd_s0;
		int_s0 <= BUF_NINT;   int_s1 <= int_s0; -- buffered ZX INT input (pin 24)
		reset_n_b0 <= BUF_NRESET;
		reset_n_b1 <= reset_n_b0;
	end if;
end process;

-- Capture ZX bus writes
process (clk_bus)
	variable mem_active_v : std_logic;
	variable io_active_v  : std_logic;
	variable mem_stb_v    : std_logic;
	variable io_stb_v     : std_logic;
	variable page_sel_v   : std_logic;
	variable is_screen_v  : std_logic;
begin
	if rising_edge(clk_bus) then
		if reset_n_b1 = '0' then
			-- Computer reset: card ports return to their defaults.  The
			-- observed ZX ports are cleared as well so the mirror starts
			-- from the same state as the freshly reset Spectrum.
			port_7ffd  <= (others => '0');
			lock_7ffd  <= '0';
			port_fe    <= (others => '0');
			ula_ctrl   <= x"09"; -- visible, level 1
			ula_mode   <= x"00";
			ula_sx     <= (others => '0');
			ula_sy     <= (others => '0');
			ula_cl     <= (others => '0');
			ula_cr     <= "011111111";
			ula_ct     <= (others => '0');
			ula_cb     <= "10111111";
			mem_wr_stb <= '0';
			io_wr_stb  <= '0';
			fe_wr_stb  <= '0';
			screen_wr_stb <= '0';
			vram_we    <= '0';
			mem_wr_fired <= '0';
			io_wr_fired  <= '0';
			wr_mreq_s  <= (others => '1');
			wr_iorq_s  <= (others => '1');
		else
		is_screen_v := '0';
		mem_active_v := (not wr_s1) and (not mreq_s1);
		io_active_v  := (not wr_s1) and rd_s1 and (not iorq_s1) and mreq_s1; -- IORQ write, avoid contention with MREQ

		-- shift registers of active-low signals (1=inactive)
		wr_mreq_s <= wr_mreq_s(1 downto 0) & (wr_s1 or mreq_s1);
		wr_iorq_s <= wr_iorq_s(1 downto 0) & (wr_s1 or iorq_s1 or (not mreq_s1));

		mem_stb_v := '0';
		io_stb_v  := '0';
		-- strobe once per write cycle: 3 stable active samples, fire once
		if (mem_active_v = '1' and wr_mreq_s = "100" and mem_wr_fired = '0') then
			mem_stb_v := '1';
			mem_wr_fired <= '1';
		elsif (mem_active_v = '0') then
			mem_wr_fired <= '0';
		end if;
		if (io_active_v = '1' and wr_iorq_s = "100" and io_wr_fired = '0') then
			io_stb_v := '1';
			io_wr_fired <= '1';
		elsif (io_active_v = '0') then
			io_wr_fired <= '0';
		end if;

		mem_wr_stb <= mem_stb_v;
		io_wr_stb  <= io_stb_v;
		-- Latch address/data in the same cycle the strobe is generated, so
		-- the layer-2 logic sees a stable pair together with the registered
		-- strobe one cycle later.
		if mem_stb_v = '1' then
			mem_addr_lat <= a_s1;
			mem_data_lat <= d_s1;
		end if;
		if io_stb_v = '1' then
			io_addr_lat <= a_s1;
			io_data_lat <= d_s1;
		end if;
		-- One write per ZX memory-write cycle (not once per 112MHz sample).
		if mem_stb_v = '1' then dbg_mem_wr <= '1'; end if;
		if io_stb_v = '1' then dbg_io_wr <= '1'; end if;
		if mem_stb_v = '1' or io_stb_v = '1' then dbg_any_wr <= '1'; dbg_cnt <= dbg_cnt + 1; end if;

		-- #7FFD as on ZX Spectrum +2A: full address 0x7FFD.
		-- Writes ignored when D5 lock is set; such attempts are counted separately.
		if (io_stb_v = '1' and a_s1 = x"7FFD") then
			if (lock_7ffd = '0') then
				port_7ffd <= d_s1;
				lock_7ffd <= d_s1(5);
				dbg_7ffd_wr <= '1';
				dbg_7ffd_cnt <= dbg_7ffd_cnt + 1;
			else
				dbg_7ffd_locked <= '1';
			end if;
		end if;

		-- #FE: low address byte must be 0xFE, as in divgmx_basic
		fe_wr_stb <= '0';
		if (io_stb_v = '1' and a_s1(7 downto 0) = x"FE") then
			port_fe <= d_s1;
			fe_wr_stb <= '1';
			dbg_fe_wr <= '1';
		end if;

				-- ULA layer control #005B:
		--   bit0     layer visible (1 = show ULA)
		--   bits4:3  layer level / priority (0..3), same layout as layer 2
		-- Default is 0x09: visible + level 1.
		if (io_stb_v = '1' and a_s1(15 downto 12) = x"0" and
		    a_s1(7 downto 0) = x"5B") then
			case a_s1(11 downto 8) is
				when x"0" =>
					ula_ctrl <= d_s1;
				when x"1" =>
					ula_mode <= d_s1;
				when x"2" =>
					ula_sx(7 downto 0) <= d_s1;
				when x"3" =>
					ula_sx(8) <= d_s1(0);
				when x"4" =>
					ula_sy <= d_s1;
				when x"5" =>
					ula_cl(7 downto 0) <= d_s1;
				when x"6" =>
					ula_cl(8) <= d_s1(0);
				when x"7" =>
					ula_cr(7 downto 0) <= d_s1;
				when x"8" =>
					ula_cr(8) <= d_s1(0);
				when x"9" =>
					ula_ct <= d_s1;
				when x"A" =>
					ula_cb <= d_s1;
				when x"B" =>
					-- Transparent key colour, RRRGGGBB, same idea as
					-- layer 2's 0x175B.  Enabled by MODE bit5 (0x015B).
					ula_trans <= d_s1;
				when others =>
					null;
			end case;
		end if;

		-- Capture one screen write per ZX memory-write cycle. The address window
		-- must be limited to the real bitmap/attribute area; otherwise ordinary
		-- RAM writes alias into the mirror through A12..A0.
		if (mem_active_v = '1') then
			page_sel_v := '0';
			is_screen_v := '0';

			if (a_s1(15 downto 13) = "010") then
				-- 0x4000-0x5FFF only. Page 5 is always mapped here, so this is
				-- always the first screen, independent of #7FFD.
				-- The 6912-byte limit below leaves 0x4000-0x5AFF.
				page_sel_v := '0';
				is_screen_v := '1';
			elsif (a_s1(15 downto 13) = "110") then
				-- 0xC000-0xDFFF only. The page mapped here comes from #7FFD
				-- bits 2..0, and writes are only meaningful while #7FFD is not
				-- locked (D5 = 0).
				--   low bits = 101 -> page 5 -> first screen
				--   low bits = 111 -> page 7 -> second screen
				-- Which screen is currently displayed (#7FFD D3) is irrelevant
				-- for capture; D3 only selects the display bank.
				if (lock_7ffd = '0') then
					if (port_7ffd(2 downto 0) = "101") then
						page_sel_v := '0'; is_screen_v := '1';
						dbg_upper_p5 <= '1';
					elsif (port_7ffd(2 downto 0) = "111") then
						page_sel_v := '1'; is_screen_v := '1';
					end if;
				end if;
			end if;

			-- only bitmap/attrs area 0x0000..0x1AFF (6912 bytes)
			if (is_screen_v = '1' and unsigned(a_s1(12 downto 0)) < 6912) then
				vram_wa <= page_sel_v & a_s1(12 downto 0);
				vram_wd <= d_s1;
				dbg_scr_wr <= '1';
				dbg_last_wa <= page_sel_v & a_s1(12 downto 0);
				dbg_last_wd <= d_s1;
				dbg_scr_cnt <= dbg_scr_cnt + 1;
			end if;
		end if;

		-- Only accepted screen writes update the snapshot mirror.
		vram_we <= mem_stb_v and is_screen_v;
		screen_wr_stb <= mem_stb_v and is_screen_v;
		end if;
	end if;
end process;

-- ZX INT falling edge for the framegrabber snapshot trigger.
process (clk_bus)
begin
	if rising_edge(clk_bus) then
		int_prev <= int_s1;
		int_fall <= int_prev and (not int_s1);
	end if;
end process;

-- Passive on ZX bus - never drive data/address/control as master
BUS_D		<= (others => 'Z');
BUS_A		<= (others => 'Z');
BUS_NMREQ	<= 'Z';
BUS_NIORQ	<= 'Z';
BUS_NRD		<= 'Z';
BUS_NWR		<= 'Z';
BUS_NM1		<= 'Z';
BUS_NRFSH	<= 'Z';
BUS_NINT	<= '1'; -- keep the bus line pulled high as in the original design; INT is read from BUF_NINT
BUS_NWAIT	<= '1';
BUS_NBUSRQ	<= '1';
BUS_NROMOE	<= '0'; -- do not block ROM
BUS_NIORQGE	<= '0'; -- do not block IORQGE
BUF_DIR		<= "00"; -- both directions toward FPGA for passive sniffing

-- Tie off unused peripherals
NCSO		<= '1';
ASDO		<= '0';
DCLK		<= '0';
SD_NCS		<= '1';
OUT_L		<= '0';
OUT_R		<= '0';
I2C_SCL		<= 'Z';
I2C_SDA		<= 'Z';

end rtl;
