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

-- Latched ZX ports/state
signal port_7ffd	: std_logic_vector(7 downto 0) := (others => '0');
signal port_fe		: std_logic_vector(7 downto 0) := (others => '0');
signal lock_7ffd	: std_logic := '0';

-- VRAM write (port A, clk_bus)
signal vram_wa		: std_logic_vector(13 downto 0) := (others => '0');
signal vram_wd		: std_logic_vector(7 downto 0) := (others => '0');
signal vram_we		: std_logic := '0';

-- VRAM read (port B, clk_vga)
signal vram_ra		: std_logic_vector(13 downto 0) := (others => '0');
signal vram_rd		: std_logic_vector(7 downto 0);

-- Debug capture status
signal dbg_mem_wr	: std_logic := '0';
signal dbg_io_wr	: std_logic := '0';
signal dbg_7ffd_wr	: std_logic := '0';
signal dbg_fe_wr	: std_logic := '0';
signal dbg_scr_wr	: std_logic := '0';
signal dbg_any_wr	: std_logic := '0';
signal dbg_cnt		: std_logic_vector(23 downto 0) := (others => '0');
signal dbg_mem_wr_v	: std_logic := '0';
signal dbg_io_wr_v	: std_logic := '0';
signal dbg_7ffd_wr_v	: std_logic := '0';
signal dbg_fe_wr_v	: std_logic := '0';
signal dbg_scr_wr_v	: std_logic := '0';
signal dbg_any_wr_v	: std_logic := '0';
signal dbg_cnt_v	: std_logic_vector(23 downto 0) := (others => '0');
signal dbg_sync0	: std_logic := '0';
signal dbg_sync1	: std_logic := '0';

-- Video signals
signal sync_hsync	: std_logic;
signal sync_vsync	: std_logic;
signal sync_blank	: std_logic;
signal sync_h		: std_logic_vector(9 downto 0);
signal sync_hcnt	: std_logic_vector(9 downto 0);
signal sync_vcnt	: std_logic_vector(9 downto 0);
signal sync_flash	: std_logic;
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

clk_bus <= CLK_50MHZ;

-- PLL: 50MHz -> 27MHz (pixel), 135MHz (TMDS)
U1: entity work.altpll0
port map (
	areset		=> '0',
	locked		=> open,
	inclk0		=> CLK_50MHZ,
	c0		=> clk_vga,
	c1		=> clk_tmds,
	c2		=> open,
	c3		=> open);

