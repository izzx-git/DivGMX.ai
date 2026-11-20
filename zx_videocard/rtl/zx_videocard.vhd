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
	BUF_DIR		: out std_logic_vector(1 downto 0);
	BUS_D		: inout std_logic_vector(7 downto 0);
	BUS_A		: inout std_logic_vector(15 downto 0);
	BUS_NMREQ	: inout std_logic;
	BUS_NIORQ	: inout std_logic;
	BUS_NRD		: inout std_logic;
	BUS_NWR		: inout std_logic;
	BUS_NM1		: inout std_logic;
	BUS_NRFSH	: inout std_logic;
	BUS_NINT	: out std_logic;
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

signal clk_vga		: std_logic;
signal clk_tmds		: std_logic;
signal clk_bus		: std_logic;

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
signal vga_di		: std_logic_vector(7 downto 0);
signal vga_addr		: std_logic_vector(12 downto 0);

-- ZX bus synchronized
signal reg_mreq_n_i	: std_logic;
signal reg_iorq_n_i	: std_logic;
signal reg_rd_n_i	: std_logic;
signal reg_wr_n_i	: std_logic;
signal reg_a_i		: std_logic_vector(15 downto 0);
signal reg_d_i		: std_logic_vector(7 downto 0);
signal reg_reset_n_i	: std_logic;
signal reg_m1_n_i	: std_logic;
signal reg_rfsh_n_i	: std_logic;
signal mreq_n_i		: std_logic;
signal iorq_n_i		: std_logic;
signal rd_n_i		: std_logic;
signal wr_n_i		: std_logic;
signal a_i		: std_logic_vector(15 downto 0);
signal d_i		: std_logic_vector(7 downto 0);
signal reset_n_i	: std_logic;
signal m1_n_i		: std_logic;
signal rfsh_n_i		: std_logic;

-- video capture / paging
signal port_7ffd_reg	: std_logic_vector(7 downto 0) := "00010000";
signal port_xxfe_reg	: std_logic_vector(7 downto 0) := (others => '0');
signal ram_page_4000	: std_logic_vector(2 downto 0);
signal ram_page_c000	: std_logic_vector(2 downto 0);
signal capture_page	: std_logic_vector(2 downto 0);
signal in_screen_range	: std_logic;
signal vram_we		: std_logic;
signal vram_bank_wr	: std_logic;
signal vram_bank_rd	: std_logic;

-- audio (silent)
signal audio_l		: std_logic_vector(15 downto 0) := (others => '0');
signal audio_r		: std_logic_vector(15 downto 0) := (others => '0');

begin

-- PLL: 50MHz -> 27MHz (pixel), 135MHz (TMDS), 84MHz (bus), 28MHz (aux)
U1: entity work.altpll0
port map (
	areset		=> '0',
	locked		=> open,
	inclk0		=> CLK_50MHZ,
	c0		=> clk_vga,
	c1		=> clk_tmds,
	c2		=> clk_bus,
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
	O_H		=> sync_h,
	O_HCNT		=> sync_hcnt,
	O_VCNT		=> sync_vcnt,
	O_INT		=> open,
	O_FLASH		=> sync_flash,
	O_BLANK		=> sync_blank,
	O_HSYNC		=> sync_hsync,
	O_VSYNC		=> sync_vsync);

U4: entity work.vga_zx
port map (
	I_CLK		=> clk_vga,
	I_CLKEN		=> '1',
	I_DATA		=> vga_di,
	I_BORDER	=> port_xxfe_reg(2 downto 0),
	I_HCNT		=> sync_hcnt,
	I_VCNT		=> sync_vcnt,
	I_BLANK		=> sync_blank,
	I_FLASH		=> sync_flash,
	O_ADDR		=> vga_addr,
	O_PAPER		=> open,
	O_RED		=> vga_r,
	O_GREEN		=> vga_g,
	O_BLUE		=> vga_b);

-- Dual-port framebuffer: 2 screens x 8KB bitmap+attr = 16KB
U5: entity work.vram
port map (
	address_a	=> vram_bank_wr & a_i(12 downto 0),
	address_b	=> vram_bank_rd & vga_addr,
	clock_a		=> clk_bus,
	clock_b		=> clk_vga,
	data_a	 	=> d_i,
	data_b	 	=> (others => '0'),
	wren_a	 	=> vram_we,
	wren_b	 	=> '0',
	q_a	 	=> open,
	q_b	 	=> vga_di);

