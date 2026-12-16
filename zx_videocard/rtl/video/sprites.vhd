library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- Sprite layer for the DivGMX ZX videocard.
--
-- 64 sprites, 16x16 pixels, 4 bits per pixel (16 colours), patterns stored
-- in internal BRAM: 128 bytes per sprite (two pixels per byte), 8 KB total.
-- Pixels are indices into a 256-entry global palette; the layer keeps a
-- 16-entry window selected by PAL_OFF (bits 3:0 of port 0x2A5B).
--
-- Register map.  The low byte of every port is 0x5B and the address bits
-- 15..12 are 0x2, so the ports are 0x205B..0x2F5B:
--
--   0x205B  CTRL      bit0    sprite layer enable
--                     bit1    transparent colour enable (off by default)
--                     bits4:3 layer priority level 0..3
--   0x215B  INDEX     selected sprite 0..63
--   0x225B  X_LO      sprite X, low 8 bits
--   0x235B  Y_LO      sprite Y, low 8 bits
--   0x245B  ATTR      bit0    X bit 8
--                     bit1    Y bit 8
--                     bit2    visible
--                     bit3    mirror horizontally
--                     bit4    mirror vertically
--                     bit5    rotate 90 degrees clockwise
--                     bits7:6 scale (00 = 1x, 01 = 2x, 10 = 4x, 11 = 8x)
--   0x255B  PAT_DATA  pattern byte for the current offset; the offset
--                     auto-increments after every write (0..127)
--   0x265B  PAT_OFF   pattern byte offset 0..127 (direct selection)
--   0x275B  TRANS_COL transparent colour index 0..15, default 0
--   0x285B  PAL_INDEX global palette index 0..255 (handled by the top level)
--   0x295B  PAL_DATA  palette byte RRRGGGBB, auto-increments PAL_INDEX
--   0x2A5B  PAL_OFF   palette window for this layer: bits3:0 select which
--                     group of 16 palette entries the 4-bit pixels use

