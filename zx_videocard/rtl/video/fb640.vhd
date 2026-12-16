library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- 640x480 framegrabber reading the live ZX screen mirror.
--
-- The live ZX screen mirror (8 KB bitmap + 8 KB attributes per bank) is
-- written by the bus capture.  The line-fill engine reads this mirror
-- directly on vram port B, one monitor row ahead of the beam, exactly like a
-- real ULA.  There is no snapshot bank: the 7 M9K blocks it used are spent on
-- the sprite pattern memory instead.  A byte written by the CPU during the
-- ~1 us a source row is read shows up on that row (or on the second monitor
-- line showing the same source row), which is the same tearing a real
-- Spectrum produces.  SDRAM is not used.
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
	i_page		: in std_logic; -- #7FFD D3: 0 = first screen, 1 = second screen

	-- ULA layer modes, scroll and crop (clk_bus), see #015B..#0B5B.
	i_ula_mode	: in std_logic_vector(7 downto 0); -- b1:0 mode, b5 transpar. enable, b7:4 palette window
	i_sx		: in std_logic_vector(8 downto 0);
	i_sy		: in std_logic_vector(7 downto 0);
	i_cl		: in std_logic_vector(8 downto 0);
	i_cr		: in std_logic_vector(8 downto 0);
	i_ct		: in std_logic_vector(7 downto 0);
	i_cb		: in std_logic_vector(7 downto 0);
	i_trans_col	: in std_logic_vector(7 downto 0); -- #0B5B key colour

	-- Global palette broadcast (clk_bus), used by the 4-bit mode.
	i_pal_idx	: in std_logic_vector(7 downto 0);
	i_pal_data	: in std_logic_vector(7 downto 0);

	-- Monitor side (clk_vga)
	i_hcnt		: in std_logic_vector(9 downto 0);
	i_vcnt		: in std_logic_vector(9 downto 0);
	i_blank		: in std_logic;
	i_flash		: in std_logic;

	-- RGB output
	o_r		: out std_logic_vector(7 downto 0);
	o_g		: out std_logic_vector(7 downto 0);
	o_b		: out std_logic_vector(7 downto 0);
	o_visible	: out std_logic;	-- per-pixel visibility (transparent key)

	-- Debug (names kept for compatibility with the top-level overlay)
	o_snap_active	: out std_logic;	-- unused (always 0)
	o_display_buf	: out std_logic;	-- unused (always 0)
	o_line_ticks	: out std_logic_vector(15 downto 0);
	o_int_seen	: out std_logic;
	o_init_done	: out std_logic);
end entity;