-- Synchronize ZX bus signals into clk_bus domain
process (clk_bus)
begin
	if clk_bus'event and clk_bus = '1' then
		reg_mreq_n_i	<= BUS_NMREQ;
		reg_iorq_n_i	<= BUS_NIORQ;
		reg_rd_n_i	<= BUS_NRD;
		reg_wr_n_i	<= BUS_NWR;
		reg_a_i		<= BUS_A;
		reg_d_i		<= BUS_D;
		reg_reset_n_i	<= BUF_NRESET;
		reg_m1_n_i	<= BUS_NM1;
		reg_rfsh_n_i	<= BUS_NRFSH;

		mreq_n_i	<= reg_mreq_n_i;
		iorq_n_i	<= reg_iorq_n_i;
		rd_n_i		<= reg_rd_n_i;
		wr_n_i		<= reg_wr_n_i;
		a_i		<= reg_a_i;
		d_i		<= reg_d_i;
		reset_n_i	<= reg_reset_n_i;
		m1_n_i		<= reg_m1_n_i;
		rfsh_n_i	<= reg_rfsh_n_i;
	end if;
end process;

-- Latch ports: 7FFD (paging, screen select bit 3) and FE (border)
process (clk_bus, reset_n_i)
begin
	if reset_n_i = '0' then
		port_7ffd_reg <= "00010000";
		port_xxfe_reg <= (others => '0');
	elsif clk_bus'event and clk_bus = '1' then
		-- 128K paging port decode (common): A15=0, A1=0, /IORQ=0, /WR=0
		if (iorq_n_i = '0' and wr_n_i = '0' and a_i(15) = '0' and a_i(1) = '0' and port_7ffd_reg(5) = '0') then
			port_7ffd_reg <= d_i;
		end if;
		-- ULA port (border, etc.): A0=0
		if (iorq_n_i = '0' and wr_n_i = '0' and a_i(0) = '0') then
			port_xxfe_reg <= d_i;
		end if;
	end if;
end process;

-- Determine which RAM page is visible in each window
ram_page_4000 <= "101"; -- page 5 fixed at 4000-7FFF
ram_page_c000 <= port_7ffd_reg(2 downto 0);

-- Capture writes to bitmap+attribute area (0x0000-0x1AFF within a 16K page)
in_screen_range <= '1' when (a_i(13) = '0' and (a_i(12 downto 8) <= "11010")) else '0';

process (a_i, ram_page_4000, ram_page_c000)
begin
	if a_i(15 downto 14) = "01" then
		capture_page <= ram_page_4000;
	elsif a_i(15 downto 14) = "11" then
		capture_page <= ram_page_c000;
	else
		capture_page <= (others => '1'); -- no RAM page
	end if;
end process;

-- Snoop writes to pages 5 and 7 (wherever mapped to 4000 or C000)
vram_we <= '1' when (mreq_n_i = '0' and wr_n_i = '0' and in_screen_range = '1' and
	(capture_page = "101" or capture_page = "111")) else '0';

-- Store page 5 into bank 0, page 7 into bank 1
vram_bank_wr <= '1' when capture_page = "111" else '0';
-- Display selected screen (7FFD bit 3: 0=page 5, 1=page 7)
vram_bank_rd <= port_7ffd_reg(3);

-- Passive on ZX bus (monitor only)
BUS_D		<= (others => 'Z');
BUS_A		<= (others => 'Z');
BUS_NMREQ	<= 'Z';
BUS_NIORQ	<= 'Z';
BUS_NRD		<= 'Z';
BUS_NWR		<= 'Z';
BUS_NM1		<= 'Z';
BUS_NRFSH	<= 'Z';
BUS_NINT	<= '1';
BUS_NWAIT	<= '1';
BUS_NBUSRQ	<= '1';
BUS_NROMOE	<= '1';
BUS_NIORQGE	<= '1';
BUF_DIR		<= "10"; -- keep bus buffers in passive/input direction (BUF_DIR(0)='0', BUF_DIR(1)='1' as in basic idle)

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
