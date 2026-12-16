library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

entity sync is port (
	I_CLK		: in std_logic;
	I_EN		: in std_logic;
	I_INT_N		: in std_logic; -- ZX INT (active low), filtered inside this block
	O_H		: out std_logic_vector(9 downto 0);
	O_HCNT		: out std_logic_vector(9 downto 0);
	O_VCNT		: out std_logic_vector(9 downto 0);
	O_INT		: out std_logic;
	O_FLASH		: out std_logic;
	O_BLANK		: out std_logic;
	O_HSYNC		: out std_logic;
	O_VSYNC		: out std_logic;
	O_VTOTAL	: out std_logic_vector(9 downto 0); -- measured lines/frame (debug)
	O_INTPERIOD	: out std_logic_vector(9 downto 0)); -- raw INT period in lines (debug)
end entity;

architecture rtl of sync is
-- 720x576@50Hz base timing, 27MHz pixel clock
-- H: 720 active, 12 front, 64 sync, 68 back, total 864
-- V: 576 active, 5 front, 5 sync, default 39 back, total 625
-- The vertical total is slowly adapted to the measured ZX INT period, so the
-- generated frame rate follows the computer (~49..50Hz) while keeping the
-- 31.25kHz line rate and monitor PLL stable.
	constant h_pixels_across	: integer := 720 - 1;
	constant h_sync_start		: integer := 720 + 12 - 1; -- 731
	constant h_sync_end		: integer := 720 + 12 + 64 - 1; -- 795
	constant h_end_count		: integer := 864 - 1;

	constant v_pixels_down		: integer := 576 - 1;
	constant v_sync_start		: integer := 576 + 5 - 1; -- 580
	constant v_sync_end		: integer := 576 + 5 + 5 - 1; -- 585

	-- Accept only plausible INT periods in 27MHz lines.
	-- 600 lines = 51.84Hz, 660 lines = 47.14Hz.
	constant int_period_min		: integer := 600;
	constant int_period_max		: integer := 660;

	signal h			: std_logic_vector(9 downto 0) := (others => '0');
	signal hcnt			: std_logic_vector(9 downto 0) := (others => '0');
	signal vcnt			: std_logic_vector(9 downto 0) := (others => '0');
	signal hsync			: std_logic;
	signal vsync			: std_logic;
	signal blank			: std_logic;
	signal int			: std_logic;
	signal counter			: std_logic_vector(5 downto 0) := (others => '0');

	-- INT measurement / genlock
	signal int_n_s0			: std_logic := '1';
	signal int_n_s1			: std_logic := '1';
	signal int_n_d			: std_logic := '1';
	signal int_sync_req		: std_logic := '0';
	signal int_line_cnt		: std_logic_vector(9 downto 0) := (others => '0');
	signal int_period_raw		: std_logic_vector(9 downto 0) := (others => '0');
	signal int_acc			: unsigned(15 downto 0) := (others => '0'); -- up to 64*660
	signal int_samples		: std_logic_vector(5 downto 0) := (others => '0'); -- 64 periods
	signal int_locked		: std_logic := '0';

	-- v_total is changed only at a frame boundary and only when the measured
	-- period differs by at least two lines. This avoids 1-line dithering that
	-- made the monitor vertically shift/lose sync.
	signal v_total			: std_logic_vector(9 downto 0) := std_logic_vector(to_unsigned(624, 10)); -- 625 lines = 50Hz while INT is disabled
	signal v_total_pending		: std_logic_vector(9 downto 0) := std_logic_vector(to_unsigned(637, 10));
	signal v_total_update		: std_logic := '0';
