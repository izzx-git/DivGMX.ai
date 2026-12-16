library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- Tilemap layer for the DivGMX ZX videocard.
--
-- 256 tiles, each 8x8 pixels at 4 bits per pixel (16 colours).  The screen
-- is 40x30 tiles and covers the whole 320x240 logical picture, i.e. the
-- complete 640x480 output after the 2x2 pixel doubling.  A 4-bit pixel is an
-- index into a 16-entry window of the global 256-colour palette; the window
-- is selected by MODE bits 7:4 and is refreshed continuously by the palette
-- broadcast from the top level.
--
-- Two tilemaps (main and shadow) are stored, selected for display by MODE
-- bit 0.  Scrolling wraps modulo 320x240 and cropping uses inclusive
-- viewport coordinates, the same convention as layer 2.
--
-- The layer is rendered one scanline ahead into a ping-pong line buffer in
-- the clk_bus domain, exactly like layer 2 and the sprite layer, so all
-- layers stay pixel aligned on the monitor.
--
-- Register map (low byte 0x5B, address bits 15..12 = 0x3, so 0x305B..0x3F5B):
--   0x305B  CTRL      bit0 display enable
--                     bit1 transparent colour enable
--                     bits4:3 layer priority level 0..3
--   0x315B  SCROLL_X  low 8 bits
--   0x325B  SCROLL_X  bit8
--   0x335B  SCROLL_Y  0..239 (wraps modulo 240)
--   0x345B  MODE      bit0 display map (0 = main, 1 = shadow)
--                     bit1 write target (0 = tilemap, 1 = tile patterns)
--                     bit2 CPC game geometry: 320x200 centered in 320x240,
--                           160-line scrolling playfield + 40-line fixed panel
--                     bits7:4 palette window (16-colour group)
--   0x355B  TRANS_COL transparent pixel index 0..15
--   0x365B  CROP_LEFT  low byte
--   0x375B  CROP_LEFT  high byte
--   0x385B  CROP_RIGHT low byte
--   0x395B  CROP_RIGHT high byte
--   0x3A5B  CROP_TOP
--   0x3B5B  CROP_BOTTOM
--   0x3C5B  PTR low
--   0x3D5B  PTR high (bit4..0; bit12..8)
--   0x3E5B  DATA: write to the selected memory at PTR, then PTR increments
--
-- Tilemap entries are one tile index byte.  Pattern memory is linear:
-- 32 bytes per tile, byte address = tile*32 + row*4 + column/2, with the
-- left (even) pixel in bits 7:4 and the right (odd) pixel in bits 3:0.
entity tilemap is
port (
	clk_bus		: in std_logic;
	clk_vga		: in std_logic;
	i_reset_n	: in std_logic;

	-- Control-port write, already synchronized to clk_bus by the top level.
	i_io_wr		: in std_logic;
	i_io_addr	: in std_logic_vector(15 downto 0);
	i_io_data	: in std_logic_vector(7 downto 0);

	-- Global palette broadcast (free-running 256-entry sweep).
	i_pal_idx	: in std_logic_vector(7 downto 0);
	i_pal_data	: in std_logic_vector(7 downto 0);

	-- Monitor timing.
	i_hcnt		: in std_logic_vector(9 downto 0);
	i_vcnt		: in std_logic_vector(9 downto 0);
	i_blank		: in std_logic;

	-- Expanded RGB and pixel visibility for the final mixer.
	o_r		: out std_logic_vector(7 downto 0);
	o_g		: out std_logic_vector(7 downto 0);
	o_b		: out std_logic_vector(7 downto 0);
	o_visible	: out std_logic;
	o_level		: out std_logic_vector(1 downto 0));
end entity;