architecture rtl of fb640 is
	constant SCREEN_X0	: integer := 32;
	constant SCREEN_Y0	: integer := 24;
	constant SCREEN_W	: integer := 256;
	constant SCREEN_H	: integer := 192;
	constant SCREEN_BYTES	: integer := 6912; -- 6144 bitmap + 768 attributes

	-- Both VRAMs hold two 6912-byte banks back to back.  The top 1280 words
	-- of each 8192-word bank are never written (the capture window stops at
	-- 6912 bytes), so a 13824-word RAM stores exactly the same data as the
	-- original 16384-word one and needs 12 M9K blocks instead of 16.
	function bank_addr(bank : std_logic; off : std_logic_vector(12 downto 0))
		return std_logic_vector is
		variable a : unsigned(13 downto 0);
	begin
		a := resize(unsigned(off), 14);
		if bank = '1' then
			a := a + to_unsigned(SCREEN_BYTES, 14);
		end if;
		return std_logic_vector(a);
	end function;

	function bank_off(bank : std_logic; off : integer) return std_logic_vector is
		variable a : integer;
	begin
		a := off;
		if bank = '1' then
			a := a + SCREEN_BYTES;
		end if;
		return std_logic_vector(to_unsigned(a, 14));
	end function;

	signal border_color	: std_logic_vector(7 downto 0) := (others => '0');

	-- Live ZX screen mirror
	signal live_ra		: std_logic_vector(13 downto 0) := (others => '0');
	signal live_rd		: std_logic_vector(7 downto 0);

	-- Interrupt/flash/debug (clk_bus domain)
	signal flash_s0		: std_logic := '0';
	signal flash_s1		: std_logic := '0';
	signal int_seen		: std_logic := '0';
	signal line_ticks	: unsigned(15 downto 0) := (others => '0');

	-- Output row tracking (clk_vga domain)
	signal src_y_v		: integer range 0 to 262 := 0;
	signal cur_lb_v		: std_logic := '0';
	signal row_tgl_v	: std_logic := '0';
	signal fill_row_v	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_buf_v	: std_logic := '0';
	signal border_v0	: std_logic_vector(7 downto 0) := (others => '0');
	signal border_v1	: std_logic_vector(7 downto 0) := (others => '0');

	-- Row information crossing clk_vga -> clk_bus.
	-- Only the toggle crosses asynchronously; the row data is stable long
	-- before the toggle edge is seen on the other side, so the multi-bit row
	-- number is never sampled while it changes. Sampling it directly through
	-- two flops could mix old and new bits (e.g. 127 -> 128 losing the top
	-- bit), which showed a band from the first third of the screen below the
	-- middle.
	signal row_tgl_s0	: std_logic := '0';
	signal row_tgl_s1	: std_logic := '0';
	signal row_tgl_s2	: std_logic := '0';
	signal row_pulse	: std_logic := '0';
	signal fill_row_lat	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_buf_lat	: std_logic := '0';

	-- Live VRAM -> line buffer fill FSM (clk_bus)
	-- One output pixel at a time: source address, wait, sample, emit.
	type fill_state_t is (
		ST_FILL_IDLE, ST_FILL_SETUP, ST_FILL_ADR, ST_FILL_W1, ST_FILL_D1,
		ST_FILL_W2, ST_FILL_D2, ST_FILL_EMIT, ST_FILL_LBW);
	signal fill_state	: fill_state_t := ST_FILL_IDLE;
	signal fill_active	: std_logic := '0';
	signal fill_x		: integer range 0 to 255 := 0;   -- window column
	signal fill_buf		: std_logic := '0';
	-- Window row (0..191) for the source row currently being filled.
	signal fill_zx_row	: integer range 0 to 191 := 0;
	signal fill_vis		: std_logic := '0';
	signal fill_hi		: std_logic := '0';               -- 4-bit: left pixel
	signal f_sxv		: unsigned(7 downto 0) := (others => '0');
	signal f_syv		: unsigned(7 downto 0) := (others => '0');
	signal src_bit		: integer range 0 to 7 := 7;
	signal cur_bitmap	: std_logic_vector(7 downto 0) := (others => '0');
	signal cur_attr		: std_logic_vector(7 downto 0) := (others => '0');
	signal cur_att_addr	: integer range 0 to 8191 := 0;

	-- 16-entry palette window for the 4-bit mode (latched from the broadcast).
	type pal16_t is array (0 to 15) of std_logic_vector(7 downto 0);
	signal pal16		: pal16_t := (others => (others => '0'));

	-- Line RAM (two 512-entry halves share one 1024x9 block; address bit 9
	-- selects the ping-pong buffer).  Bit 8 is the per-pixel visibility:
	-- 0 = transparent key colour, so lower layers show through.
	signal lb_wren		: std_logic := '0';
	signal lb_wr_addr	: std_logic_vector(9 downto 0) := (others => '0');
	signal lb_rd_addr	: std_logic_vector(8 downto 0) := (others => '0');
	signal lb_rd_addr10	: std_logic_vector(9 downto 0) := (others => '0');
	signal fill_data	: std_logic_vector(7 downto 0) := (others => '0');
	signal fill_border	: std_logic := '1';	-- pixel is border, never keyed
	signal lb_wr_data	: std_logic_vector(8 downto 0) := (others => '0');
	signal trans_key	: std_logic_vector(7 downto 0);
	signal lb_q		: std_logic_vector(8 downto 0);
	signal hcnt_p1		: std_logic_vector(9 downto 0);
	signal px		: std_logic_vector(8 downto 0);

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

	-- RRRGGGBB palette entry -> packed R2 G2 B2 line-buffer byte.
	function pal_pack(p : std_logic_vector(7 downto 0)) return std_logic_vector is
	begin
		return p(7 downto 6) & p(4 downto 3) & p(1 downto 0) & "00";
	end function;
