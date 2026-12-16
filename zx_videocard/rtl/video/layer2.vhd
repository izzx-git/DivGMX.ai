library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- Layer 2: 8 bits per pixel, stored in the external SDRAM.
--
-- Two display modes are supported, selected by MODE bits 2:0:
--   000 : 256x192 (same picture area as the ULA, pixel aligned)
--   001 : 320x240 (fills the whole 640x480 output when doubled, no border)
--
-- Colour byte is RRRGGGBB.  The blue channel is expanded to three bits as
-- in Spectrum Next: B2 = B1, B1 = B0, B0 = B1 or B0.
--
-- Screens are allocated 128 KB apart so a 320x240 screen (76800 bytes) fits:
--   screen 0: SDRAM 0x000000..0x01FFFF
--   screen 1: SDRAM 0x020000..0x03FFFF
--   screen 2: SDRAM 0x040000..0x05FFFF
--   screen 3: SDRAM 0x060000..0x07FFFF
-- The CPU writes into one 16 KB page of the selected screen at a time.
--
-- Register map (low byte of every port is 0x5B, layer 2 uses 0x10..0x1F):
--   0x105B  CTRL0: bit0 display enable
--                  bit1 capture screen bit1 (high screen-select bit)
--                  bit2 capture CPU memory writes
--                  bits4:3 layer level (0..3)
--                  bits7:5 16 KB page inside the selected screen (0..7)
--   0x115B  write-capture base address, low byte
--   0x125B  write-capture base address, high byte
--   0x135B  MODE: bits2:0 display mode (000 = 256x192, 001 = 320x240)
--                 bit3 display screen bit0 (low)
--                 bit4 display screen bit1 (high)
--                 bit5 transparent colour enable
--                 bit6 capture screen bit0 (low)
--                 bit7 built-in test pattern (SDRAM read is bypassed)
--   0x145B  scroll X, low byte
--   0x155B  scroll X, high byte
--   0x165B  scroll Y
--   0x175B  transparent colour (RRRGGGBB)
--   0x185B  crop left,  low byte
--   0x195B  crop left,  high byte
--   0x1A5B  crop right, low byte
--   0x1B5B  crop right, high byte
--   0x1C5B  crop top
--   0x1D5B  crop bottom
--   0x1E5B  palette window for the 16-colour mode
--   0x1F5B  COMMIT: arm copying the write-side registers to the active
--                 copies on the next monitor vertical blank
--
-- Crop values are inclusive viewport coordinates.  Defaults are
-- left 0, right 0xFFFF, top 0, bottom 0xFF, i.e. full screen in both modes.
-- Scroll wraps modulo 256/192 in 256x192 mode and modulo 320/240 in 320x240
-- mode.  Both scroll and crop apply to both modes.
entity layer2 is port (
	clk_bus		: in std_logic;
	clk_vga		: in std_logic;
	i_reset_n	: in std_logic;

	-- Control-port write, already synchronized to clk_bus by the top level.
	i_io_wr		: in std_logic;
	i_io_addr	: in std_logic_vector(15 downto 0);
	i_io_data	: in std_logic_vector(7 downto 0);

	-- One-cycle memory-write strobe with latched address/data.
	i_mem_wr	: in std_logic;
	i_mem_addr	: in std_logic_vector(15 downto 0);
	i_mem_data	: in std_logic_vector(7 downto 0);

	-- Monitor timing.
	i_hcnt		: in std_logic_vector(9 downto 0);
	i_vcnt		: in std_logic_vector(9 downto 0);
	i_blank		: in std_logic;

	-- External SDRAM.
	DRAM_DQ		: inout std_logic_vector(7 downto 0);
	DRAM_A		: out std_logic_vector(12 downto 0);
	DRAM_BA		: out std_logic_vector(1 downto 0);
	DRAM_DQM	: out std_logic;
	DRAM_CLK	: out std_logic;
	DRAM_NWE	: out std_logic;
	DRAM_NCAS	: out std_logic;
	DRAM_NRAS	: out std_logic;

	-- Expanded RGB and pixel visibility for the final mixer.
	o_r		: out std_logic_vector(7 downto 0);
	o_g		: out std_logic_vector(7 downto 0);
	o_b		: out std_logic_vector(7 downto 0);
	o_visible	: out std_logic;
	o_level		: out std_logic_vector(1 downto 0);
	o_mode		: out std_logic_vector(7 downto 0);

	-- Global palette broadcast (clk_bus), used by the 16-colour mode.
	i_pal_idx	: in std_logic_vector(7 downto 0);
	i_pal_data	: in std_logic_vector(7 downto 0));
end entity;

