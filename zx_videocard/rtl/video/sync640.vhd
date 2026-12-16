library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

-- Fixed 640x480@60 timing for the framegrabber output.
-- Pixel clock 25.2 MHz, totals 800x525 -> exactly 60 Hz.
-- ZX INT is deliberately not used here: the monitor timing must stay fixed.
entity sync640 is port (
	I_CLK		: in std_logic;
	I_EN		: in std_logic;
	I_INT_N		: in std_logic;
	O_H		: out std_logic_vector(9 downto 0);
	O_HCNT		: out std_logic_vector(9 downto 0);
	O_VCNT		: out std_logic_vector(9 downto 0);
	O_INT		: out std_logic;
	O_FLASH		: out std_logic;
	O_BLANK		: out std_logic;
	O_HSYNC		: out std_logic;
	O_VSYNC		: out std_logic;
	O_VTOTAL	: out std_logic_vector(9 downto 0);
	O_INTPERIOD	: out std_logic_vector(9 downto 0));
end entity;

architecture rtl of sync640 is
	constant h_pixels_across	: integer := 640 - 1;
	constant h_sync_start		: integer := 640 + 16 - 1; -- 655
	constant h_sync_end		: integer := 640 + 16 + 96 - 1; -- 751
	constant h_end_count		: integer := 800 - 1; -- 799

	constant v_pixels_down		: integer := 480 - 1;
	constant v_sync_start		: integer := 480 + 10 - 1; -- 489
	constant v_sync_end		: integer := 480 + 10 + 2 - 1; -- 491
	constant v_end_count		: integer := 525 - 1; -- 524

	signal h		: std_logic_vector(9 downto 0) := (others => '0');
	signal hcnt		: std_logic_vector(9 downto 0) := (others => '0');
	signal vcnt		: std_logic_vector(9 downto 0) := (others => '0');
	signal hsync		: std_logic;
	signal vsync		: std_logic;
	signal blank		: std_logic;
	signal int_p		: std_logic;
	signal counter		: std_logic_vector(5 downto 0) := (others => '0');
begin
	process (I_CLK)
	begin
		if rising_edge(I_CLK) then
			if I_EN = '1' then
				if h = h_end_count then
					h <= (others => '0');
				else
					h <= h + 1;
				end if;

				if h = h_end_count then
					hcnt <= (others => '0');
					if vcnt >= v_end_count then
						vcnt <= (others => '0');
					else
						vcnt <= vcnt + 1;
					end if;
				else
					hcnt <= hcnt + 1;
				end if;

				if int_p = '1' then
					counter <= counter + 1;
				end if;
			end if;
		end if;
	end process;

	hsync	<= '1' when (to_integer(unsigned(hcnt)) > h_sync_start and
	                      to_integer(unsigned(hcnt)) <= h_sync_end) else '0';
	vsync	<= '1' when (to_integer(unsigned(vcnt)) > v_sync_start and
	                      to_integer(unsigned(vcnt)) <= v_sync_end) else '0';
	blank	<= '1' when (to_integer(unsigned(hcnt)) > h_pixels_across or
	                     to_integer(unsigned(vcnt)) > v_pixels_down) else '0';
	int_p	<= '1' when (to_integer(unsigned(hcnt)) = h_sync_start + 1 and
	                     to_integer(unsigned(vcnt)) = v_sync_start + 1) else '0';

	O_H		<= h;
	O_HCNT	<= hcnt;
	O_VCNT	<= vcnt;
	O_INT	<= int_p;
	-- 32 frames at 60 Hz = 0.53 s, close to the ZX 1.875 Hz flash rate.
	O_FLASH	<= counter(4);
	O_BLANK	<= blank;
	O_HSYNC	<= hsync;
	O_VSYNC	<= vsync;
	O_VTOTAL	<= std_logic_vector(to_unsigned(525, 10));
	O_INTPERIOD	<= (others => '0');
end architecture;
