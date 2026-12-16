library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- 640x480 framegrabber driven directly from the internal ZX screen mirror.
--
-- The 8 KB bitmap + 8 KB attributes in vram are the primary screen buffer.
-- SDRAM is not used at all: no snapshot writes, no framebuffer reads, no
-- double buffering. A small FSM converts bitmap/attributes of the next ZX
-- row into packed RGB bytes and writes them into one of two line buffers.
-- The monitor side reads the line buffers at 25.2 MHz and repeats each
-- ZX pixel 2x2. Border is generated live from the current #FE value.
--
-- Packed pixel byte: R2 = bits(7 downto 6), G2 = (5 downto 4),
-- B2 = (3 downto 2), bits(1 downto 0) = "00".
entity fb640 is port (
	clk_bus		: in std_logic;
	clk_vga		: in std_logic;

	-- ZX capture side (clk_bus)
	i_wr_stb	: in std_logic;
	i_wr_addr	: in std_logic_vector(13 downto 0);
	i_wr_data	: in std_logic_vector(7 downto 0);
	i_fe_wr		: in std_logic;
	i_fe_data	: in std_logic_vector(7 downto 0);
	i_int_fall	: in std_logic;
	i_page		: in std_logic; -- #7FFD D3: 0 = screen at #4000, 1 = screen at #C000

	-- Monitor side (clk_vga)
	i_hcnt		: in std_logic_vector(9 downto 0);
	i_vcnt		: in std_logic_vector(9 downto 0);
	i_blank		: in std_logic;
	i_flash		: in std_logic;

	-- External SDRAM (kept in the port list, not used)
	DRAM_DQ		: inout std_logic_vector(7 downto 0);
	DRAM_A		: out std_logic_vector(12 downto 0);
	DRAM_BA		: out std_logic_vector(1 downto 0);
	DRAM_DQM	: out std_logic;
	DRAM_CLK	: out std_logic;
	DRAM_NWE	: out std_logic;
	DRAM_NCAS	: out std_logic;
	DRAM_NRAS	: out std_logic;

	-- RGB output
	o_r		: out std_logic_vector(7 downto 0);
	o_g		: out std_logic_vector(7 downto 0);
	o_b		: out std_logic_vector(7 downto 0);

	-- Debug (names kept for compatibility with the top-level overlay)
	o_snap_active	: out std_logic;	-- line fill active
	o_display_buf	: out std_logic;	-- line buffer being filled
	o_line_ticks	: out std_logic_vector(15 downto 0);
	o_int_seen	: out std_logic;
	o_init_done	: out std_logic);
end entity;

architecture rtl of fb640 is
	constant SCREEN_X0	: integer := 32;
	constant SCREEN_Y0	: integer := 24;
	constant SCREEN_W	: integer := 256;
	constant SCREEN_H	: integer := 192;

	signal border_color	: std_logic_vector(7 downto 0) := (others => '0');

	-- Internal ZX screen mirror (primary buffer)
	signal shadow_ra	: std_logic_vector(13 downto 0) := (others => '0');
	signal shadow_rd	: std_logic_vector(7 downto 0);

	-- Interrupt/flash/debug (clk_bus domain)
	signal flash_s0		: std_logic := '0';
	signal flash_s1		: std_logic := '0';
	signal int_seen		: std_logic := '0';
	signal line_ticks	: unsigned(15 downto 0) := (others => '0');

	-- Output row tracking (clk_vga domain)
	signal src_y_v		: integer range 0 to 239 := 0;
	signal cur_lb_v		: std_logic := '0';
	signal row_change_v	: std_logic := '0';
	signal border_v0	: std_logic_vector(7 downto 0) := (others => '0');
	signal border_v1	: std_logic_vector(7 downto 0) := (others => '0');

	-- Row information synchronized into clk_bus for the fill FSM
	signal row_change_s0	: std_logic := '0';
	signal row_change_s1	: std_logic := '0';
	signal fill_row_s0	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_row_s1	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_buf_s0	: std_logic := '0';
	signal fill_buf_s1	: std_logic := '0';

	-- vram -> line buffer fill FSM (clk_bus)
	type fill_state_t is (
		ST_FILL_IDLE,
		ST_FILL_BMP_ADDR, ST_FILL_BMP_WAIT, ST_FILL_BMP_DATA,
		ST_FILL_ATTR_ADDR, ST_FILL_ATTR_WAIT, ST_FILL_ATTR_DATA,
		ST_FILL_PIXEL);
	signal fill_state	: fill_state_t := ST_FILL_IDLE;
	signal fill_active	: std_logic := '0';
	signal fill_row		: integer range 0 to 239 := 0;
	signal fill_x		: integer range 0 to 319 := 0;
	signal fill_cell	: integer range 0 to 31 := 0;
	signal fill_bit		: integer range 0 to 7 := 0;
	signal fill_page	: std_logic := '0';
	signal fill_buf		: std_logic := '0';
	-- ZX row (0..191) for the source row currently being filled.
	signal fill_zx_row	: integer range 0 to 191 := 0;
	signal cur_bitmap	: std_logic_vector(7 downto 0) := (others => '0');
	signal cur_attr		: std_logic_vector(7 downto 0) := (others => '0');

	-- Line RAMs
	signal lb0_wren		: std_logic := '0';
	signal lb1_wren		: std_logic := '0';
	signal lb_wr_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal fill_data	: std_logic_vector(7 downto 0) := (others => '0');
	signal lb0_q, lb1_q	: std_logic_vector(7 downto 0);
	signal hcnt_p1		: std_logic_vector(9 downto 0);
	signal px		: std_logic_vector(7 downto 0);

	function bitmap_addr(y : integer; col : integer) return integer is
	begin
		return ((y/64)*2048) + ((y mod 8)*256) + (((y/8) mod 8)*32) + col;
	end function;

	function attr_addr(y : integer; col : integer) return integer is
	begin
		return 6144 + ((y/8)*32) + col;
	end function;

	function border_byte(d : std_logic_vector(7 downto 0)) return std_logic_vector is
	begin
		-- #FE D1=R, D2=G, D0=B, as in the original renderer.
		return d(1) & '0' & d(2) & '0' & d(0) & '0' & "00";
	end function;

	function pixel_byte(attr : std_logic_vector(7 downto 0);
	                    bitval : std_logic; flash : std_logic)
	                    return std_logic_vector is
		variable r, g, b, br : std_logic;
	begin
		-- ZX flash applies only when attribute bit 7 is set.
		if (bitval xor (flash and attr(7))) = '0' then
			r := attr(4); g := attr(5); b := attr(3); br := attr(6);
		else
			r := attr(1); g := attr(2); b := attr(0); br := attr(6);
		end if;
		return r & (r and br) & g & (g and br) & b & (b and br) & "00";
	end function;