architecture rtl of layer2 is
	-- 256x192 mode: same picture area as the ULA.
	constant SCREEN_X0	: integer := 32;
	constant SCREEN_Y0	: integer := 24;
	constant SCREEN_W	: integer := 256;
	constant SCREEN_H	: integer := 192;

	-- 320x240 mode: full output, no border.
	constant W_320		: integer := 320;
	constant H_320		: integer := 240;

	-- Screens are 128 KB apart so the 320x240 screen fits.
	constant BANK_SIZE	: integer := 16#20000#;

	constant WF_DEPTH	: integer := 64;
	-- 4096 rows / 64 ms => one refresh every 15.625 us.
	-- 15.625 us * 112.5 MHz = 1757.8 clocks.
	constant REFRESH_TICKS	: unsigned(10 downto 0) := to_unsigned(1757, 11);

	-- Built-in test pattern generator.  Source coordinates are the address
	-- inside the layer (after scroll), so scroll visibly moves the pattern.
	-- The central square is filled with the transparent colour, so enabling
	-- transparency punches a hole through to the ULA.  Narrow unsigned
	-- arithmetic keeps the per-pixel combinatorial delay small.
	function test_colour(sx9 : unsigned(8 downto 0);
	                     sy9 : unsigned(8 downto 0);
	                     w, h : integer;
	                     tcol : std_logic_vector(7 downto 0))
		return std_logic_vector is
		variable c   : std_logic_vector(7 downto 0);
		variable tx0 : unsigned(8 downto 0);
		variable ty0 : unsigned(8 downto 0);
		variable wx2 : unsigned(8 downto 0);
		variable hy2 : unsigned(8 downto 0);
	begin
		tx0 := to_unsigned(w / 2 - 32, 9);
		ty0 := to_unsigned(h / 2 - 32, 9);
		wx2 := to_unsigned(w - 2, 9);
		hy2 := to_unsigned(h - 2, 9);

		-- Transparent test window (64x64) in the centre of the source.
		if sx9 >= tx0 and sx9 < tx0 + 64 and
		   sy9 >= ty0 and sy9 < ty0 + 64 then
			return tcol;
		end if;

		-- Bright frame around the whole source screen.
		if sx9 < 2 or sx9 >= wx2 or sy9 < 2 or sy9 >= hy2 then
			return x"FF";
		end if;

		-- Diagonal stripes every 16 pixels: any pixel shift is obvious.
		if sx9(3 downto 0) = sy9(3 downto 0) then
			return x"FF";
		end if;

		-- Grid every 32 pixels.
		if sx9(4 downto 0) = "00000" or sy9(4 downto 0) = "00000" then
			return x"03"; -- blue marker line
		end if;

		-- Colour cells, 4-pixel granularity.  Forces at least one high bit
		-- in each channel so the default transparent colour (0x00) only
		-- matches the central test window.
		c(7 downto 5) := std_logic_vector(sx9(4 downto 2)) or "010";
		c(4 downto 2) := std_logic_vector(sy9(4 downto 2)) or "010";
		c(1 downto 0) := sx9(5) & sy9(5);
		return c;
	end function;

	-- Port registers.
	signal ctrl0		: std_logic_vector(7 downto 0) := x"08"; -- level 1, disabled
	-- Default capture window is 0xC000..0xFFFF.  Any CPU memory write in
	-- this 16 KB window is copied into the selected page of the card SDRAM
	-- while CTRL0 bit2 is set.  Set a different 16 KB-aligned base via
	-- 0x115B/0x125B when the program already uses 0xC000.
	signal wr_addr_l	: std_logic_vector(7 downto 0) := x"00";
	signal wr_addr_h	: std_logic_vector(7 downto 0) := x"C0";
	signal mode_reg		: std_logic_vector(7 downto 0) := x"00";

	-- 16-colour mode (mode 010): palette window #1E5B and its latched entries.
	signal pal_win		: std_logic_vector(3 downto 0) := (others => '0');
	type pal16_t is array (0 to 15) of std_logic_vector(7 downto 0);
	signal pal16		: pal16_t := (others => (others => '0'));
	signal fill_nib4	: std_logic := '0';
	signal fill_odd		: std_logic := '0';
	signal scroll_x_l	: std_logic_vector(7 downto 0) := x"00";
	signal scroll_x_h	: std_logic_vector(7 downto 0) := x"00";
	signal scroll_y		: std_logic_vector(7 downto 0) := x"00";
	signal trans_col	: std_logic_vector(7 downto 0) := x"00";
	signal crop_l_l		: std_logic_vector(7 downto 0) := x"00";
	signal crop_l_h		: std_logic_vector(7 downto 0) := x"00";
	signal crop_r_l		: std_logic_vector(7 downto 0) := x"FF";
	signal crop_r_h		: std_logic_vector(7 downto 0) := x"FF";
	signal crop_t		: std_logic_vector(7 downto 0) := x"00";
	signal crop_b		: std_logic_vector(7 downto 0) := x"FF";

	signal wr_base		: std_logic_vector(15 downto 0);
	signal scroll_x16	: std_logic_vector(15 downto 0);
	signal crop_l16		: std_logic_vector(15 downto 0);
	signal crop_r16		: std_logic_vector(15 downto 0);

	-- Active copies, read by the line fill and mixer.  The registers above
	-- are the write side; they are copied on the monitor vertical blank after
	-- a write to the commit port (#1F5B).  The capture target bits (CTRL0
	-- bit1 and MODE bit6) stay live so writes can be routed at any time.
	signal act_ctrl0	: std_logic_vector(7 downto 0) := x"08";
	signal act_mode		: std_logic_vector(7 downto 0) := x"00";
	signal act_scroll_x16	: std_logic_vector(15 downto 0) := (others => '0');
	signal act_scroll_y	: std_logic_vector(7 downto 0) := (others => '0');
	signal act_trans_col	: std_logic_vector(7 downto 0) := (others => '0');
	signal act_crop_l16	: std_logic_vector(15 downto 0) := (others => '0');
	signal act_crop_r16	: std_logic_vector(15 downto 0) := (others => '1');
	signal act_crop_t	: std_logic_vector(7 downto 0) := (others => '0');
	signal act_crop_b	: std_logic_vector(7 downto 0) := (others => '1');
	signal act_pal_win	: std_logic_vector(3 downto 0) := (others => '0');
	signal commit_pend	: std_logic := '0';
	signal vblank_v		: std_logic := '0';
	signal vb_s0		: std_logic := '0';
	signal vb_s1		: std_logic := '0';
	signal vb_s2		: std_logic := '0';

	-- scroll_x reduced modulo 320, kept up to date in the background so the
	-- per-pixel path never needs a divider.
	signal sx320_val	: unsigned(8 downto 0) := (others => '0');
	signal sx320_cnt	: unsigned(15 downto 0) := (others => '0');
	signal sx320_last	: unsigned(15 downto 0) := (others => '0');
	signal sx320_busy	: std_logic := '0';

	-- SDRAM controller and arbiter.
	type req_state_t is (
		ST_REQ_IDLE,
		ST_RD_LOW, ST_RD_HIGH, ST_RD_ACK,
		ST_WR_LOW, ST_WR_HIGH,
		ST_RF_LOW, ST_RF_HIGH);
	signal req_state	: req_state_t := ST_REQ_IDLE;

	signal sdr_wr		: std_logic := '0';
	signal sdr_rd		: std_logic := '0';
	signal sdr_rfsh		: std_logic := '0';
	signal sdr_addr		: std_logic_vector(24 downto 0) := (others => '0');
	signal sdr_data		: std_logic_vector(7 downto 0) := (others => '0');
	signal sdr_do		: std_logic_vector(7 downto 0);
	signal sdr_idle		: std_logic;

	signal refresh_cnt	: unsigned(10 downto 0) := (others => '0');
	signal refresh_pending	: std_logic := '0';

	-- CPU write FIFO.  Entry = chunk(5) & page offset(14) & data(8).
	-- Chunk = screen(2) * 8 + page(3): 0..7 screen 0, 8..15 screen 1,
	-- 16..23 screen 2, 24..31 screen 3.
	type wf_t is array (0 to WF_DEPTH - 1) of std_logic_vector(26 downto 0);
	signal wf_mem		: wf_t := (others => (others => '0'));
	signal wf_wptr		: unsigned(5 downto 0) := (others => '0');
	signal wf_rptr		: unsigned(5 downto 0) := (others => '0');
	signal wf_count		: unsigned(6 downto 0) := (others => '0');
	-- The capture decision is registered before it reaches the FIFO/count
	-- logic; the 16-bit address comparison is too deep to sit on the same
	-- 112.5 MHz path as the pointer/count adders.
	signal push_r		: std_logic := '0';
	signal entry_r		: std_logic_vector(26 downto 0) := (others => '0');

	-- Display read request/response.
	signal rd_req		: std_logic := '0';
	signal rd_addr		: std_logic_vector(24 downto 0) := (others => '0');
	signal rd_done		: std_logic := '0';
	signal rd_data		: std_logic_vector(7 downto 0) := (others => '0');

	-- Layer-2 line buffers: {valid, colour}.
	signal lb0_wren		: std_logic := '0';
	signal lb1_wren		: std_logic := '0';
	signal lb_wren		: std_logic := '0';
	signal lb_wr_addr	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_wr_data	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr10	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_q		: std_logic_vector(8 downto 0);
	signal hcnt_p1		: std_logic_vector(9 downto 0);
	signal l2_q		: std_logic_vector(8 downto 0);

	-- Monitor row tracking (clk_vga).
	signal src_y_v		: integer range 0 to 262 := 0;
	signal cur_lb_v		: std_logic := '0';
	signal row_tgl_v	: std_logic := '0';
	signal fill_row_v	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_buf_v	: std_logic := '0';

	-- Row information crossing clk_vga -> clk_bus.
	signal row_tgl_s0	: std_logic := '0';
	signal row_tgl_s1	: std_logic := '0';
	signal row_tgl_s2	: std_logic := '0';
	signal row_pulse	: std_logic := '0';
	signal fill_row_lat	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_buf_lat	: std_logic := '0';

	-- Line fill FSM (clk_bus).
	type fill_state_t is (ST_FILL_IDLE, ST_FILL_NEXT, ST_FILL_WAIT, ST_FILL_PAT);
	signal fill_state	: fill_state_t := ST_FILL_IDLE;
	signal fill_x		: integer range 0 to 320 := 0;
	signal fill_buf		: std_logic := '0';
	signal fill_active	: std_logic := '0';
	signal fill_is320	: std_logic := '0';
	signal pat_sx		: unsigned(8 downto 0) := (others => '0');

	-- Configuration latched at the start of each source row.
	signal fill_ctrl	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_mode	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_scroll_x	: std_logic_vector(15 downto 0) := (others => '0');
	signal fill_sx320	: unsigned(8 downto 0) := (others => '0');
	signal fill_trans_col	: std_logic_vector(7 downto 0) := (others => '0');

	-- Row-constant values, precomputed when a row starts so the per-pixel
	-- path only has to add the horizontal scroll and test the crop window.
	signal fill_sy		: unsigned(7 downto 0) := (others => '0');
	signal fill_xlo9	: unsigned(8 downto 0) := (others => '0');
	signal fill_xhi9	: unsigned(8 downto 0) := (others => '0');
	signal fill_row_vis	: std_logic := '0';

	-- Control/mode registers synchronized to clk_vga for the mixer.
	signal ctrl_v0		: std_logic_vector(7 downto 0) := (others => '0');
	signal ctrl_v1		: std_logic_vector(7 downto 0) := (others => '0');
	signal mode_v0		: std_logic_vector(7 downto 0) := (others => '0');
	signal mode_v1		: std_logic_vector(7 downto 0) := (others => '0');
