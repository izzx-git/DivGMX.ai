library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.std_logic_unsigned.all;

-- Framebuffer facade: the authoritative ZX screen data lives in the external
-- 32Mx8 SDRAM.  A small internal dual-port mirror keeps the existing 27MHz
-- renderer timing unchanged; every accepted ZX write is stored in SDRAM as well.
-- There is no double buffering and no vblank reload: the mirror is written
-- directly by the ZX bus capture, which is the behaviour used before the
-- temporary double-buffer experiment.
entity fb_sdram is port (
	address_a	: in std_logic_vector(13 downto 0);
	data_a		: in std_logic_vector(7 downto 0);
	wren_a		: in std_logic;
	clock_a		: in std_logic; -- clk_bus / SDRAM controller clock
	address_b	: in std_logic_vector(13 downto 0);
	clock_b		: in std_logic; -- clk_vga
	q_b		: out std_logic_vector(7 downto 0);

	DRAM_DQ		: inout std_logic_vector(7 downto 0);
	DRAM_A		: out std_logic_vector(12 downto 0);
	DRAM_BA		: out std_logic_vector(1 downto 0);
	DRAM_DQM	: out std_logic;
	DRAM_CLK	: out std_logic;
	DRAM_NWE	: out std_logic;
	DRAM_NCAS	: out std_logic;
	DRAM_NRAS	: out std_logic);
end entity;

architecture rtl of fb_sdram is
	constant FIFO_DEPTH	: integer := 16;
	constant FIFO_FULL	: unsigned(4 downto 0) := to_unsigned(FIFO_DEPTH, 5);

	-- 14-bit VRAM offset + 8-bit data
	type fifo_mem_t is array (0 to FIFO_DEPTH - 1) of std_logic_vector(21 downto 0);
	signal fifo_mem	: fifo_mem_t := (others => (others => '0'));
	signal fifo_wptr	: unsigned(4 downto 0) := (others => '0');
	signal fifo_rptr	: unsigned(4 downto 0) := (others => '0');
	signal fifo_count	: unsigned(4 downto 0) := (others => '0');
	signal fifo_do		: std_logic_vector(21 downto 0) := (others => '0');

	signal sdr_wr		: std_logic := '0';
	signal sdr_rfsh		: std_logic := '0';
	signal sdr_idle		: std_logic := '0';
	signal sdr_do		: std_logic_vector(7 downto 0);

	-- One SDRAM request at a time; refresh has priority over writes.
	constant ST_IDLE	: std_logic_vector(2 downto 0) := "000";
	constant ST_WR_BUSY	: std_logic_vector(2 downto 0) := "001";
	constant ST_WR_DONE	: std_logic_vector(2 downto 0) := "010";
	constant ST_RF_BUSY	: std_logic_vector(2 downto 0) := "011";
	constant ST_RF_DONE	: std_logic_vector(2 downto 0) := "100";
	signal req_state	: std_logic_vector(2 downto 0) := ST_IDLE;

	-- 4096 rows / 64ms => one refresh every 15.625us.
	-- 15.625us * 112.5MHz = 1757.8 clock periods.
	constant REFRESH_TICKS	: unsigned(10 downto 0) := to_unsigned(1757, 11);
	signal refresh_cnt	: unsigned(10 downto 0) := (others => '0');
	signal rfsh_pending	: std_logic := '0';
begin
	-- Fast internal mirror: keeps vga_zx timing unchanged.
	U_MIRROR: entity work.vram
	port map (
		address_a	=> address_a,
		address_b	=> address_b,
		clock_a		=> clock_a,
		clock_b		=> clock_b,
		data_a		=> data_a,
		data_b		=> (others => '0'),
		wren_a		=> wren_a,
		wren_b		=> '0',
		q_a		=> open,
		q_b		=> q_b);

	-- 8-bit SDRAM controller from divgmx_basic, now driven by clk_bus.
	U_SDRAM: entity work.sdram
	port map (
		I_CLK		=> clock_a,
		I_ADDR		=> "00000000000" & fifo_do(21 downto 8),
		I_DATA		=> fifo_do(7 downto 0),
		O_DATA		=> sdr_do,
		I_WR		=> sdr_wr,
		I_RD		=> '0',
		I_RFSH		=> sdr_rfsh,
		O_IDLE		=> sdr_idle,
		O_CLK		=> DRAM_CLK,
		O_RAS		=> DRAM_NRAS,
		O_CAS		=> DRAM_NCAS,
		O_WE		=> DRAM_NWE,
		O_DQM		=> DRAM_DQM,
		O_BA		=> DRAM_BA,
		O_MA		=> DRAM_A,
		IO_DQ		=> DRAM_DQ);

	-- ZX write FIFO + SDRAM request state machine (single clock domain).
	process (clock_a)
		variable c_v	: unsigned(4 downto 0);
		variable pop_v	: std_logic;
	begin
		if rising_edge(clock_a) then
			sdr_wr <= '0';
			sdr_rfsh <= '0';
			pop_v := '0';

			case req_state is
				when ST_IDLE =>
					if rfsh_pending = '1' and sdr_idle = '1' then
						sdr_rfsh <= '1';
						rfsh_pending <= '0';
						req_state <= ST_RF_BUSY;
					elsif fifo_count /= 0 and sdr_idle = '1' then
						fifo_do <= fifo_mem(to_integer(fifo_rptr(3 downto 0)));
						sdr_wr <= '1';
						req_state <= ST_WR_BUSY;
					end if;

				when ST_WR_BUSY =>
					if sdr_idle = '0' then
						req_state <= ST_WR_DONE;
					end if;

				when ST_WR_DONE =>
					if sdr_idle = '1' then
						pop_v := '1';
						req_state <= ST_IDLE;
					end if;

				when ST_RF_BUSY =>
					if sdr_idle = '0' then
						req_state <= ST_RF_DONE;
					end if;

				when ST_RF_DONE =>
					if sdr_idle = '1' then
						req_state <= ST_IDLE;
					end if;

				when others =>
					req_state <= ST_IDLE;
			end case;

			-- Push one entry per accepted ZX bus write.
			if wren_a = '1' and fifo_count < FIFO_FULL then
				fifo_mem(to_integer(fifo_wptr(3 downto 0))) <= address_a & data_a;
				fifo_wptr <= fifo_wptr + 1;
			end if;

			if pop_v = '1' and fifo_count /= 0 then
				fifo_rptr <= fifo_rptr + 1;
			end if;

			c_v := fifo_count;
			if wren_a = '1' and fifo_count < FIFO_FULL then
				c_v := c_v + 1;
			end if;
			if pop_v = '1' and fifo_count /= 0 then
				c_v := c_v - 1;
			end if;
			fifo_count <= c_v;

			if refresh_cnt = REFRESH_TICKS then
				refresh_cnt <= (others => '0');
				rfsh_pending <= '1';
			else
				refresh_cnt <= refresh_cnt + 1;
			end if;
		end if;
	end process;
end architecture;