architecture rtl of tilemap is
	constant W		: integer := 320;
	constant H		: integer := 240;
	constant COLS		: integer := 40;
	constant MAP_ENTRIES	: integer := 1200;	-- 40 * 30
	constant MAP_DEPTH	: integer := 4096;
	constant PAT_DEPTH	: integer := 8192;	-- 256 tiles * 32 bytes

	-- Control registers (clk_bus).
	signal ctrl		: std_logic_vector(7 downto 0) := (others => '0');
	signal scroll_x		: unsigned(8 downto 0) := (others => '0');
	signal scroll_y		: unsigned(7 downto 0) := (others => '0');
	signal mode_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal trans_col	: std_logic_vector(3 downto 0) := (others => '0');
	signal crop_l16		: std_logic_vector(15 downto 0) := (others => '0');
	signal crop_r16		: std_logic_vector(15 downto 0) := (others => '1');
	signal crop_t		: std_logic_vector(7 downto 0) := (others => '0');
	signal crop_b		: std_logic_vector(7 downto 0) := (others => '1');

	-- Active copies, read by the line fill and the mixer.  The registers
	-- above are the write side; they are copied on the monitor vertical
	-- blank after a write to the commit port (#3F5B).  MODE palette bits and
	-- the write target are not latched: they do not change the picture.
	signal act_ctrl	: std_logic_vector(7 downto 0) := (others => '0');
	signal act_sx		: unsigned(8 downto 0) := (others => '0');
	signal act_sy		: unsigned(7 downto 0) := (others => '0');
	signal act_map		: std_logic := '0';
	signal act_cpc_geom	: std_logic := '0';
	signal act_l16		: std_logic_vector(15 downto 0) := (others => '0');
	signal act_r16		: std_logic_vector(15 downto 0) := (others => '1');
	signal act_t		: std_logic_vector(7 downto 0) := (others => '0');
	signal act_b		: std_logic_vector(7 downto 0) := (others => '1');
	signal commit_pend	: std_logic := '0';
	signal vblank_v		: std_logic := '0';
	signal vb_s0		: std_logic := '0';
	signal vb_s1		: std_logic := '0';
	signal vb_s2		: std_logic := '0';
	signal ptr		: unsigned(12 downto 0) := (others => '0');

	-- Palette window.
	type pal16_t is array (0 to 15) of std_logic_vector(7 downto 0);
	signal pal16		: pal16_t := (others => (others => '0'));

	function pal16_get(p : pal16_t; i : std_logic_vector(3 downto 0))
		return std_logic_vector is
	begin
		return p(to_integer(unsigned(i)));
	end function;

	-- Tilemap memory: two 1200-entry maps, bank bit = address bit 11.
	type map_t is array (0 to MAP_DEPTH - 1) of std_logic_vector(7 downto 0);
	signal map_ram		: map_t := (others => (others => '0'));
	signal map_we		: std_logic := '0';
	signal map_waddr	: std_logic_vector(11 downto 0) := (others => '0');
	signal map_wdata	: std_logic_vector(7 downto 0) := (others => '0');
	signal map_raddr	: std_logic_vector(11 downto 0) := (others => '0');
	signal map_q		: std_logic_vector(7 downto 0) := (others => '0');

	-- Tile pattern memory.
	type pat_t is array (0 to PAT_DEPTH - 1) of std_logic_vector(7 downto 0);
	signal pat_ram		: pat_t := (others => (others => '0'));
	signal pat_we		: std_logic := '0';
	signal pat_waddr	: std_logic_vector(12 downto 0) := (others => '0');
	signal pat_wdata	: std_logic_vector(7 downto 0) := (others => '0');
	signal pat_raddr	: std_logic_vector(12 downto 0) := (others => '0');
	signal pat_q		: std_logic_vector(7 downto 0) := (others => '0');
	-- One-entry pixel pipeline: the palette lookup is registered before the
	-- line-buffer write so that the pattern RAM access, the nibble select and
	-- the 16-entry palette mux are not all on the 112.5 MHz write path.
	signal wdata_r		: std_logic_vector(8 downto 0) := (others => '0');
	signal waddr_r		: std_logic_vector(9 downto 0) := (others => '0');

	-- Ping-pong line buffer, same 9-bit format as layer 2.
	signal lb0_wren		: std_logic := '0';
	signal lb1_wren		: std_logic := '0';
	signal lb_wren		: std_logic := '0';
	signal lb_wr_addr	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_wr_data	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr10	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_q		: std_logic_vector(8 downto 0);
	signal hcnt_p1		: std_logic_vector(9 downto 0) := (others => '0');
	signal tm_q		: std_logic_vector(8 downto 0) := (others => '0');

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
	signal row_ready	: std_logic := '0';

	-- Control synchronized to clk_vga for the mixer.
	signal ctrl_v0		: std_logic_vector(7 downto 0) := (others => '0');
	signal ctrl_v1		: std_logic_vector(7 downto 0) := (others => '0');

	-- Line fill engine (clk_bus).
	type fst_t is (
		ST_IDLE, ST_YBASE, ST_YSCROLL, ST_YWRAP1, ST_YWRAP2,
		ST_NEXT, ST_MWAIT, ST_MAP,
		ST_PWAIT, ST_WRITE, ST_PALW, ST_WRB);
	-- Nibble and valid flag from ST_WRITE, palette lookup in ST_PALW.  Keeps
	-- the pattern RAM output off the palette multiplexer path.
	signal f_pix4		: std_logic_vector(3 downto 0) := (others => '0');
	signal f_valid		: std_logic := '0';
	signal fst		: fst_t := ST_IDLE;

	signal f_x		: integer range 0 to W := 0;
	signal f_buf		: std_logic := '0';
	signal f_tr		: unsigned(4 downto 0) := (others => '0');
	signal f_pr		: unsigned(2 downto 0) := (others => '0');
	signal f_rowvis		: std_logic := '0';
	signal f_scroll_x_en	: std_logic := '1';
	signal f_game_geom	: std_logic := '0';
	signal f_yraw		: unsigned(7 downto 0) := (others => '0');
	signal f_yadj		: unsigned(7 downto 0) := (others => '0');
	signal f_yvalid		: std_logic := '0';
	signal f_sy		: unsigned(7 downto 0) := (others => '0');
	signal f_sy_sum		: unsigned(8 downto 0) := (others => '0');
	signal f_ct		: unsigned(7 downto 0) := (others => '0');
	signal f_cb		: unsigned(7 downto 0) := (others => '1');
	signal f_ctrl		: std_logic_vector(7 downto 0) := (others => '0');
	signal f_mode		: std_logic_vector(7 downto 0) := (others => '0');
	signal f_trans		: std_logic_vector(3 downto 0) := (others => '0');
	signal f_pc		: unsigned(2 downto 0) := (others => '0');
begin

	-- Control registers.  i_reset_n is the synchronous active-low reset taken
	-- from the buffered ZX reset line, so a computer reset returns every
	-- tilemap register to its initial state.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			map_we <= '0';
			pat_we <= '0';
			if i_reset_n = '0' then
				ctrl		<= (others => '0');
				scroll_x	<= (others => '0');
				scroll_y	<= (others => '0');
				mode_reg	<= (others => '0');
				trans_col	<= (others => '0');
				crop_l16	<= (others => '0');
				crop_r16	<= (others => '1');
				crop_t		<= (others => '0');
				crop_b		<= (others => '1');
				ptr		<= (others => '0');
			elsif i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
			      i_io_addr(15 downto 12) = x"3" then
				case i_io_addr(11 downto 8) is
					when x"0" =>
						ctrl <= i_io_data;
					when x"1" =>
						scroll_x(7 downto 0) <= unsigned(i_io_data);
					when x"2" =>
						scroll_x(8) <= i_io_data(0);
					when x"3" =>
						scroll_y <= unsigned(i_io_data);
					when x"4" =>
						mode_reg <= i_io_data;
					when x"5" =>
						trans_col <= i_io_data(3 downto 0);
					when x"6" =>
						crop_l16(7 downto 0) <= i_io_data;
					when x"7" =>
						crop_l16(15 downto 8) <= i_io_data;
					when x"8" =>
						crop_r16(7 downto 0) <= i_io_data;
					when x"9" =>
						crop_r16(15 downto 8) <= i_io_data;
					when x"A" =>
						crop_t <= i_io_data;
					when x"B" =>
						crop_b <= i_io_data;
					when x"C" =>
						ptr(7 downto 0) <= unsigned(i_io_data);
					when x"D" =>
						ptr(12 downto 8) <= unsigned(i_io_data(4 downto 0));
					when x"E" =>
						if mode_reg(1) = '1' then
							pat_waddr <= std_logic_vector(ptr);
							pat_wdata <= i_io_data;
							pat_we    <= '1';
						elsif ptr < to_unsigned(MAP_ENTRIES, 13) then
							map_waddr <= mode_reg(0) &
							             std_logic_vector(ptr(10 downto 0));
							map_wdata <= i_io_data;
							map_we    <= '1';
						end if;
						ptr <= ptr + 1;
					when others =>
						null;
				end case;
			end if;
		end if;
	end process;

	-- Tilemap RAM: simple dual port, written by the CPU and read by the
	-- scanline fill engine.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if map_we = '1' then
				map_ram(to_integer(unsigned(map_waddr))) <= map_wdata;
			end if;
			map_q <= map_ram(to_integer(unsigned(map_raddr)));
		end if;
	end process;

	-- Pattern RAM: simple dual port.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if pat_we = '1' then
				pat_ram(to_integer(unsigned(pat_waddr))) <= pat_wdata;
			end if;
			pat_q <= pat_ram(to_integer(unsigned(pat_raddr)));
		end if;
	end process;

	-- Palette window, refreshed by the free-running global sweep.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_pal_idx(7 downto 4) = mode_reg(7 downto 4) then
				pal16(to_integer(unsigned(i_pal_idx(3 downto 0)))) <= i_pal_data;
			end if;
		end if;
	end process;

	-- True dual-port line buffer, write side clk_bus, read side clk_vga.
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

	-- Track the source row currently shown on the monitor.
	process (clk_vga)
		variable vy : integer;
	begin
		if rising_edge(clk_vga) then
			vy := to_integer(unsigned(i_vcnt)) / 2;
			-- Row 0 is filled from the vblank pulse below, after the commit
			-- at vcnt 480, so the top line of a frame uses the same active
			-- registers as the rest of the frame.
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
			ctrl_v0 <= act_ctrl;
			ctrl_v1 <= ctrl_v0;
		end if;
	end process;

	-- Monitor vertical blank pulse (clk_vga), same point as the sprite latch.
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

	-- Commit: arm on a write to #3F5B, copy the write side to the active
	-- copies on the first synchronized vertical blank after that.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			vb_s0 <= vblank_v;
			vb_s1 <= vb_s0;
			vb_s2 <= vb_s1;
			if i_reset_n = '0' then
				commit_pend <= '0';
				act_ctrl <= (others => '0');
				act_sx	 <= (others => '0');
				act_sy	 <= (others => '0');
				act_map	 <= '0';
				act_cpc_geom <= '0';
				act_l16	 <= (others => '0');
				act_r16	 <= (others => '1');
				act_t	 <= (others => '0');
				act_b	 <= (others => '1');
			else
				if commit_pend = '1' and vb_s1 = '1' and vb_s2 = '0' then
					act_ctrl <= ctrl;
					act_sx	 <= scroll_x;
					act_sy	 <= scroll_y;
					act_map	 <= mode_reg(0);
					act_cpc_geom <= mode_reg(2);
					act_l16	 <= crop_l16;
					act_r16	 <= crop_r16;
					act_t	 <= crop_t;
					act_b	 <= crop_b;
					commit_pend <= '0';
				end if;
				if i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
				   i_io_addr(15 downto 12) = x"3" and i_io_addr(11 downto 8) = x"F" then
					commit_pend <= '1';
				end if;
			end if;
		end if;
	end process;

	-- Cross the row toggle into clk_bus and latch the row to render.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			row_tgl_s0 <= row_tgl_v;
			row_tgl_s1 <= row_tgl_s0;
			row_tgl_s2 <= row_tgl_s1;
			row_pulse  <= row_tgl_s1 xor row_tgl_s2;
			if (row_tgl_s1 xor row_tgl_s2) = '1' then
				fill_row_lat <= fill_row_v;
				fill_buf_lat <= fill_buf_v;
			end if;
		end if;
	end process;

	-- Scanline fill engine.  For every visible pixel the map entry is read,
	-- then the pattern byte, then the palette window is applied.
	process (clk_bus)
		variable sy9	: unsigned(8 downto 0);
		variable sx9	: unsigned(9 downto 0);
		variable idx	: unsigned(10 downto 0);
		variable pa	: unsigned(12 downto 0);
		variable pix4	: std_logic_vector(3 downto 0);
		variable valid	: std_logic;
		variable visx	: std_logic;
		variable yv	: integer;
		variable y_valid	: std_logic;
	begin
		if rising_edge(clk_bus) then
			lb0_wren <= '0';
			lb1_wren <= '0';

			if i_reset_n = '0' then
				fst <= ST_IDLE;
				row_ready <= '0';
			else
				if row_pulse = '1' then
					row_ready <= '1';
				end if;

				case fst is
					when ST_IDLE =>
						if row_ready = '1' then
							row_ready <= '0';
							f_buf <= fill_buf_lat;
							f_ctrl <= act_ctrl;
							f_mode <= mode_reg;
							f_trans <= trans_col;
							f_game_geom <= act_cpc_geom;
							f_yraw <= unsigned(fill_row_lat);
							f_sy <= act_sy;
							f_ct <= unsigned(act_t);
							f_cb <= unsigned(act_b);
							fst <= ST_YBASE;
						end if;

					when ST_YBASE =>
						-- Separate screen-origin adjustment from scroll math
						-- to keep the clk_bus critical path short.
						yv := to_integer(f_yraw);
						y_valid := '1';
						if f_game_geom = '1' then
							if yv < 20 or yv >= 220 then
								y_valid := '0';
								yv := 0;
							else
								yv := yv - 20;
							end if;
						end if;
						f_yadj <= to_unsigned(yv, 8);
						f_yvalid <= y_valid;
						if f_game_geom = '1' then
							if y_valid = '1' and yv < 160 then
								f_scroll_x_en <= '1';
							else
								f_scroll_x_en <= '0';
							end if;
						else
							if yv < 200 then
								f_scroll_x_en <= '1';
							else
								f_scroll_x_en <= '0';
							end if;
						end if;
						fst <= ST_YSCROLL;

					when ST_YSCROLL =>
						if f_scroll_x_en = '1' then
							sy9 := resize(f_yadj, 9) + resize(f_sy, 9);
						else
							sy9 := resize(f_yadj, 9);
						end if;
						f_sy_sum <= sy9;
						fst <= ST_YWRAP1;

					when ST_YWRAP1 =>
						sy9 := f_sy_sum;
						if f_game_geom = '1' then
							if sy9 >= to_unsigned(320, 9) then
								sy9 := sy9 - to_unsigned(160, 9);
							end if;
						else
							if sy9 >= to_unsigned(400, 9) then
								sy9 := sy9 - to_unsigned(200, 9);
							end if;
						end if;
						f_sy_sum <= sy9;
						fst <= ST_YWRAP2;

					when ST_YWRAP2 =>
						sy9 := f_sy_sum;
						if f_game_geom = '1' then
							if sy9 >= to_unsigned(160, 9) then
								sy9 := sy9 - to_unsigned(160, 9);
							end if;
						else
							if sy9 >= to_unsigned(200, 9) then
								sy9 := sy9 - to_unsigned(200, 9);
							end if;
						end if;
						f_tr <= sy9(7 downto 3);
						f_pr <= sy9(2 downto 0);
						if f_yvalid = '1' and f_yadj >= f_ct and f_yadj <= f_cb then
							f_rowvis <= '1';
						else
							f_rowvis <= '0';
						end if;
						f_x <= 0;
						fst <= ST_NEXT;

					when ST_NEXT =>
						if f_x >= W then
							fst <= ST_IDLE;
						else
							-- Crop is applied in viewport space.
							visx := '0';
							if f_ctrl(0) = '1' and f_rowvis = '1' and
							   resize(to_unsigned(f_x, 16), 16) >= unsigned(act_l16) and
							   resize(to_unsigned(f_x, 16), 16) <= unsigned(act_r16) then
								visx := '1';
							end if;

							if visx = '0' then
								lb_wr_addr <= f_buf & std_logic_vector(to_unsigned(f_x, 9));
								lb_wr_data <= '0' & x"00";
								if f_buf = '0' then
									lb0_wren <= '1';
								else
									lb1_wren <= '1';
								end if;
								f_x <= f_x + 1;
							else
								-- Horizontal scroll, wrap modulo 320.  Fixed
								-- status rows are not scrolled.
								if f_scroll_x_en = '0' then
									sx9 := resize(to_unsigned(f_x, 10), 10);
								else
									sx9 := resize(to_unsigned(f_x, 10), 10) +
									       resize(act_sx, 10);
								end if;
								if sx9 >= to_unsigned(640, 10) then
									sx9 := sx9 - to_unsigned(640, 10);
								elsif sx9 >= to_unsigned(320, 10) then
									sx9 := sx9 - to_unsigned(320, 10);
								end if;
								f_pc <= sx9(2 downto 0);
								idx := resize(f_tr, 11) sll 5;	-- tr * 32
								idx := idx + (resize(f_tr, 11) sll 3); -- + tr * 8
								idx := idx + resize(sx9(8 downto 3), 11);
								map_raddr <= act_map & std_logic_vector(idx(10 downto 0));
								fst <= ST_MWAIT;
							end if;
						end if;

					when ST_MWAIT =>
						fst <= ST_MAP;

					when ST_MAP =>
						-- map_q holds the tile index for this pixel.
						pa := resize(unsigned(map_q), 13) sll 5;	-- tile*32
						pa := pa + (resize(f_pr, 13) sll 2);		-- + row*4
						pa := pa + resize(f_pc(2 downto 1), 13);	-- + col/2
						pat_raddr <= std_logic_vector(pa);
						fst <= ST_PWAIT;

					when ST_PWAIT =>
						fst <= ST_WRITE;

					when ST_WRITE =>
						if f_pc(0) = '1' then
							pix4 := pat_q(3 downto 0);
						else
							pix4 := pat_q(7 downto 4);
						end if;
						valid := f_ctrl(0);
						if f_ctrl(1) = '1' and pix4 = f_trans then
							valid := '0';
						end if;

						-- Register the palette result, then write it in the
						-- next cycle (see wdata_r note above).
						waddr_r <= f_buf & std_logic_vector(to_unsigned(f_x, 9));
						f_pix4 <= pix4;
						f_valid <= valid;
						f_x <= f_x + 1;
						fst <= ST_PALW;

					when ST_PALW =>
						wdata_r <= f_valid & pal16_get(pal16, f_pix4);
						fst <= ST_WRB;

					when ST_WRB =>
						lb_wr_addr <= waddr_r;
						lb_wr_data <= wdata_r;
						if waddr_r(9) = '0' then
							lb0_wren <= '1';
						else
							lb1_wren <= '1';
						end if;
						fst <= ST_NEXT;

					when others =>
						fst <= ST_IDLE;
				end case;
			end if;
		end if;
	end process;

	-- Same hcnt+1 read phase as the ULA framegrabber and layer 2.
	hcnt_p1 <= std_logic_vector(unsigned(i_hcnt) + 1);
	lb_rd_addr <= (others => '0') when to_integer(unsigned(i_hcnt)) >= 639
	              else hcnt_p1(9 downto 1);
	-- Buffer for the current monitor line is vcnt(1) = (vcnt/2) mod 2; the
	-- next line's buffer is vcnt(1) xor vcnt(0), including the 524 -> 0 wrap.
	-- Select the next buffer throughout horizontal blanking so pixel 0 of
	-- each line is prefetched from the right half.
	lb_rd_addr10 <= ((i_vcnt(1) xor i_vcnt(0)) & lb_rd_addr)
	                when to_integer(unsigned(i_hcnt)) >= 639
	                else (i_vcnt(1) & lb_rd_addr);
	tm_q <= lb_q;

	o_level <= ctrl_v1(4 downto 3);

	-- Final tile pixel: gate to the 320x240 picture and expand RRRGGGBB.
	process (i_hcnt, i_vcnt, i_blank, tm_q, ctrl_v1)
		variable hx, vy		: integer;
		variable vis		: std_logic;
		variable c		: std_logic_vector(7 downto 0);
		variable r3		: std_logic_vector(2 downto 0);
		variable g3		: std_logic_vector(2 downto 0);
		variable b3		: std_logic_vector(2 downto 0);
	begin
		hx := to_integer(unsigned(i_hcnt)) / 2;
		vy := to_integer(unsigned(i_vcnt)) / 2;
		vis := tm_q(8) and ctrl_v1(0);

		if hx >= W or vy >= H then
			vis := '0';
		end if;
		if i_blank = '1' then
			vis := '0';
		end if;

		o_visible <= vis;
		if vis = '1' then
			c  := tm_q(7 downto 0);
			r3 := c(7 downto 5);
			g3 := c(4 downto 2);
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
