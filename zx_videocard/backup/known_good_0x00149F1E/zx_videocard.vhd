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
	i_hcnt		=> sync_hcnt,
	i_vcnt		=> sync_vcnt,
	i_blank		=> sync_blank,
	i_flash		=> sync_flash,
	DRAM_DQ		=> DRAM_DQ,
	DRAM_A		=> DRAM_A,
	DRAM_BA		=> DRAM_BA,
	DRAM_DQM	=> DRAM_DQM,
	DRAM_CLK	=> DRAM_CLK,
	DRAM_NWE	=> DRAM_NWE,
	DRAM_NCAS	=> DRAM_NCAS,
	DRAM_NRAS	=> DRAM_NRAS,
	o_r		=> zx_r,
	o_g		=> zx_g,
	o_b		=> zx_b,
	o_snap_active	=> fb_snap,
	o_display_buf	=> fb_dbuf,
	o_line_ticks	=> fb_line_ticks,
	o_int_seen	=> fb_int_seen,
	o_init_done	=> fb_init_done);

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
	end if;
end process;

-- The framegrabber now produces the final RGB directly.
-- Temporary diagnostic bars in the top 18 monitor lines:
--   0: snapshot active, 1: display buffer, 2: ZX INT seen,
--   3: screen writes, 4: #FE writes, 5: any ZX write, 6: write-counter bit0,
--   7: raw BUF_NINT level (green = idle high, red = asserted low),
--   8: SDRAM framebuffer init done (green = ready).
process (sync_hcnt, sync_vcnt, sync_blank, zx_r, zx_g, zx_b,
         fb_snap, fb_dbuf, fb_int_seen, dbg_scr_wr_v, dbg_fe_wr_v,
         dbg_any_wr_v, dbg_cnt_v, buf_nint_v, fb_init_done)
	variable hx, vy, band : integer;
	variable cr, cg, cb : std_logic_vector(7 downto 0);
begin
	hx := to_integer(unsigned(sync_hcnt));
	vy := to_integer(unsigned(sync_vcnt));
	band := vy / 2;
	vga_r <= zx_r; vga_g <= zx_g; vga_b <= zx_b;

	if sync_blank = '0' and vy < 18 and hx < 256 then
		cr := x"20"; cg := x"00"; cb := x"00";
		case band is
			when 0 =>
				if fb_snap = '1' then cg := x"FF"; else cr := x"FF"; end if;
			when 1 =>
				if fb_dbuf = '1' then cg := x"FF"; else cb := x"FF"; end if;
			when 2 =>
				if fb_int_seen = '1' then cg := x"FF"; else cr := x"FF"; end if;
			when 3 =>
				if dbg_scr_wr_v = '1' then cg := x"FF"; else cr := x"FF"; end if;
			when 4 =>
				if dbg_fe_wr_v = '1' then cr := x"FF"; cg := x"FF"; end if;
			when 5 =>
				if dbg_any_wr_v = '1' then cr := x"FF"; cg := x"FF"; cb := x"FF"; end if;
			when 6 =>
				if dbg_cnt_v(0) = '1' then cg := x"FF"; cb := x"FF"; end if;
			when 7 =>
				if buf_nint_v = '1' then cg := x"FF"; else cr := x"FF"; end if;
			when 8 =>
				if fb_init_done = '1' then cg := x"FF"; else cr := x"FF"; end if;
			when others =>
				null;
		end case;
		vga_r <= cr; vga_g <= cg; vga_b <= cb;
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