-- Pattern byte bit layout: bits 7:4 = left pixel (even column),
-- bits 3:0 = right pixel (odd column).
--
-- Sprite 0 is drawn on top of sprite 1, and so on, the same rule as the
-- other layers (lower index = higher).
--
-- Coordinates are 9 bits (0..511) and wrap around the visible window, i.e.
-- modulo 256x192 in 256x192 mode and modulo 320x240 in 320x240 mode.  A
-- sprite at X = 510 therefore leaves only its tail from X = 0.
--
-- The layer is rendered one scanline ahead into a ping-pong line buffer,
-- exactly like layer 2, so both layers stay pixel aligned.  All row maths is
-- 9-bit unsigned and pipelined over several clocks (one operation per
-- clock); the pattern address then advances by +1/-1 (or +16/-16 when
-- rotated) inside the pixel loop, so the 112.5 MHz path stays short.
entity sprites is
port (
	clk_bus		: in std_logic;
	clk_vga		: in std_logic;
	i_reset_n	: in std_logic;

	-- Control-port write, already synchronized to clk_bus by the top level.
	i_io_wr		: in std_logic;
	i_io_addr	: in std_logic_vector(15 downto 0);
	i_io_data	: in std_logic_vector(7 downto 0);

	-- Layer 2 MODE register (0x135B), shared so both layers agree on the
	-- screen geometry.
	i_mode		: in std_logic_vector(7 downto 0);

	-- Global palette broadcast: a free-running 256-entry sweep produced by
	-- the top level.  Each layer latches the entries of its own 16-entry
	-- window, so the palette RAM is shared and needs no second read port.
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

architecture rtl of sprites is
	constant N_SPR		: integer := 64;

	-- 256x192 mode: same picture area as the ULA.
	constant SCREEN_X0	: integer := 32;
	constant SCREEN_Y0	: integer := 24;
	constant SCREEN_W	: integer := 256;
	constant SCREEN_H	: integer := 192;

	-- 320x240 mode: full output.
	constant W_320		: integer := 320;
	constant H_320		: integer := 240;

	-- Control registers (clk_bus).
	signal ctrl		: std_logic_vector(7 downto 0) := (others => '0');
	signal spr_idx		: unsigned(5 downto 0) := (others => '0');
	signal pat_off		: unsigned(6 downto 0) := (others => '0');
	signal trans_col	: std_logic_vector(3 downto 0) := (others => '0');
	signal pal_off		: std_logic_vector(3 downto 0) := (others => '0');

	-- 16-entry palette window, refreshed by the global palette sweep.
	type pal16_t is array (0 to 15) of std_logic_vector(7 downto 0);
	signal pal16		: pal16_t := (others => (others => '0'));

	function pal16_get(p : pal16_t; i : std_logic_vector(3 downto 0))
		return std_logic_vector is
	begin
		return p(to_integer(unsigned(i)));
	end function;

	-- Per-sprite attributes.
	type u9_arr_t is array (0 to N_SPR - 1) of unsigned(8 downto 0);
	type u2_arr_t is array (0 to N_SPR - 1) of unsigned(1 downto 0);
	type sl_arr_t is array (0 to N_SPR - 1) of std_logic;
	signal sp_x		: u9_arr_t := (others => (others => '0'));
	signal sp_y		: u9_arr_t := (others => (others => '0'));
	signal sp_vis		: sl_arr_t := (others => '0');
	signal sp_hflip		: sl_arr_t := (others => '0');
	signal sp_vflip		: sl_arr_t := (others => '0');
	signal sp_rot		: sl_arr_t := (others => '0');
	signal sp_scale		: u2_arr_t := (others => (others => '0'));

	-- Active sprite table, read by the line fill.  The sp_* registers above
	-- are the write side: CPU writes change them at any time, and they are
	-- copied to the active table on the monitor vertical blank after a write
	-- to the commit port (#2B5B).  All sprites change within one frame.
	signal act_x		: u9_arr_t := (others => (others => '0'));
	signal act_y		: u9_arr_t := (others => (others => '0'));
	signal act_vis		: sl_arr_t := (others => '0');
	signal act_hflip	: sl_arr_t := (others => '0');
	signal act_vflip	: sl_arr_t := (others => '0');
	signal act_rot		: sl_arr_t := (others => '0');
	signal act_scale	: u2_arr_t := (others => (others => '0'));
	signal commit_pend	: std_logic := '0';
	signal vblank_v		: std_logic := '0';
	signal vb_s0		: std_logic := '0';
	signal vb_s1		: std_logic := '0';
	signal vb_s2		: std_logic := '0';

	-- Pattern memory: N_SPR * 128 bytes (16x16 at 4 bits per pixel), two
	-- pixels per byte, written and read on clk_bus.
	type pat_t is array (0 to N_SPR * 128 - 1) of std_logic_vector(7 downto 0);
	signal pat_ram		: pat_t := (others => (others => '0'));
	signal pat_wr_addr	: unsigned(12 downto 0) := (others => '0');
	signal pat_wr_data	: std_logic_vector(7 downto 0) := (others => '0');
	signal pat_wr_en	: std_logic := '0';
	signal pat_rd_addr	: unsigned(12 downto 0) := (others => '0');
	signal pat_q		: std_logic_vector(7 downto 0) := (others => '0');

	-- Ping-pong line buffers, same 9-bit format as layer 2.  Both halves share
	-- one 1024x9 RAM (address bit 9 selects the buffer).
	signal lb0_wren		: std_logic := '0';
	signal lb1_wren		: std_logic := '0';
	signal lb_wren		: std_logic := '0';
	signal lb_wr_addr	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_wr_data	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr10	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_q		: std_logic_vector(8 downto 0);
	signal hcnt_p1		: std_logic_vector(9 downto 0) := (others => '0');
	signal spr_q		: std_logic_vector(8 downto 0) := (others => '0');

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

	-- Control register synchronized to clk_vga for the mixer.
	signal ctrl_v0		: std_logic_vector(7 downto 0) := (others => '0');
	signal ctrl_v1		: std_logic_vector(7 downto 0) := (others => '0');
	signal mode_v0		: std_logic_vector(7 downto 0) := (others => '0');
	signal mode_v1		: std_logic_vector(7 downto 0) := (others => '0');

	-- Line fill engine (clk_bus).
	type fst_t is (
		ST_IDLE, ST_CLEAR,
		ST_SETUP, ST_MOD1, ST_MOD2, ST_DY1, ST_DY2, ST_CHK, ST_CHK2,
		ST_ADDR2, ST_PIX, ST_WRITE, ST_WRITEB, ST_NEXT);
	signal fst		: fst_t := ST_IDLE;

	-- Row geometry, latched when a row starts.
	signal f_row		: unsigned(7 downto 0) := (others => '0');
	signal f_roww		: unsigned(8 downto 0) := (others => '0');
	signal f_buf		: std_logic := '0';
	signal f_w		: unsigned(8 downto 0) := to_unsigned(W_320, 9);
	signal f_h		: unsigned(8 downto 0) := to_unsigned(H_320, 9);
	signal f_x0		: unsigned(8 downto 0) := (others => '0');
	signal f_tcol		: std_logic_vector(3 downto 0) := (others => '0');
	signal f_ten		: std_logic := '0';
	signal f_en		: std_logic := '0';
	signal f_clear_x	: unsigned(8 downto 0) := (others => '0');

	-- Current sprite.
	signal f_spr		: unsigned(5 downto 0) := (others => '0');
	signal f_x		: unsigned(8 downto 0) := (others => '0');
	signal f_y		: unsigned(8 downto 0) := (others => '0');
	signal f_xm1		: unsigned(8 downto 0) := (others => '0');
	signal f_xm		: unsigned(8 downto 0) := (others => '0');
	signal f_ym1		: unsigned(8 downto 0) := (others => '0');
	signal f_ym		: unsigned(8 downto 0) := (others => '0');
	signal f_vis		: std_logic := '0';
	signal f_hflip		: std_logic := '0';
	signal f_vflip		: std_logic := '0';
	signal f_rot		: std_logic := '0';
	signal f_scale		: unsigned(1 downto 0) := (others => '0');

	-- Row / pattern geometry.
	signal f_dy		: unsigned(8 downto 0) := (others => '0');
	signal f_neg		: std_logic := '0';
	signal f_srow		: unsigned(4 downto 0) := (others => '0');
	signal f_srow8		: unsigned(7 downto 0) := (others => '0');
	signal f_sprbase	: unsigned(12 downto 0) := (others => '0');
	signal f_addr		: unsigned(12 downto 0) := (others => '0');
	signal f_size		: unsigned(7 downto 0) := (others => '0');
	signal f_px		: unsigned(7 downto 0) := (others => '0');
	signal f_sx		: unsigned(8 downto 0) := (others => '0');
	-- One-entry pixel pipeline: the palette lookup is registered before the
	-- line-buffer write so that the pattern RAM access, the nibble select and
	-- the 16-entry palette mux are not all on the 112.5 MHz write path.
	signal f_last		: std_logic := '0';
	signal pix_r		: std_logic_vector(7 downto 0) := (others => '0');
	signal pix_te		: std_logic := '0';
	signal waddr_r		: std_logic_vector(9 downto 0) := (others => '0');
begin

	-- Monitor vertical blank pulse (clk_vga), same point as the ULA snapshot.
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

	-- Commit: arm on a write to #2B5B, copy sp_* -> act_* on the first
	-- synchronized vertical blank after that.  The copy is one clock, so a
	-- row never sees a mix of old and new positions.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			vb_s0 <= vblank_v;
			vb_s1 <= vb_s0;
			vb_s2 <= vb_s1;
			if i_reset_n = '0' then
				commit_pend <= '0';
				act_x	  <= (others => (others => '0'));
				act_y	  <= (others => (others => '0'));
				act_vis	  <= (others => '0');
				act_hflip <= (others => '0');
				act_vflip <= (others => '0');
				act_rot	  <= (others => '0');
				act_scale <= (others => (others => '0'));
			else
				if commit_pend = '1' and vb_s1 = '1' and vb_s2 = '0' then
					act_x	  <= sp_x;
					act_y	  <= sp_y;
					act_vis	  <= sp_vis;
					act_hflip <= sp_hflip;
					act_vflip <= sp_vflip;
					act_rot	  <= sp_rot;
					act_scale <= sp_scale;
					commit_pend <= '0';
				end if;
				if i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
				   i_io_addr(15 downto 12) = x"2" and i_io_addr(11 downto 8) = x"B" then
					commit_pend <= '1';
				end if;
			end if;
		end if;
	end process;

	-- Control-port registers (clk_bus).  i_reset_n is the synchronous
	-- active-low reset taken from the buffered ZX reset line.
	process (clk_bus)
		variable idxv	: integer;
	begin
		if rising_edge(clk_bus) then
			pat_wr_en <= '0';
			if i_reset_n = '0' then
				ctrl	  <= (others => '0');
				spr_idx	  <= (others => '0');
				pat_off	  <= (others => '0');
				trans_col <= (others => '0');
				pal_off	  <= (others => '0');
				sp_x	  <= (others => (others => '0'));
				sp_y	  <= (others => (others => '0'));
				sp_vis	  <= (others => '0');
				sp_hflip  <= (others => '0');
				sp_vflip  <= (others => '0');
				sp_rot	  <= (others => '0');
				sp_scale  <= (others => (others => '0'));
			elsif i_io_wr = '1' and i_io_addr(7 downto 0) = x"5B" and
			      i_io_addr(15 downto 12) = x"2" then
				case i_io_addr(11 downto 8) is
					when x"0" =>
						ctrl <= i_io_data;
					when x"1" =>
						spr_idx <= unsigned(i_io_data(5 downto 0));
					when x"2" =>
						idxv := to_integer(spr_idx);
						if idxv < N_SPR then
							sp_x(idxv)(7 downto 0) <= unsigned(i_io_data);
						end if;
					when x"3" =>
						idxv := to_integer(spr_idx);
						if idxv < N_SPR then
							sp_y(idxv)(7 downto 0) <= unsigned(i_io_data);
						end if;
					when x"4" =>
						idxv := to_integer(spr_idx);
						if idxv < N_SPR then
							sp_x(idxv)(8)	 <= i_io_data(0);
							sp_y(idxv)(8)	 <= i_io_data(1);
							sp_vis(idxv)	 <= i_io_data(2);
							sp_hflip(idxv)	 <= i_io_data(3);
							sp_vflip(idxv)	 <= i_io_data(4);
							sp_rot(idxv)	 <= i_io_data(5);
							sp_scale(idxv)	 <= unsigned(i_io_data(7 downto 6));
						end if;
					when x"5" =>
						idxv := to_integer(spr_idx);
						if idxv < N_SPR then
							-- Write the byte at the current pattern
							-- offset, then auto-increment it.
							pat_wr_addr <= to_unsigned(idxv, 6) & pat_off;
							pat_wr_data <= i_io_data;
							pat_wr_en   <= '1';
							pat_off    <= pat_off + 1;
						end if;
					when x"6" =>
						pat_off <= unsigned(i_io_data(6 downto 0));
					when x"7" =>
						trans_col <= i_io_data(3 downto 0);
					when x"A" =>
						pal_off <= i_io_data(3 downto 0);
					when others =>
						null;
				end case;
			end if;
		end if;
	end process;

	-- Pattern memory: separate write and read addresses on the same clock,
	-- inferred as a simple dual-port block RAM.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if pat_wr_en = '1' then
				pat_ram(to_integer(pat_wr_addr)) <= pat_wr_data;
			end if;
			pat_q <= pat_ram(to_integer(pat_rd_addr));
		end if;
	end process;

	-- Palette window.  The top level sweeps all 256 palette entries in a
	-- free-running loop, so this layer simply latches the ones inside its
	-- own 16-entry window; a PAL_OFF change becomes visible within one sweep
	-- (~2.3 us), and no second read port is needed on the palette RAM.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_pal_idx(7 downto 4) = pal_off then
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

	-- Track the source row currently shown on the monitor, the same way as
	-- the ULA framegrabber and layer 2 so the three layers stay aligned.
	process (clk_vga)
		variable vy : integer;
	begin
		if rising_edge(clk_vga) then
			vy := to_integer(unsigned(i_vcnt)) / 2;
			-- Row 0 is filled from the vblank pulse below, after the commit
			-- at vcnt 480, so the top line uses the same active sprites and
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
			ctrl_v0 <= ctrl;
			ctrl_v1 <= ctrl_v0;
			mode_v0 <= i_mode;
			mode_v1 <= mode_v0;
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

	-- Scanline renderer.  Sprites are visited from the highest index down to
	-- zero so the lowest index ends up on top.
	process (clk_bus)
		variable srv	: unsigned(4 downto 0);
		variable sxv	: unsigned(8 downto 0);
		variable nav	: unsigned(12 downto 0);
		variable adv	: std_logic;
		variable stepv	: std_logic;
		variable colv	: unsigned(3 downto 0);
		variable nibv	: std_logic;
		variable pixv	: std_logic_vector(3 downto 0);
		variable xstart_v : integer range -512 to 511;
		variable xcol_v	: integer range -256 to 382;
	begin
		if rising_edge(clk_bus) then
			lb0_wren <= '0';
			lb1_wren <= '0';

			if i_reset_n = '0' then
				fst	  <= ST_IDLE;
				row_ready <= '0';
			else
				if row_pulse = '1' then
					row_ready <= '1';
				end if;

				case fst is
					when ST_IDLE =>
						if row_ready = '1' then
							row_ready <= '0';
							f_row  <= unsigned(fill_row_lat);
							f_buf  <= fill_buf_lat;
							f_ten  <= ctrl(1);
							f_tcol <= trans_col;
							f_en   <= ctrl(0);
							if i_mode(2 downto 0) = "001" then
								f_w  <= to_unsigned(W_320, 9);
								f_h  <= to_unsigned(H_320, 9);
								f_x0 <= to_unsigned(0, 9);
								f_roww <= resize(unsigned(fill_row_lat), 9);
							else
								f_w  <= to_unsigned(SCREEN_W, 9);
								f_h  <= to_unsigned(SCREEN_H, 9);
								f_x0 <= to_unsigned(SCREEN_X0, 9);
								-- Sprite Y is relative to the 256x192
								-- window, which starts at output row 24.
								f_roww <= resize(unsigned(fill_row_lat), 9) -
								          to_unsigned(SCREEN_Y0, 9);
							end if;
							f_clear_x <= (others => '0');
							f_spr	  <= to_unsigned(N_SPR - 1, 6);
							fst	  <= ST_CLEAR;
						end if;

					when ST_CLEAR =>
						lb_wr_addr <= f_buf & std_logic_vector(f_clear_x);
						lb_wr_data <= '0' & x"00";
						if f_buf = '0' then
							lb0_wren <= '1';
						else
							lb1_wren <= '1';
						end if;
						if f_clear_x = to_unsigned(319, 9) then
							fst <= ST_SETUP;
						else
							f_clear_x <= f_clear_x + 1;
						end if;

					when ST_SETUP =>
						f_x	  <= act_x(to_integer(f_spr));
						f_y	  <= act_y(to_integer(f_spr));
						f_vis	  <= act_vis(to_integer(f_spr));
						f_hflip	  <= act_hflip(to_integer(f_spr));
						f_vflip	  <= act_vflip(to_integer(f_spr));
						f_rot	  <= act_rot(to_integer(f_spr));
						f_scale	  <= act_scale(to_integer(f_spr));
						f_sprbase <= f_spr & "0000000";

						fst	  <= ST_MOD1;

					-- X is a signed coordinate: 0..f_w-1 is on the window, values
					-- from f_w up to 511 mean -512..-1 (in 320x240 mode
					-- 320..511 = -192..-1), so a sprite at 492..508 starts left
					-- of the window and is clipped, showing its right-hand
					-- columns at the left edge.  The sign threshold must be the
					-- window width, not bit 8, otherwise 256..319 would be
					-- mistaken for negative coordinates in 320x240 mode.
					when ST_MOD1 =>
						f_xm <= f_x;
						fst <= ST_MOD2;

					when ST_MOD2 =>
						if f_y >= f_h then
							f_ym1 <= f_y - f_h;
						else
							f_ym1 <= f_y;
						end if;
						fst <= ST_DY1;

					when ST_DY1 =>
						if f_ym1 >= f_h then
							f_ym <= f_ym1 - f_h;
						else
							f_ym <= f_ym1;
						end if;
						fst <= ST_DY2;

					when ST_DY2 =>
						f_dy  <= f_roww - f_ym;
						if f_roww < f_ym then
							f_neg <= '1';
						else
							f_neg <= '0';
						end if;
						fst   <= ST_CHK;

					when ST_CHK =>
						-- wrap negative (row - sprite Y) by one screen
						-- height; the adjusted value is tested in ST_CHK2.
						if f_neg = '1' then
							f_dy <= f_dy + f_h;
						end if;
						fst <= ST_CHK2;

					when ST_CHK2 =>
						if f_en = '0' or f_vis = '0' then
							fst <= ST_NEXT;
						else
							-- size and source row for this sprite
							case f_scale is
								when "00" =>
									f_size <= to_unsigned(16, 8);
									srv := f_dy(4 downto 0);
								when "01" =>
									f_size <= to_unsigned(32, 8);
									srv := f_dy(5 downto 1);
								when "10" =>
									f_size <= to_unsigned(64, 8);
									srv := f_dy(6 downto 2);
								when others =>
									f_size <= to_unsigned(128, 8);
									srv := f_dy(7 downto 3);
							end case;
							-- dy must be inside the scaled sprite
							case f_scale is
								when "00" =>
									if f_dy < to_unsigned(16, 9) then
										fst <= ST_ADDR2;
									else
										fst <= ST_NEXT;
									end if;
								when "01" =>
									if f_dy < to_unsigned(32, 9) then
										fst <= ST_ADDR2;
									else
										fst <= ST_NEXT;
									end if;
								when "10" =>
									if f_dy < to_unsigned(64, 9) then
										fst <= ST_ADDR2;
									else
										fst <= ST_NEXT;
									end if;
								when others =>
									if f_dy < to_unsigned(128, 9) then
										fst <= ST_ADDR2;
									else
										fst <= ST_NEXT;
									end if;
							end case;
							if f_vflip = '1' then
								srv := to_unsigned(15, 5) - srv;
							end if;
							f_srow <= srv;
							f_srow8 <= resize(srv, 8) sll 3;
						end if;

					when ST_ADDR2 =>
						-- First pixel address.  Issue it to the pattern RAM
						-- now; the registered read data is ready in
						-- ST_WRITE after the ST_PIX wait cycle.
						if f_rot = '1' then
							if f_hflip = '1' then
								nav := f_sprbase + resize(shift_right(f_srow, 1), 13);
							else
								nav := f_sprbase + to_unsigned(120, 13) +
								       resize(shift_right(f_srow, 1), 13);
							end if;
						else
							if f_hflip = '1' then
								nav := f_sprbase + resize(f_srow8, 13) + 7;
							else
								nav := f_sprbase + resize(f_srow8, 13);
							end if;
						end if;
						f_addr <= nav;
						pat_rd_addr <= nav;
						f_px <= (others => '0');
						f_sx <= f_xm;
						fst  <= ST_PIX;

					when ST_PIX =>
						pat_rd_addr <= f_addr;
						fst <= ST_WRITE;

					when ST_WRITE =>
						-- Source column inside the sprite for this output
						-- pixel, after scaling and horizontal mirroring.
						case f_scale is
							when "00" => colv := f_px(3 downto 0);
							when "01" => colv := f_px(4 downto 1);
							when "10" => colv := f_px(5 downto 2);
							when others => colv := f_px(6 downto 3);
						end case;
						if f_hflip = '1' then
							colv := to_unsigned(15, 4) - colv;
						end if;
						-- With rotation the source column is the sprite row,
						-- so the nibble is constant for the whole scanline.
						if f_rot = '1' then
							nibv := f_srow(0);
						else
							nibv := colv(0);
						end if;
						if nibv = '1' then
							pixv := pat_q(3 downto 0);
						else
							pixv := pat_q(7 downto 4);
						end if;

						-- Put the current pixel on the line-buffer write
						-- port; the transparency comparator only gates
						-- the write enable, not the address path.
						-- The palette result and the address are registered
						-- here and written in ST_WRITEB, which keeps the
						-- pattern RAM access out of the line-buffer path.
						pix_r <= pal16_get(pal16, pixv);
						if f_ten = '0' or pixv /= f_tcol then
							pix_te <= '1';
						else
							pix_te <= '0';
						end if;
						-- Clip at both window edges: the signed start column
						-- plus the pixel index gives the screen column; pixels
						-- outside 0..f_w-1 are not written.  X = 318 shows the
						-- first two columns of the sprite, X = 508..511 (-4..-1)
						-- shows the right-hand columns at the left edge.
						xstart_v := to_integer(f_xm);
						if xstart_v >= to_integer(f_w) then
							xstart_v := xstart_v - 512;
						end if;
						xcol_v := xstart_v + to_integer(f_px);
						if xcol_v >= 0 and xcol_v < to_integer(f_w) then
							waddr_r <= f_buf &
								std_logic_vector(to_unsigned(to_integer(f_x0) + xcol_v, 9));
						else
							pix_te <= '0';
						end if;

						if f_px = f_size - 1 then
							f_last <= '1';
						else
							f_last <= '0';
							f_px <= f_px + 1;

							-- Advance the source column when the
							-- scale multiplier finishes the group.
							case f_scale is
								when "00" => adv := '1';
								when "01" => adv := f_px(0);
								when "10" => adv := f_px(1) and f_px(0);
								when others => adv := f_px(2) and f_px(1) and f_px(0);
							end case;
							-- Two pixels share a pattern byte, so the byte
							-- only moves after the second pixel of a pair.
							if f_rot = '1' then
								stepv := adv;
							else
								stepv := adv and (colv(0) xor f_hflip);
							end if;
							nav := f_addr;
							if stepv = '1' then
								if f_rot = '1' then
									if f_hflip = '1' then
										nav := f_addr + 8;
									else
										nav := f_addr - 8;
									end if;
								else
									if f_hflip = '1' then
										nav := f_addr - 1;
									else
										nav := f_addr + 1;
									end if;
								end if;
								f_addr <= nav;
							end if;
							pat_rd_addr <= nav;

							sxv := f_sx + 1;
							if sxv >= f_w then
								sxv := sxv - f_w;
							end if;
							f_sx <= sxv;
						end if;
						-- ST_PIX gives the registered pattern RAM
						-- one clock to deliver f_addr, so a pixel
						-- takes three bus clocks.
						fst  <= ST_WRITEB;

					when ST_WRITEB =>
						lb_wr_addr <= waddr_r;
						lb_wr_data <= '1' & pix_r;
						if pix_te = '1' then
							if waddr_r(9) = '0' then
								lb0_wren <= '1';
							else
								lb1_wren <= '1';
							end if;
						end if;
						if f_last = '1' then
							fst <= ST_NEXT;
						else
							fst <= ST_PIX;
						end if;

					when ST_NEXT =>
						if f_spr = 0 then
							fst <= ST_IDLE;
						else
							f_spr <= f_spr - 1;
							fst   <= ST_SETUP;
						end if;
				end case;
			end if;
		end if;
	end process;

	-- The line buffers are registered; use the same hcnt+1 read phase as the
	-- ULA framegrabber and layer 2 so all pixels are presented together.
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
	spr_q <= lb_q;

	o_level <= ctrl_v1(4 downto 3);

	-- Final sprite pixel: gate to the active mode window and expand
	-- RRRGGGBB to 8-8-8.
	process (i_hcnt, i_vcnt, i_blank, spr_q, ctrl_v1, mode_v1)
		variable hx, vy		: integer;
		variable vis		: std_logic;
		variable c		: std_logic_vector(7 downto 0);
		variable r3		: std_logic_vector(2 downto 0);
		variable g3		: std_logic_vector(2 downto 0);
		variable b3		: std_logic_vector(2 downto 0);
	begin
		hx := to_integer(unsigned(i_hcnt)) / 2;
		vy := to_integer(unsigned(i_vcnt)) / 2;
		vis := spr_q(8) and ctrl_v1(0);

		if mode_v1(2 downto 0) = "001" then
			if hx >= W_320 or vy >= H_320 then
				vis := '0';
			end if;
		else
			if hx < SCREEN_X0 or hx >= SCREEN_X0 + SCREEN_W or
			   vy < SCREEN_Y0 or vy >= SCREEN_Y0 + SCREEN_H then
				vis := '0';
			end if;
		end if;

		if i_blank = '1' then
			vis := '0';
		end if;

		o_visible <= vis;
		if vis = '1' then
			c  := spr_q(7 downto 0);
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