begin

	-- Live screen buffer: port A written by the ZX bus, port B read by the
	-- line-fill engine. Both ports run on clk_bus.
	U_MIRROR: entity work.vram
	port map (
		address_a	=> bank_addr(i_wr_addr(13), i_wr_addr(12 downto 0)),
		address_b	=> live_ra,
		clock_a		=> clk_bus,
		clock_b		=> clk_bus,
		data_a		=> i_wr_data,
		data_b		=> (others => '0'),
		wren_a		=> i_wr_stb,
		wren_b		=> '0',
		q_a		=> open,
		q_b		=> live_rd);

	U_LB: entity work.line_ram
	generic map (DATA_WIDTH => 9, ADDR_WIDTH => 10)
	port map (
		clock_a		=> clk_bus, address_a => lb_wr_addr,
		data_a		=> lb_wr_data, wren_a => lb_wren,
		clock_b		=> clk_vga, address_b => lb_rd_addr10, q_b => lb_q);

	-- Transparent key in line-buffer layout.  pal_pack only rewires bits, so
	-- this costs no logic and keeps the key comparison off the fill path.
	trans_key <= pal_pack(i_trans_col);

	-- Palette window for the 4-bit mode: entries 16*win .. 16*win+15.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			if i_pal_idx(7 downto 4) = i_ula_mode(7 downto 4) then
				pal16(to_integer(unsigned(i_pal_idx(3 downto 0)))) <= i_pal_data;
			end if;
		end if;
	end process;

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
			-- Only advance on active rows, like layer 2/tilemap/sprites, so
			-- cur_lb_v always equals (source row mod 2) = vcnt(1).
			if vy <= 239 and vy /= src_y_v then
				src_y_v <= vy;
				cur_lb_v <= not cur_lb_v;
				-- Data for the clk_bus side. It is only sampled after the
				-- toggle below has been synchronized, so it is stable by then.
				fill_row_v <= std_logic_vector(to_unsigned((vy + 1) mod 240, 8));
				fill_buf_v <= cur_lb_v; -- old value: the buffer just freed
				row_tgl_v <= not row_tgl_v;
			end if;
			border_v0 <= border_color;
			border_v1 <= border_v0;
		end if;
	end process;

	-- Cross the row toggle into clk_bus and latch the row data on the detected
	-- edge. fill_row_lat / fill_buf_lat are valid in the same cycle that
	-- row_pulse is high.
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

	-- Fill the line buffer that is NOT currently displayed straight from the
	-- live ZX screen mirror. For each 8-pixel character cell: read bitmap,
	-- read attribute, then emit 8 packed pixels.
	process (clk_bus)
		variable sxv, syv : integer;
	begin
		if rising_edge(clk_bus) then
			lb_wren <= '0';

			case fill_state is
				when ST_FILL_IDLE =>
					if row_pulse = '1' then
						fill_active <= '0';
						if to_integer(unsigned(fill_row_lat)) >= SCREEN_Y0 and
						   to_integer(unsigned(fill_row_lat)) < SCREEN_Y0 + SCREEN_H then
							fill_zx_row <= to_integer(unsigned(fill_row_lat)) - SCREEN_Y0;
							fill_x <= 0;
							fill_buf <= fill_buf_lat;
							fill_active <= '1';
							fill_state <= ST_FILL_SETUP;
						end if;
					end if;

				-- Window pixel fill_x: visibility plus the scrolled source
				-- column/row, registered so the next state can form the VRAM
				-- address with a short path.
				when ST_FILL_SETUP =>
					if fill_x >= to_integer(unsigned(i_cl)) and
					   fill_x <= to_integer(unsigned(i_cr)) and
					   fill_zx_row >= to_integer(unsigned(i_ct)) and
					   fill_zx_row <= to_integer(unsigned(i_cb)) then
						fill_vis <= '1';
						sxv := (fill_x + to_integer(unsigned(i_sx))) mod 256;
						syv := (fill_zx_row + to_integer(unsigned(i_sy))) mod 192;
						f_sxv <= to_unsigned(sxv, 8);
						f_syv <= to_unsigned(syv, 8);
						if i_ula_mode(1 downto 0) = "01" then
							-- 128x96, 4 bits per pixel: two pixels per
							-- byte, left pixel high.
							if (sxv / 2) mod 2 = 0 then
								fill_hi <= '1';
							else
								fill_hi <= '0';
							end if;
							src_bit <= 0;
						else
							src_bit <= 7 - (sxv mod 8);
						end if;
					else
						fill_vis <= '0';
					end if;
					fill_state <= ST_FILL_ADR;

				-- Source address for the registered window pixel.  Keeping
				-- this in its own state shortens the path to the VRAM
				-- address register (the scroll wrap and row maths are
				-- already done in ST_FILL_SETUP).
				when ST_FILL_ADR =>
					if fill_vis = '1' then
						if i_ula_mode(1 downto 0) = "01" then
							live_ra <= bank_off(i_page,
							           (to_integer(f_syv) / 2) * 64 +
							           to_integer(f_sxv) / 4);
						else
							live_ra <= bank_off(i_page,
							           bitmap_addr(to_integer(f_syv),
							                       to_integer(f_sxv) / 8));
							cur_att_addr <= attr_addr(to_integer(f_syv),
							                          to_integer(f_sxv) / 8);
						end if;
					end if;
					fill_state <= ST_FILL_W1;

				when ST_FILL_W1 =>
					-- vram port B registers the address and has an
					-- unregistered output, so q_b is valid one cycle later.
					fill_state <= ST_FILL_D1;

				when ST_FILL_D1 =>
					cur_bitmap <= live_rd;
					if fill_vis = '1' and i_ula_mode(1 downto 0) /= "01" then
						live_ra <= bank_off(i_page, cur_att_addr);
						fill_state <= ST_FILL_W2;
					else
						fill_state <= ST_FILL_EMIT;
					end if;

				when ST_FILL_W2 =>
					fill_state <= ST_FILL_D2;

				when ST_FILL_D2 =>
					cur_attr <= live_rd;
					fill_state <= ST_FILL_EMIT;

				when ST_FILL_EMIT =>
					lb_wr_addr <= fill_buf & std_logic_vector(to_unsigned(fill_x + SCREEN_X0, 9));
					if fill_vis = '0' then
						fill_data <= border_color;
						fill_border <= '1';
					elsif i_ula_mode(1 downto 0) = "01" then
						fill_border <= '0';
						if fill_hi = '1' then
							fill_data <= pal_pack(pal16(to_integer(unsigned(cur_bitmap(7 downto 4)))));
						else
							fill_data <= pal_pack(pal16(to_integer(unsigned(cur_bitmap(3 downto 0)))));
						end if;
					else
						fill_border <= '0';
						fill_data <= pixel_byte(cur_attr, cur_bitmap(src_bit), flash_s1);
					end if;
					fill_state <= ST_FILL_LBW;

				-- Write the line-buffer entry.  The transparent-key test runs
				-- on the registered colour, so it adds no depth to the fill
				-- path.  Border pixels are never keyed out.
				when ST_FILL_LBW =>
					if fill_border = '1' or i_ula_mode(5) = '0' or
					   fill_data /= trans_key then
						lb_wr_data <= '1' & fill_data;
					else
						lb_wr_data <= '0' & fill_data;
					end if;
					lb_wren <= '1';

					if fill_x = 255 then
						fill_state <= ST_FILL_IDLE;
						fill_active <= '0';
						line_ticks <= line_ticks + 1;
					else
						fill_x <= fill_x + 1;
						fill_state <= ST_FILL_SETUP;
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
	lb_rd_addr <= (others => '0') when to_integer(unsigned(i_hcnt)) >= 639 else hcnt_p1(9 downto 1);
	-- Buffer for the current monitor line is vcnt(1) = (vcnt/2) mod 2; the
	-- next line's buffer is vcnt(1) xor vcnt(0), including the 524 -> 0 wrap.
	-- Select the next buffer throughout horizontal blanking so pixel 0 of
	-- each line is prefetched from the right half.
	lb_rd_addr10 <= ((i_vcnt(1) xor i_vcnt(0)) & lb_rd_addr)
	                when to_integer(unsigned(i_hcnt)) >= 639
	                else (i_vcnt(1) & lb_rd_addr);
	px <= lb_q;

	-- Border pixels are generated live from the current #FE value; only the
	-- 256x192 screen area comes from the line buffer.  Bit 8 of the line
	-- buffer marks a visible pixel; a keyed-out colour lets lower layers
	-- show through, exactly like layer 2 transparency.
	process (i_hcnt, i_vcnt, i_blank, px, border_v1)
		variable hx, vy : integer;
		variable in_screen : boolean;
		variable c : std_logic_vector(7 downto 0);
		variable vis : std_logic;
	begin
		hx := to_integer(unsigned(i_hcnt)) / 2;
		vy := to_integer(unsigned(i_vcnt)) / 2;
		in_screen := hx >= SCREEN_X0 and hx < SCREEN_X0 + SCREEN_W and
		             vy >= SCREEN_Y0 and vy < SCREEN_Y0 + SCREEN_H;
		if in_screen then
			c := px(7 downto 0);
			vis := px(8);
		else
			c := border_v1;
			vis := '1';
		end if;

		if i_blank = '1' then
			o_r <= (others => '0');
			o_g <= (others => '0');
			o_b <= (others => '0');
			o_visible <= '1';
		else
			-- Repeat the full 2-bit channel four times, exactly like the
			-- original renderer (vga_r & vga_r & vga_r & vga_r).
			o_r <= c(7) & c(6) & c(7) & c(6) & c(7) & c(6) & c(7) & c(6);
			o_g <= c(5) & c(4) & c(5) & c(4) & c(5) & c(4) & c(5) & c(4);
			o_b <= c(3) & c(2) & c(3) & c(2) & c(3) & c(2) & c(3) & c(2);
			o_visible <= vis;
		end if;
	end process;

	-- Debug outputs kept for the top-level overlay; there is no snapshot
	-- buffer and no separate display bank any more.
	o_snap_active <= '0';
	o_display_buf <= '0';
	o_line_ticks <= std_logic_vector(line_ticks);
	o_int_seen <= int_seen;
	o_init_done <= '1';
end architecture;
