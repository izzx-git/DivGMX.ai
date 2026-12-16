library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- 640x480 framegrabber with an INT-synchronized snapshot.
--
-- The live ZX screen mirror (8 KB bitmap + 8 KB attributes per bank) is
-- written by the bus capture.  A second vram holds two snapshot banks.
-- On the INT assertion edge (end of the ZX frame, i.e. the moment the CPU
-- has finished drawing the frame that is currently on screen) the selected
-- live bank is copied into the back snapshot bank.  The copy takes ~60 us.
-- The front/back snapshot banks are then swapped during monitor vertical
-- blank.  The line-fill FSM reads only the front snapshot bank, so the
-- monitor never sees a half-drawn ZX frame.  SDRAM is not used.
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
	o_snap_active	: out std_logic;	-- snapshot copy active
	o_display_buf	: out std_logic;	-- snapshot bank on display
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

	signal border_color	: std_logic_vector(7 downto 0) := (others => '0');

	-- Live ZX screen mirror
	signal live_ra		: std_logic_vector(13 downto 0) := (others => '0');
	signal live_rd		: std_logic_vector(7 downto 0);

	-- Snapshot double buffer (two banks inside one vram)
	signal snap_wa		: std_logic_vector(13 downto 0) := (others => '0');
	signal snap_wd		: std_logic_vector(7 downto 0) := (others => '0');
	signal snap_we		: std_logic := '0';
	signal snap_ra		: std_logic_vector(13 downto 0) := (others => '0');
	signal snap_rd		: std_logic_vector(7 downto 0);
	signal snap_bank	: std_logic := '0'; -- bank currently displayed
	signal copy_bank	: std_logic := '0'; -- bank being written
	signal copy_page	: std_logic := '0'; -- live bank selected by #7FFD D3

	-- Snapshot copy FSM (clk_bus)
	type copy_state_t is (ST_COPY_IDLE, ST_COPY_RUN, ST_COPY_DONE);
	signal copy_state	: copy_state_t := ST_COPY_IDLE;
	signal copy_start	: std_logic := '0';
	signal copy_active	: std_logic := '0';
	signal copy_pending	: std_logic := '0';
	-- copy_rd counts addresses issued on live vram port B, copy_wr counts
	-- bytes written to the snapshot bank. copy_wr lags copy_rd by 2 because
	-- port B registers the address before q_b becomes valid.
	signal copy_rd		: integer range 0 to SCREEN_BYTES := 0;
	signal copy_wr		: integer range 0 to SCREEN_BYTES := 0;
	signal copy_prime	: integer range 0 to 2 := 0;

	-- Monitor vblank, synchronized into clk_bus for the bank swap
	signal vblank_v		: std_logic := '0';
	signal vblank_s0	: std_logic := '0';
	signal vblank_s1	: std_logic := '0';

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

	-- Snapshot -> line buffer fill FSM (clk_bus)
	type fill_state_t is (
		ST_FILL_IDLE,
		ST_FILL_BMP_ADDR, ST_FILL_BMP_WAIT, ST_FILL_BMP_DATA,
		ST_FILL_ATTR_ADDR, ST_FILL_ATTR_WAIT, ST_FILL_ATTR_DATA,
		ST_FILL_PIXEL);
	signal fill_state	: fill_state_t := ST_FILL_IDLE;
	signal fill_active	: std_logic := '0';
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

	-- Live screen buffer: port A written by the ZX bus, port B read by the
	-- snapshot copy FSM. Both ports run on clk_bus.
	U_MIRROR: entity work.vram
	port map (
		address_a	=> i_wr_addr,
		address_b	=> live_ra,
		clock_a		=> clk_bus,
		clock_b		=> clk_bus,
		data_a		=> i_wr_data,
		data_b		=> (others => '0'),
		wren_a		=> i_wr_stb,
		wren_b		=> '0',
		q_a		=> open,
		q_b		=> live_rd);

	-- Snapshot double buffer: port A written by the copy FSM (back bank),
	-- port B read by the line-fill FSM (front bank).
	U_SNAP: entity work.vram
	port map (
		address_a	=> snap_wa,
		address_b	=> snap_ra,
		clock_a		=> clk_bus,
		clock_b		=> clk_bus,
		data_a		=> snap_wd,
		data_b		=> (others => '0'),
		wren_a		=> snap_we,
		wren_b		=> '0',
		q_a		=> open,
		q_b		=> snap_rd);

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
			vblank_v <= '0';
			if to_integer(unsigned(i_vcnt)) = 480 and
			   to_integer(unsigned(i_hcnt)) = 0 then
				vblank_v <= '1';
			end if;

			vy := to_integer(unsigned(i_vcnt)) / 2;
			if vy /= src_y_v then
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

	-- Snapshot copy: at the INT assertion edge copy the live bank selected by
	-- #7FFD D3 into the back snapshot bank.
	--
	-- live vram port B registers its address on the clock edge and its output
	-- is unregistered, so q_b is valid two cycles after live_ra is assigned.
	-- Addresses are therefore issued on every cycle and the byte read two
	-- cycles earlier is written on every cycle: a full 6912-byte screen is
	-- copied in ~6914 clk_bus cycles, i.e. about 61 us at 112.5 MHz.  Keeping
	-- this window short matters because the CPU starts working on the next
	-- frame immediately after INT.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			snap_we <= '0';

			-- Accept a new frame only when the previous one has already been
			-- swapped in; otherwise the back bank would be overwritten.
			if i_int_fall = '1' and copy_active = '0' and copy_pending = '0' then
				copy_start <= '1';
			end if;

			case copy_state is
				when ST_COPY_IDLE =>
					if copy_start = '1' then
						copy_start <= '0';
						copy_bank <= not snap_bank;
						copy_page <= i_page;
						copy_rd <= 0;
						copy_wr <= 0;
						copy_prime <= 2;
						copy_active <= '1';
						copy_state <= ST_COPY_RUN;
					end if;

				when ST_COPY_RUN =>
					-- Read side: issue one live-vram address per cycle.
					if copy_rd < SCREEN_BYTES then
						live_ra <= copy_page &
						           std_logic_vector(to_unsigned(copy_rd, 13));
						copy_rd <= copy_rd + 1;
					end if;

					-- Write side: skip the first two cycles while the read
					-- pipeline fills, then write one byte per cycle.
					if copy_prime > 0 then
						copy_prime <= copy_prime - 1;
					elsif copy_wr < SCREEN_BYTES then
						snap_wd <= live_rd;
						snap_wa <= copy_bank &
						           std_logic_vector(to_unsigned(copy_wr, 13));
						snap_we <= '1';
						copy_wr <= copy_wr + 1;
						if copy_wr = SCREEN_BYTES - 1 then
							-- The write into the RAM is registered one cycle
							-- later; mark the copy finished only afterwards.
							copy_state <= ST_COPY_DONE;
						end if;
					end if;

				when ST_COPY_DONE =>
					copy_active <= '0';
					copy_pending <= '1';
					copy_state <= ST_COPY_IDLE;

				when others =>
					copy_state <= ST_COPY_IDLE;
			end case;

			-- Swap snapshot banks only during monitor vertical blank, after
			-- the copy has fully completed. This lives in the same process so
			-- copy_pending has a single driver.
			vblank_s0 <= vblank_v;
			vblank_s1 <= vblank_s0;
			if copy_pending = '1' and copy_active = '0' and vblank_s1 = '1' then
				snap_bank <= copy_bank;
				copy_pending <= '0';
			end if;
		end if;
	end process;

	-- Fill the line buffer that is NOT currently displayed from the front
	-- snapshot bank. For each 8-pixel character cell: read bitmap, read
	-- attribute, then emit 8 packed pixels.
	process (clk_bus)
	begin
		if rising_edge(clk_bus) then
			lb0_wren <= '0';
			lb1_wren <= '0';

			case fill_state is
				when ST_FILL_IDLE =>
					if row_pulse = '1' then
						fill_active <= '0';
						if to_integer(unsigned(fill_row_lat)) >= SCREEN_Y0 and
						   to_integer(unsigned(fill_row_lat)) < SCREEN_Y0 + SCREEN_H then
							fill_zx_row <= to_integer(unsigned(fill_row_lat)) - SCREEN_Y0;
							fill_x <= SCREEN_X0;
							fill_cell <= 0;
							-- Latch the displayed snapshot bank for the whole row,
							-- so a vblank swap cannot tear an individual row.
							fill_page <= snap_bank;
							fill_buf <= fill_buf_lat;
							fill_active <= '1';
							fill_state <= ST_FILL_BMP_ADDR;
						end if;
					end if;

				when ST_FILL_BMP_ADDR =>
					snap_ra <= fill_page & std_logic_vector(to_unsigned(bitmap_addr(fill_zx_row, fill_cell), 13));
					fill_state <= ST_FILL_BMP_WAIT;

				when ST_FILL_BMP_WAIT =>
					-- vram registers port-B address on CLOCK1, and q_b is
					-- unregistered: data appears two clocks after snap_ra is
					-- assigned. Keep this state so the next one samples the
					-- bitmap byte, not the previous address's data.
					fill_state <= ST_FILL_BMP_DATA;

				when ST_FILL_BMP_DATA =>
					cur_bitmap <= snap_rd;
					snap_ra <= fill_page & std_logic_vector(to_unsigned(attr_addr(fill_zx_row, fill_cell), 13));
					fill_state <= ST_FILL_ATTR_WAIT;

				when ST_FILL_ATTR_WAIT =>
					fill_state <= ST_FILL_ATTR_DATA;

				when ST_FILL_ATTR_DATA =>
					cur_attr <= snap_rd;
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

	o_snap_active <= copy_active;
	o_display_buf <= snap_bank;
	o_line_ticks <= std_logic_vector(line_ticks);
	o_int_seen <= int_seen;
	o_init_done <= '1';
end architecture;