begin
	process (I_CLK)
		variable acc_v	: unsigned(15 downto 0);
		variable period_v	: integer range 0 to 1023;
		variable target_v	: integer range 0 to 1023;
		variable current_v	: integer range 0 to 1023;
		variable new_v	: integer range 0 to 1023;
	begin
		if rising_edge(I_CLK) then
			if I_EN = '1' then
				-- 2FF synchronize ZX INT and detect its falling edge
				int_n_s0 <= I_INT_N;
				int_n_s1 <= int_n_s0;
				int_n_d  <= int_n_s1;
				if (int_n_d = '1' and int_n_s1 = '0') then
					int_sync_req <= '1';
				end if;

				-- Horizontal counters keep free-running at fixed 31.25 kHz line rate
				if h = h_end_count then
					h <= (others => '0');
				else
					h <= h + 1;
				end if;

				if h = h_end_count then
					hcnt <= (others => '0');
					int_line_cnt <= int_line_cnt + 1;
					if (unsigned(vcnt) >= unsigned(v_total) - 1) then
						-- Apply a pending frame-length change only on the frame boundary.
						vcnt <= (others => '0');
						if v_total_update = '1' then
							v_total <= v_total_pending;
							v_total_update <= '0';
						end if;
					else
						vcnt <= vcnt + 1;
					end if;
				else
					hcnt <= hcnt + 1;
				end if;

				-- On each INT: close the period counter. Every 64 valid periods
				-- update the target frame length, with hysteresis once locked.
				if int_sync_req = '1' then
					int_sync_req <= '0';
					int_period_raw <= int_line_cnt;
					period_v := to_integer(unsigned(int_line_cnt));

					if (period_v >= int_period_min and period_v <= int_period_max) then
						acc_v := int_acc + unsigned(int_line_cnt);
						int_acc <= acc_v;

						if int_samples = "111111" then
							-- Divide by 64 with rounding: bits (15 downto 6)
							-- are the quotient, bit 5 is the half-divisor.
							target_v := to_integer(acc_v(15 downto 6));
							if acc_v(5) = '1' then
								target_v := target_v + 1;
							end if;
							if target_v < int_period_min then
								target_v := int_period_min;
							end if;
							if target_v > int_period_max then
								target_v := int_period_max;
							end if;

							current_v := to_integer(unsigned(v_total));
							new_v := current_v;

							if int_locked = '0' then
								-- First measurement: lock directly to the computer.
								new_v := target_v;
								int_locked <= '1';
							elsif target_v > current_v then
								if target_v - current_v >= 2 then
									new_v := current_v + 1;
								end if;
							elsif target_v < current_v then
								if current_v - target_v >= 2 then
									new_v := current_v - 1;
								end if;
							end if;

							if new_v /= current_v then
								v_total_pending <= std_logic_vector(to_unsigned(new_v, 10));
								v_total_update <= '1';
							end if;

							int_acc <= (others => '0');
							int_samples <= (others => '0');
						else
							int_samples <= int_samples + 1;
						end if;
					else
						-- Bad/no INT period: discard this acquisition burst.
						int_acc <= (others => '0');
						int_samples <= (others => '0');
					end if;

					int_line_cnt <= (others => '0');
				end if;

				if int = '1' then
					counter <= counter + 1;
				end if;
			end if;
		end if;
	end process;

	hsync	<= '1' when (to_integer(unsigned(hcnt)) > h_sync_start and to_integer(unsigned(hcnt)) <= h_sync_end) else '0';
	vsync	<= '1' when (to_integer(unsigned(vcnt)) > v_sync_start and to_integer(unsigned(vcnt)) <= v_sync_end) else '0';
	blank	<= '1' when (to_integer(unsigned(hcnt)) > h_pixels_across) or (to_integer(unsigned(vcnt)) > v_pixels_down) else '0';
	int	<= '1' when (to_integer(unsigned(hcnt)) = h_sync_start + 1 and to_integer(unsigned(vcnt)) = v_sync_start + 1) else '0';

	O_H	<= h;
	O_HCNT	<= hcnt;
	O_VCNT	<= vcnt;
	O_INT	<= int;
	O_FLASH	<= counter(5);
	O_BLANK	<= blank;
	O_HSYNC	<= hsync;
	O_VSYNC	<= vsync;
	O_VTOTAL	<= v_total;
	O_INTPERIOD	<= int_period_raw;
end architecture;