begin

	-- Primary screen buffer: port A written by the ZX bus, port B read by the
	-- line-fill FSM. Both ports run on clk_bus, so no clock crossing is needed.
	U_MIRROR: entity work.vram
	port map (
		address_a	=> i_wr_addr,
		address_b	=> shadow_ra,
		clock_a		=> clk_bus,
		clock_b		=> clk_bus,
		data_a		=> i_wr_data,
		data_b		=> (others => '0'),
		wren_a		=> i_wr_stb,
		wren_b		=> '0',
		q_a		=> open,
		q_b		=> shadow_rd);

	U_LB0: entity work.line_ram
	port map (
		clock_a		=> clk_bus, address_a => lb_wr_addr,
		data_a		=> fill_data, wren_a => lb0_wren,
		clock_b		=> clk_vga, address_b => lb_rd_addr, q_b => lb0_q);

	U_LB1: entity work.line_ram
	port map (
		clock_a		=> clk_bus, address_a => lb_wr_addr,
		data_a		=> fill_data, wren_a => lb1_wren,
		clock_b		=> clk_vga, address_b => lb_rd_addr, q_b => lb1_q);

	-- SDRAM is not used by this design. Keep its pins inactive.
	DRAM_DQ		<= (others => 'Z');
	DRAM_A		<= (others => '0');
	DRAM_BA		<= (others => '0');
	DRAM_DQM	<= '1';
	DRAM_CLK	<= '0';
	DRAM_NWE	<= '1';
	DRAM_NCAS	<= '1';
	DRAM_NRAS	<= '1';

	-- Latch live border colour and synchronize slow control signals.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_fe_wr = '1' then
				border_color <= border_byte(i_fe_data);
			end if;
			flash_s0 <= i_flash;
			flash_s1 <= flash_s0;
			if i_int_fall = '1' then
				int_seen <= '1';
			end if;
		end if;
	end process;

	-- Track the source row currently shown on the monitor. Each source row is
	-- displayed on two monitor lines; the line buffers alternate every row.
	process (clk_vga)
		variable vy : integer;
	begin
		if rising_edge(clk_vga) then
			vy := to_integer(unsigned(i_vcnt)) / 2;
			row_change_v <= '0';
			if vy /= src_y_v then
				src_y_v <= vy;
				cur_lb_v <= not cur_lb_v;
				row_change_v <= '1';
			end if;
			border_v0 <= border_color;
			border_v1 <= border_v0;
		end if;
	end process;

	-- src_y_v/row_change_v are updated together in clk_vga; sampling both here
	-- keeps fill_row_s1 and row_change_s1 aligned. The row to fill is the one
	-- AFTER the row that just became visible.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			row_change_s0 <= row_change_v;
			row_change_s1 <= row_change_s0;
			fill_row_s0 <= std_logic_vector(to_unsigned((src_y_v + 1) mod 240, 8));
			fill_row_s1 <= fill_row_s0;
			fill_buf_s0 <= cur_lb_v;
			fill_buf_s1 <= fill_buf_s0;
		end if;
	end process;

	-- Fill the line buffer that is NOT currently displayed. For each 8-pixel
	-- character cell: read bitmap, read attribute, then emit 8 packed pixels.
	-- 32 cells * (2 read + 8 write) = 320 clk_bus cycles (~2.8 us), well inside
	-- the 63.5 us available for one source row.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			lb0_wren <= '0';
			lb1_wren <= '0';

			case fill_state is
				when ST_FILL_IDLE =>
					if row_change_s1 = '1' then
						fill_active <= '0';
						if to_integer(unsigned(fill_row_s1)) >= SCREEN_Y0 and
						   to_integer(unsigned(fill_row_s1)) < SCREEN_Y0 + SCREEN_H then
							fill_row <= to_integer(unsigned(fill_row_s1));
							fill_zx_row <= to_integer(unsigned(fill_row_s1)) - SCREEN_Y0;
							fill_x <= SCREEN_X0;
							fill_cell <= 0;
							fill_page <= i_page;
							fill_buf <= not fill_buf_s1;
							fill_active <= '1';
							fill_state <= ST_FILL_BMP_ADDR;
						end if;
					end if;

				when ST_FILL_BMP_ADDR =>
					shadow_ra <= fill_page & std_logic_vector(to_unsigned(bitmap_addr(fill_zx_row, fill_cell), 13));
					fill_state <= ST_FILL_BMP_WAIT;

				when ST_FILL_BMP_WAIT =>
					-- vram registers port-B address on CLOCK1, and q_b is
					-- unregistered: data appears two clocks after shadow_ra
					-- is assigned. Keep this state so the next one samples
					-- the bitmap byte, not the previous address's data.
					fill_state <= ST_FILL_BMP_DATA;

				when ST_FILL_BMP_DATA =>
					cur_bitmap <= shadow_rd;
					shadow_ra <= fill_page & std_logic_vector(to_unsigned(attr_addr(fill_zx_row, fill_cell), 13));
					fill_state <= ST_FILL_ATTR_WAIT;

				when ST_FILL_ATTR_WAIT =>
					fill_state <= ST_FILL_ATTR_DATA;

				when ST_FILL_ATTR_DATA =>
					cur_attr <= shadow_rd;
					fill_bit <= 7;
					-- fill_x must keep advancing across cells. It is reset only
					-- once at the start of a row (ST_FILL_IDLE).
					fill_state <= ST_FILL_PIXEL;

				when ST_FILL_PIXEL =>
					lb_wr_addr <= std_logic_vector(to_unsigned(fill_x, 9));
					fill_data <= pixel_byte(cur_attr, cur_bitmap(fill_bit), flash_s1);
					if fill_buf = '0' then
						lb0_wren <= '1';
					else
						lb1_wren <= '1';
					end if;

					if fill_bit = 0 then
						if fill_cell = 31 then
							fill_state <= ST_FILL_IDLE;
							fill_active <= '0';
							line_ticks <= line_ticks + 1;
						else
							fill_cell <= fill_cell + 1;
							fill_x <= fill_x + 1;
							fill_state <= ST_FILL_BMP_ADDR;
						end if;
					else
						fill_bit <= fill_bit - 1;
						fill_x <= fill_x + 1;
					end if;

				when others =>
					fill_state <= ST_FILL_IDLE;
			end case;
		end if;
	end process;

	-- Monitor output: repeat each framebuffer pixel 2x2. The line RAM output
	-- is registered; use hcnt+1 so the byte reaches the HDMI input aligned
	-- with sync/blank.
	hcnt_p1 <= std_logic_vector(unsigned(i_hcnt) + 1);
	lb_rd_addr <= (others => '0') when to_integer(unsigned(i_hcnt)) >= 640 else hcnt_p1(9 downto 1);
	px <= lb1_q when cur_lb_v = '1' else lb0_q;

	-- Border pixels are generated live from the current #FE value; only the
	-- 256x192 screen area comes from the line buffer.
	process (i_hcnt, i_vcnt, i_blank, px, border_v1)
		variable hx, vy : integer;
		variable in_screen : boolean;
		variable c : std_logic_vector(7 downto 0);
	begin
		hx := to_integer(unsigned(i_hcnt)) / 2;
		vy := to_integer(unsigned(i_vcnt)) / 2;
		in_screen := hx >= SCREEN_X0 and hx < SCREEN_X0 + SCREEN_W and
		             vy >= SCREEN_Y0 and vy < SCREEN_Y0 + SCREEN_H;
		if in_screen then
			c := px;
		else
			c := border_v1;
		end if;

		if i_blank = '1' then
			o_r <= (others => '0');
			o_g <= (others => '0');
			o_b <= (others => '0');
		else
			-- Repeat the full 2-bit channel four times, exactly like the
			-- original renderer (vga_r & vga_r & vga_r & vga_r).
			o_r <= c(7) & c(6) & c(7) & c(6) & c(7) & c(6) & c(7) & c(6);
			o_g <= c(5) & c(4) & c(5) & c(4) & c(5) & c(4) & c(5) & c(4);
			o_b <= c(3) & c(2) & c(3) & c(2) & c(3) & c(2) & c(3) & c(2);
		end if;
	end process;

	o_snap_active <= fill_active;
	o_display_buf <= fill_buf;
	o_line_ticks <= std_logic_vector(line_ticks);
	o_int_seen <= int_seen;
	o_init_done <= '1';
end architecture;