begin

	-- Base address of the CPU write-capture window.
	wr_base <= wr_addr_h & wr_addr_l;
	scroll_x16 <= scroll_x_h & scroll_x_l;
	crop_l16 <= crop_l_h & crop_l_l;
	crop_r16 <= crop_r_h & crop_r_l;

	-- True dual-port line buffers.  Write side is clk_bus, read side clk_vga.
	-- Both ping-pong halves live in one 1024x9 RAM so the pair costs a single
	-- M9K block instead of two.
	lb_wren <= lb0_wren or lb1_wren;

	U_LB: entity work.line_ram
	generic map (DATA_WIDTH => 9, ADDR_WIDTH => 10)
	port map (
		clock_a		=> clk_bus,
		address_a	=> lb_wr_addr,
		data_a		=> lb_wr_data,
		wren_a		=> lb_wren,
		clock_b		=> clk_vga,
		address_b	=> lb_rd_addr10,
		q_b		=> lb_q);

	U_SDRAM: entity work.sdram
	port map (
		I_CLK		=> clk_bus,
		I_ADDR		=> sdr_addr,
		I_DATA		=> sdr_data,
		O_DATA		=> sdr_do,
		I_WR		=> sdr_wr,
		I_RD		=> sdr_rd,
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

	-- Control-port registers (clk_bus).
	-- i_reset_n is a synchronous active-low reset (from buffered ZX reset).
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_reset_n = '0' then
				ctrl0      <= x"08"; -- level 1, disabled
				wr_addr_l  <= x"00";
				wr_addr_h  <= x"C0";
				mode_reg   <= x"00";
				scroll_x_l <= x"00";
				scroll_x_h <= x"00";
				scroll_y   <= x"00";
				trans_col  <= x"00";
				crop_l_l   <= x"00";
				crop_l_h   <= x"00";
				crop_r_l   <= x"FF";
				crop_r_h   <= x"FF";
				crop_t     <= x"00";
				crop_b     <= x"FF";
				pal_win    <= (others => '0');
			elsif i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
			   i_io_addr(15 downto 12) = x"1" then
				case i_io_addr(11 downto 8) is
					when x"0" => ctrl0      <= i_io_data;
					when x"1" => wr_addr_l  <= i_io_data;
					when x"2" => wr_addr_h  <= i_io_data;
					when x"3" => mode_reg   <= i_io_data;
					when x"4" => scroll_x_l <= i_io_data;
					when x"5" => scroll_x_h <= i_io_data;
					when x"6" => scroll_y   <= i_io_data;
					when x"7" => trans_col  <= i_io_data;
					when x"8" => crop_l_l   <= i_io_data;
					when x"9" => crop_l_h   <= i_io_data;
					when x"A" => crop_r_l   <= i_io_data;
					when x"B" => crop_r_h   <= i_io_data;
					when x"C" => crop_t     <= i_io_data;
					when x"D" => crop_b     <= i_io_data;
					when x"E" => pal_win    <= i_io_data(3 downto 0);
					when others => null;
				end case;
			end if;
		end if;
	end process;

	-- Palette window for the 16-colour mode: entries 16*win .. 16*win+15.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_pal_idx(7 downto 4) = act_pal_win then
				pal16(to_integer(unsigned(i_pal_idx(3 downto 0)))) <= i_pal_data;
			end if;
		end if;
	end process;

	-- Background reduction of active scroll_x modulo 320 for the 320x240
	-- mode.  scroll changes rarely, so a one-subtraction-per-clock loop is
	-- plenty; a commit happens at vblank, well before row 0 is refilled.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if unsigned(act_scroll_x16) /= sx320_last then
				sx320_cnt <= unsigned(act_scroll_x16);
				sx320_last <= unsigned(act_scroll_x16);
				sx320_busy <= '1';
			elsif sx320_busy = '1' then
				if sx320_cnt >= to_unsigned(320, 16) then
					sx320_cnt <= sx320_cnt - to_unsigned(320, 16);
				else
					sx320_val <= sx320_cnt(8 downto 0);
					sx320_busy <= '0';
				end if;
			end if;
		end if;
	end process;

	-- Monitor vertical blank pulse (clk_vga), same point as the sprite and
	-- tilemap commits.
	process (clk_vga)
	begin
		if rising_edge(clk_vga) then
			if to_integer(unsigned(i_vcnt)) = 480 and to_integer(unsigned(i_hcnt)) = 0 then
				vblank_v <= '1';
			else
				vblank_v <= '0';
			end if;
		end if;
	end process;

	-- Commit: arm on a write to #1F5B, copy the write side to the active
	-- copies on the first synchronized vertical blank after that.  Capture
	-- target bits stay live; the display path only reads the copied bits.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			vb_s0 <= vblank_v;
			vb_s1 <= vb_s0;
			vb_s2 <= vb_s1;
			if i_reset_n = '0' then
				commit_pend <= '0';
				act_ctrl0 <= x"08";
				act_mode <= x"00";
				act_scroll_x16 <= (others => '0');
				act_scroll_y <= (others => '0');
				act_trans_col <= (others => '0');
				act_crop_l16 <= (others => '0');
				act_crop_r16 <= (others => '1');
				act_crop_t <= (others => '0');
				act_crop_b <= (others => '1');
				act_pal_win <= (others => '0');
			else
				if commit_pend = '1' and vb_s1 = '1' and vb_s2 = '0' then
					act_ctrl0 <= ctrl0;
					act_mode <= mode_reg;
					act_scroll_x16 <= scroll_x_h & scroll_x_l;
					act_scroll_y <= scroll_y;
					act_trans_col <= trans_col;
					act_crop_l16 <= crop_l_h & crop_l_l;
					act_crop_r16 <= crop_r_h & crop_r_l;
					act_crop_t <= crop_t;
					act_crop_b <= crop_b;
					act_pal_win <= pal_win;
					commit_pend <= '0';
				end if;
				if i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
				   i_io_addr(15 downto 12) = x"1" and
				   i_io_addr(11 downto 8) = x"F" then
					commit_pend <= '1';
				end if;
			end if;
		end if;
	end process;

	-- SDRAM arbiter, refresh and CPU write FIFO.
	-- Priority: refresh > CPU write > display read.  At 3.5/7 MHz a CPU write
	-- appears at most every ~32/16 clk_bus cycles, so display reads still get
	-- plenty of slots.
	process (clk_bus)
		variable push_v		: std_logic;
		variable delta_v	: unsigned(15 downto 0);
		variable count_v	: unsigned(6 downto 0);
		variable entry_v	: std_logic_vector(26 downto 0);
	begin
		if rising_edge(clk_bus) then
			sdr_wr		<= '0';
			sdr_rd		<= '0';
			sdr_rfsh	<= '0';
			rd_done		<= '0';
			push_v		:= '0';

			-- Capture a CPU memory write into the selected 16 KB page.
			-- The decision and the FIFO entry are registered first (push_r,
			-- entry_r) and committed on the following cycle.
			-- push_r is a push still waiting to be counted, so it occupies a slot.
			if i_mem_wr = '1' and ctrl0(2) = '1' and
			   (wf_count + ("000000" & push_r)) < to_unsigned(WF_DEPTH, 7) then
				if unsigned(i_mem_addr) >= unsigned(wr_base) then
					delta_v := unsigned(i_mem_addr) - unsigned(wr_base);
					if delta_v(15 downto 14) = "00" then
						-- chunk = capture screen (CTRL0 bit1 = MSB,
						-- MODE bit6 = LSB) & 16 KB page.
						entry_v := ctrl0(1) & mode_reg(6) &
						           ctrl0(7 downto 5) &
						           std_logic_vector(delta_v(13 downto 0)) &
						           i_mem_data;
						push_v := '1';
					end if;
				end if;
			end if;
			push_r  <= push_v;
			entry_r <= entry_v;

			-- Commit the previous cycle's capture.
			if push_r = '1' then
				wf_mem(to_integer(wf_wptr)) <= entry_r;
			end if;

			-- Refresh timer.
			if refresh_cnt = REFRESH_TICKS then
				refresh_cnt <= (others => '0');
				refresh_pending <= '1';
			else
				refresh_cnt <= refresh_cnt + 1;
			end if;

			case req_state is
				when ST_REQ_IDLE =>
					-- Only issue a command when the controller is in its
					-- idle state.  This also waits out the power-up init.
					if sdr_idle = '1' then
						if refresh_pending = '1' then
							sdr_rfsh <= '1';
							refresh_pending <= '0';
							req_state <= ST_RF_LOW;
						elsif wf_count /= to_unsigned(0, 7) then
							entry_v := wf_mem(to_integer(wf_rptr));
							-- chunk(5) & delta(14): 6 zero bits give a 25-bit
							-- byte address = chunk*0x4000 + delta.
							sdr_addr <= "000000" & entry_v(26 downto 8);
							sdr_data <= entry_v(7 downto 0);
							sdr_wr <= '1';
							req_state <= ST_WR_LOW;
						elsif rd_req = '1' then
							sdr_addr <= rd_addr;
							sdr_rd <= '1';
							req_state <= ST_RD_LOW;
						end if;
					end if;

				when ST_RD_LOW =>
					if sdr_idle = '0' then
						req_state <= ST_RD_HIGH;
					end if;

				when ST_RD_HIGH =>
					if sdr_idle = '1' then
						rd_data <= sdr_do;
						rd_done <= '1';
						req_state <= ST_RD_ACK;
					end if;

				when ST_RD_ACK =>
					-- The fill FSM clears rd_req after it has consumed
					-- rd_done.  Do not start the same read twice.
					if rd_req = '0' then
						req_state <= ST_REQ_IDLE;
					end if;

				when ST_WR_LOW =>
					if sdr_idle = '0' then
						req_state <= ST_WR_HIGH;
					end if;

				when ST_WR_HIGH =>
					if sdr_idle = '1' then
						req_state <= ST_REQ_IDLE;
					end if;

				when ST_RF_LOW =>
					if sdr_idle = '0' then
						req_state <= ST_RF_HIGH;
					end if;

				when ST_RF_HIGH =>
					if sdr_idle = '1' then
						req_state <= ST_REQ_IDLE;
					end if;

				when others =>
					req_state <= ST_REQ_IDLE;
			end case;

			-- FIFO pointer/count update.  A push can coincide with a pop.
			count_v := wf_count;
			if push_r = '1' then
				wf_wptr <= wf_wptr + 1;
				count_v := count_v + 1;
			end if;
			if req_state = ST_WR_HIGH and sdr_idle = '1' and
			   wf_count /= to_unsigned(0, 7) then
				wf_rptr <= wf_rptr + 1;
				count_v := count_v - 1;
			end if;
			wf_count <= count_v;
		end if;
	end process;

	-- Track the source row currently shown on the monitor.  This mirrors the
	-- ULA framegrabber, keeping both layers aligned.
	process (clk_vga)
		variable vy : integer;
	begin
		if rising_edge(clk_vga) then
			vy := to_integer(unsigned(i_vcnt)) / 2;
			-- Only advance the row pipeline on active video lines.  During
			-- vertical blanking vcnt keeps counting past 479, which would
			-- otherwise re-fill low source rows into the buffer that still
			-- holds row 0 (rendered at the end of the previous frame) and
			-- corrupt the top line.  Row 0 must not be filled at the end of
			-- row 239 (before the vblank commit); it is filled from vcnt 482
			-- instead, after the active registers have been updated.
			if vy <= 239 then
				if vy /= src_y_v then
					src_y_v <= vy;
					cur_lb_v <= not cur_lb_v;
					if vy /= 239 then
						fill_row_v <= std_logic_vector(to_unsigned((vy + 1) mod 240, 8));
						fill_buf_v <= cur_lb_v;
						row_tgl_v <= not row_tgl_v;
					end if;
				end if;
			elsif to_integer(unsigned(i_vcnt)) = 482 and
			      to_integer(unsigned(i_hcnt)) = 0 then
				fill_row_v <= (others => '0');
				fill_buf_v <= not cur_lb_v;
				row_tgl_v <= not row_tgl_v;
			end if;
			ctrl_v0 <= act_ctrl0;
			ctrl_v1 <= ctrl_v0;
			mode_v0 <= act_mode;
			mode_v1 <= mode_v0;
		end if;
	end process;

	-- Cross the row toggle into clk_bus and latch the row data on the edge.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			row_tgl_s0 <= row_tgl_v;
			row_tgl_s1 <= row_tgl_s0;
			row_tgl_s2 <= row_tgl_s1;
			row_pulse <= row_tgl_s1 xor row_tgl_s2;
			if (row_tgl_s1 xor row_tgl_s2) = '1' then
				fill_row_lat <= fill_row_v;
				fill_buf_lat <= fill_buf_v;
			end if;
		end if;
	end process;

	-- Fill the hidden layer-2 line buffer.
	process (clk_bus)
		variable vy, fyv	: integer;
		variable syv9		: unsigned(8 downto 0);
		variable vx9		: unsigned(8 downto 0);
		variable sx10		: unsigned(9 downto 0);
		variable sx8		: unsigned(7 downto 0);
		variable sxa		: unsigned(8 downto 0);
		variable wcur		: integer;
		variable x0		: integer;
		variable base		: integer;
		variable addr_v		: unsigned(24 downto 0);
		variable color_v	: std_logic_vector(7 downto 0);
		variable pat_v		: std_logic_vector(7 downto 0);
		variable valid_v	: std_logic;
		variable visible_v	: std_logic;
	begin
		if rising_edge(clk_bus) then
			lb0_wren <= '0';
			lb1_wren <= '0';

			case fill_state is
				when ST_FILL_IDLE =>
					if row_pulse = '1' and fill_active = '0' then
						vy := to_integer(unsigned(fill_row_lat));
						if act_mode(2 downto 0) = "001" then
							-- 320x240: every source row is visible.
							if vy < H_320 then
								fyv := vy;
								syv9 := resize(to_unsigned(fyv, 8), 9) +
								        resize(unsigned(act_scroll_y), 9);
								if syv9 >= to_unsigned(480, 9) then
									syv9 := syv9 - to_unsigned(480, 9);
								elsif syv9 >= to_unsigned(240, 9) then
									syv9 := syv9 - to_unsigned(240, 9);
								end if;
								fill_sy <= syv9(7 downto 0);
								fill_x <= 0;
								fill_buf <= fill_buf_lat;
								fill_active <= '1';
								fill_is320 <= '1';
								fill_nib4 <= '0';
								fill_ctrl <= act_ctrl0;
								fill_mode <= act_mode;
								fill_sx320 <= sx320_val;
								fill_scroll_x <= act_scroll_x16;
								fill_trans_col <= act_trans_col;
								fill_xlo9 <= unsigned(act_crop_l16(8 downto 0));
								fill_xhi9 <= unsigned(act_crop_r16(8 downto 0));
								if to_unsigned(fyv, 8) >= unsigned(act_crop_t) and
								   to_unsigned(fyv, 8) <= unsigned(act_crop_b) then
									fill_row_vis <= '1';
								else
									fill_row_vis <= '0';
								end if;
								fill_state <= ST_FILL_NEXT;
							end if;
						else
							-- 256x192: same window as the ULA.
							if vy >= SCREEN_Y0 and vy < SCREEN_Y0 + SCREEN_H then
								fyv := vy - SCREEN_Y0;
								syv9 := resize(to_unsigned(fyv, 8), 9) +
								        resize(unsigned(act_scroll_y), 9);
								if syv9 >= to_unsigned(384, 9) then
									syv9 := syv9 - to_unsigned(384, 9);
								elsif syv9 >= to_unsigned(192, 9) then
									syv9 := syv9 - to_unsigned(192, 9);
								end if;
								fill_sy <= syv9(7 downto 0);
								fill_x <= 0;
								fill_buf <= fill_buf_lat;
								fill_active <= '1';
								fill_is320 <= '0';
								if act_mode(2 downto 0) = "010" then
									fill_nib4 <= '1';
								else
									fill_nib4 <= '0';
								end if;
								fill_ctrl <= act_ctrl0;
								fill_mode <= act_mode;
								fill_sx320 <= sx320_val;
								fill_scroll_x <= act_scroll_x16;
								fill_trans_col <= act_trans_col;
								fill_xlo9 <= unsigned(act_crop_l16(8 downto 0));
								fill_xhi9 <= unsigned(act_crop_r16(8 downto 0));
								if to_unsigned(fyv, 8) >= unsigned(act_crop_t) and
								   to_unsigned(fyv, 8) <= unsigned(act_crop_b) then
									fill_row_vis <= '1';
								else
									fill_row_vis <= '0';
								end if;
								fill_state <= ST_FILL_NEXT;
							end if;
						end if;
					end if;

				when ST_FILL_NEXT =>
					if fill_is320 = '1' then
						wcur := W_320;
						x0 := 0;
					else
						wcur := SCREEN_W;
						x0 := SCREEN_X0;
					end if;

					if fill_x >= wcur then
						fill_active <= '0';
						fill_state <= ST_FILL_IDLE;
					else
						vx9 := to_unsigned(fill_x, 9);

						-- Crop is applied in viewport space.  The vertical
						-- crop was resolved once when the row started.
						visible_v := '0';
						if fill_ctrl(0) = '1' and fill_row_vis = '1' and
						   vx9 >= fill_xlo9 and vx9 <= fill_xhi9 then
							visible_v := '1';
						end if;

						-- Scroll: viewport -> source coordinate, with wrap.
						if fill_is320 = '1' then
							sx10 := resize(vx9, 10) + resize(fill_sx320, 10);
							if sx10 >= to_unsigned(W_320, 10) then
								sx10 := sx10 - to_unsigned(W_320, 10);
							end if;
							sxa := resize(sx10, 9);
						else
							-- 256x192: horizontal scroll wraps modulo 256, so
							-- keep the low byte of the sum (no bleed into the
							-- next row when x+scroll crosses 255).
							sx8 := vx9(7 downto 0) +
							       unsigned(fill_scroll_x(7 downto 0));
							sxa := resize(sx8, 9);
						end if;

						if visible_v = '0' then
							-- Outside the crop window: transparent pixel.
							lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(x0 + fill_x, 9));
							lb_wr_data <= '0' & x"00";
							if fill_buf = '0' then
								lb0_wren <= '1';
							else
								lb1_wren <= '1';
							end if;
							fill_x <= fill_x + 1;
						elsif fill_mode(7) = '1' then
							-- Built-in test pattern: latch the source X now and
							-- generate the pixel in the next state.  This keeps
							-- the pattern logic out of the fill_x path.
							pat_sx <= sxa;
							fill_state <= ST_FILL_PAT;
						else
							-- Normal pixel: read it from SDRAM.
							base := to_integer(unsigned(fill_mode(4 downto 3))) * BANK_SIZE;
							if fill_nib4 = '1' then
								-- 256x192, 4 bits per pixel: 128 bytes per row,
								-- left pixel in the high nibble.
								fill_odd <= sxa(0);
								addr_v := to_unsigned(base, 25) +
								          shift_left(resize(fill_sy, 25), 7) +
								          resize(shift_right(sxa, 1), 25);
							elsif fill_is320 = '1' then
								-- base + sy*320 + sx ; 320 = 256 + 64.
								addr_v := to_unsigned(base, 25) +
								          shift_left(resize(fill_sy, 25), 8) +
								          shift_left(resize(fill_sy, 25), 6) +
								          resize(sxa, 25);
							else
								addr_v := to_unsigned(base, 25) +
								          shift_left(resize(fill_sy, 25), 8) +
								          resize(sxa, 25);
							end if;
							rd_addr <= std_logic_vector(addr_v);
							rd_req <= '1';
							fill_state <= ST_FILL_WAIT;
						end if;
					end if;

				when ST_FILL_PAT =>
					if fill_is320 = '1' then
						pat_v := test_colour(pat_sx, resize(fill_sy, 9),
						                     W_320, H_320, fill_trans_col);
					else
						pat_v := test_colour(pat_sx, resize(fill_sy, 9),
						                     SCREEN_W, SCREEN_H, fill_trans_col);
					end if;
					valid_v := '1';
					if fill_mode(5) = '1' and pat_v = fill_trans_col then
						valid_v := '0';
					end if;
					if fill_is320 = '1' then
						lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(fill_x, 9));
					else
						lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(SCREEN_X0 + fill_x, 9));
					end if;
					lb_wr_data <= valid_v & pat_v;
					if fill_buf = '0' then
						lb0_wren <= '1';
					else
						lb1_wren <= '1';
					end if;
					fill_x <= fill_x + 1;
					fill_state <= ST_FILL_NEXT;

				when ST_FILL_WAIT =>
					if rd_done = '1' then
						if fill_nib4 = '1' then
							if fill_odd = '0' then
								color_v := pal16(to_integer(unsigned(rd_data(7 downto 4))));
							else
								color_v := pal16(to_integer(unsigned(rd_data(3 downto 0))));
							end if;
						else
							color_v := rd_data;
						end if;
						valid_v := '1';
						if fill_mode(5) = '1' and color_v = fill_trans_col then
							valid_v := '0';
						end if;

						if fill_is320 = '1' then
							lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(fill_x, 9));
						else
							lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(SCREEN_X0 + fill_x, 9));
						end if;
						lb_wr_data <= valid_v & color_v;
						if fill_buf = '0' then
							lb0_wren <= '1';
						else
							lb1_wren <= '1';
						end if;
						rd_req <= '0';
						fill_x <= fill_x + 1;
						fill_state <= ST_FILL_NEXT;
					end if;

				when others =>
					fill_state <= ST_FILL_IDLE;
			end case;
		end if;
	end process;

	-- The SDRAM port is registered; use the same hcnt+1 read phase as the
	-- ULA framegrabber so both pixels are presented together.
	hcnt_p1 <= std_logic_vector(unsigned(i_hcnt) + 1);
	lb_rd_addr <= (others => '0') when to_integer(unsigned(i_hcnt)) >= 639
	              else hcnt_p1(9 downto 1);
	-- Row buffers alternate by source row, so the buffer for the monitor
	-- line with vcnt is bit 1 of vcnt (= (vcnt/2) mod 2), and the buffer for
	-- the next line is vcnt(1) xor vcnt(0) (including the 524 -> 0 wrap).
	-- During horizontal blanking (hcnt >= 639) the address stays 0 and the
	-- next line's buffer is prefetched, so pixel 0 of every line (both
	-- monitor pixels of the doubled ZX pixel) comes from the right buffer.
	lb_rd_addr10 <= ((i_vcnt(1) xor i_vcnt(0)) & lb_rd_addr)
	                when to_integer(unsigned(i_hcnt)) >= 639
	                else (i_vcnt(1) & lb_rd_addr);
	l2_q <= lb_q;

	o_level <= ctrl_v1(4 downto 3);
	o_mode  <= act_mode;

	-- Final layer-2 pixel: gate to the active mode window and expand RRRGGGBB.
	process (i_hcnt, i_vcnt, i_blank, l2_q, ctrl_v1, mode_v1)
		variable hx, vy		: integer;
		variable visible_v	: std_logic;
		variable c		: std_logic_vector(7 downto 0);
		variable r3		: std_logic_vector(2 downto 0);
		variable g3		: std_logic_vector(2 downto 0);
		variable b3		: std_logic_vector(2 downto 0);
	begin
		hx := to_integer(unsigned(i_hcnt)) / 2;
		vy := to_integer(unsigned(i_vcnt)) / 2;
		visible_v := l2_q(8) and ctrl_v1(0);

		if mode_v1(2 downto 0) = "001" then
			-- 320x240: full screen.
			if hx >= W_320 or vy >= H_320 then
				visible_v := '0';
			end if;
		else
			-- 256x192: exactly the ULA picture window (pixel aligned).
			if hx < SCREEN_X0 or hx >= SCREEN_X0 + SCREEN_W or
			   vy < SCREEN_Y0 or vy >= SCREEN_Y0 + SCREEN_H then
				visible_v := '0';
			end if;
		end if;

		if i_blank = '1' then
			visible_v := '0';
		end if;

		o_visible <= visible_v;
		if visible_v = '1' then
			c := l2_q(7 downto 0);
			r3 := c(7 downto 5);
			g3 := c(4 downto 2);
			-- 2-bit blue -> 3-bit blue, LSB is OR of the two source bits.
			b3 := c(1) & c(0) & (c(1) or c(0));

			o_r <= r3 & r3 & r3(2 downto 1);
			o_g <= g3 & g3 & g3(2 downto 1);
			o_b <= b3 & b3 & b3(2 downto 1);
		else
			o_r <= (others => '0');
			o_g <= (others => '0');
			o_b <= (others => '0');
		end if;
	end process;

end architecture;