-- HDMI encoder: 720x576@50, 27MHz pixel clock, 48kHz audio
U2: entity work.hdmi
generic map (
	FREQ		=> 27000000,
	FS		=> 48000,
	CTS		=> 27000,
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

U3: entity work.sync
port map (
	I_CLK		=> clk_vga,
	I_EN		=> '1',
	I_INT_N		=> '1', -- temporary: free-run sync for debug
	O_H		=> sync_h,
	O_HCNT		=> sync_hcnt,
	O_VCNT		=> sync_vcnt,
	O_INT		=> open,
	O_FLASH		=> sync_flash,
	O_BLANK		=> sync_blank,
	O_HSYNC		=> sync_hsync,
	O_VSYNC		=> sync_vsync);

-- Dual-port VRAM: 2 screens * 8KB = 16KB (14-bit address)
U4: entity work.vram
port map (
	address_a	=> vram_wa,
	address_b	=> vram_ra,
	clock_a		=> clk_bus,
	clock_b		=> clk_vga,
	data_a		=> vram_wd,
	data_b		=> (others => '0'),
	wren_a		=> vram_we,
	wren_b		=> '0',
	q_a		=> open,
	q_b		=> vram_rd);

-- Debug: transfer capture flags to VGA domain
process (clk_vga)
begin
	if rising_edge(clk_vga) then
		dbg_sync0 <= dbg_any_wr;
		dbg_sync1 <= dbg_sync0;
		dbg_mem_wr_v <= dbg_mem_wr;
		dbg_io_wr_v <= dbg_io_wr;
		dbg_7ffd_wr_v <= dbg_7ffd_wr;
		dbg_fe_wr_v <= dbg_fe_wr;
		dbg_scr_wr_v <= dbg_scr_wr;
		dbg_any_wr_v <= dbg_any_wr;
		dbg_cnt_v <= dbg_cnt;
	end if;
end process;

-- ZX video renderer
U5: entity work.vga_zx
port map (
	I_CLK		=> clk_vga,
	I_CLKEN		=> '1',
	I_DATA		=> vram_rd,
	I_BORDER	=> port_fe(2 downto 0),
	I_HCNT		=> sync_hcnt,
	I_VCNT		=> sync_vcnt,
	I_BLANK		=> sync_blank,
	I_FLASH		=> sync_flash,
	O_ADDR		=> vram_ra(12 downto 0),
	O_PAPER		=> open,
	O_RED		=> zx_r,
	O_GREEN		=> zx_g,
	O_BLUE		=> zx_b);

-- Temporary debug overlay: top rows show capture status
process (sync_hcnt, sync_vcnt, sync_blank, zx_r, zx_g, zx_b, dbg_any_wr_v, dbg_scr_wr_v, dbg_fe_wr_v, dbg_7ffd_wr_v, dbg_cnt_v)
	variable hx, vy : integer;
begin
	hx := to_integer(unsigned(sync_hcnt));
	vy := to_integer(unsigned(sync_vcnt));
	vga_r <= zx_r; vga_g <= zx_g; vga_b <= zx_b;
	if sync_blank = '0' and vy < 32 then
		vga_r <= (others => '0'); vga_g <= (others => '0'); vga_b <= (others => '0');
		if vy < 8 and hx < 64 then
			if dbg_any_wr_v = '1' then vga_g <= x"FF"; else vga_r <= x"FF"; end if;
		elsif vy < 8 and hx >= 64 and hx < 128 then
			if dbg_scr_wr_v = '1' then vga_g <= x"FF"; vga_b <= x"FF"; else vga_r <= x"40"; end if;
		elsif vy < 8 and hx >= 128 and hx < 192 then
			if dbg_fe_wr_v = '1' then vga_r <= x"FF"; vga_g <= x"FF"; else vga_r <= x"40"; end if;
		elsif vy < 8 and hx >= 192 and hx < 256 then
			if dbg_7ffd_wr_v = '1' then vga_r <= x"FF"; vga_b <= x"FF"; else vga_r <= x"40"; end if;
		elsif vy >= 16 and vy < 24 and hx < 256 then
			if dbg_cnt_v(23 - (hx/16)) = '1' then vga_r <= x"FF"; vga_g <= x"FF"; vga_b <= x"FF"; end if;
		end if;
	end if;
end process;

vram_ra(13) <= port_7ffd(3); -- screen page bit: 0=page5, 1=page7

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
		int_s0 <= BUS_NINT;   int_s1 <= int_s0;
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
		mem_active_v := (not wr_s1) and (not mreq_s1);
		io_active_v  := (not wr_s1) and (not iorq_s1) and mreq_s1; -- IORQ write, avoid contention with MREQ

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
		vram_we    <= '0';
		if mem_stb_v = '1' then dbg_mem_wr <= '1'; end if;
		if io_stb_v = '1' then dbg_io_wr <= '1'; end if;
		if mem_stb_v = '1' or io_stb_v = '1' then dbg_any_wr <= '1'; dbg_cnt <= dbg_cnt + 1; end if;

		-- #7FFD: standard decode A15=0, A1=0 (0x7FFD/0xFFFD etc.), not locked
		if (io_stb_v = '1' and a_s1(15) = '0' and a_s1(1) = '0' and lock_7ffd = '0') then
			port_7ffd <= d_s1;
			lock_7ffd <= d_s1(5);
			dbg_7ffd_wr <= '1';
		end if;

		-- #FE: A0 = 0 (ULA port), ignore upper address bits for robustness
		if (io_stb_v = '1' and a_s1(0) = '0') then
			port_fe <= d_s1;
			dbg_fe_wr <= '1';
		end if;

		-- Capture screen memory writes to pages 5/7 in 0x4000-0x7FFF or 0xC000-0xFFFF windows
		if (mem_stb_v = '1') then
			page_sel_v := '0';
			is_screen_v := '0';

			if (a_s1(15 downto 14) = "01") then
				-- 0x4000-0x7FFF: page 5 normally
				page_sel_v := '0';
				is_screen_v := '1';
			elsif (a_s1(15 downto 14) = "11") then
				-- 0xC000-0xFFFF: RAM page selected by port 7FFD bits 2..0
				if (port_7ffd(2 downto 0) = "101") then
					page_sel_v := '0'; is_screen_v := '1';
				elsif (port_7ffd(2 downto 0) = "111") then
					page_sel_v := '1'; is_screen_v := '1';
				end if;
			end if;

			-- only bitmap/attrs area 0x0000..0x1AFF (6912 bytes)
			if (is_screen_v = '1' and unsigned(a_s1(12 downto 0)) < 6912) then
				vram_we <= '1';
				vram_wa <= page_sel_v & a_s1(12 downto 0);
				vram_wd <= d_s1;
				dbg_scr_wr <= '1';
			end if;
		end if;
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
BUS_NINT	<= '1'; -- normal state, pulled up on board after buffer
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
DRAM_DQ		<= (others => 'Z');
DRAM_A		<= (others => '0');
DRAM_BA		<= (others => '0');
DRAM_DQM	<= '1';
DRAM_CLK	<= '0';
DRAM_NWE	<= '1';
DRAM_NCAS	<= '1';
DRAM_NRAS	<= '1';
OUT_L		<= '0';
OUT_R		<= '0';
I2C_SCL		<= 'Z';
I2C_SDA		<= 'Z';

end rtl;
