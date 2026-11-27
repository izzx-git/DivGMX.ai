library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;
use ieee.numeric_std.all;

entity sync is port (
	I_CLK		: in std_logic;
	I_EN		: in std_logic;
	I_INT_N		: in std_logic; -- ZX INT (active low), synchronized externally if needed
	O_H		: out std_logic_vector(9 downto 0);
	O_HCNT		: out std_logic_vector(9 downto 0);
	O_VCNT		: out std_logic_vector(9 downto 0);
	O_INT		: out std_logic;
	O_FLASH		: out std_logic;
	O_BLANK		: out std_logic;
	O_HSYNC		: out std_logic;
	O_VSYNC		: out std_logic);
end entity;

architecture rtl of sync is
-- 720x576@50Hz (CEA), 27MHz pixel clock
-- H: 720 active, 12 front, 64 sync, 68 back, total 864, sync positive
-- V: 576 active, 5 front, 5 sync, 39 back, total 625, sync positive
	constant h_pixels_across	: integer := 720 - 1;
	constant h_sync_start		: integer := 720 + 12 - 1; -- 731
	constant h_sync_end		: integer := 720 + 12 + 64 - 1; -- 795
	constant h_end_count		: integer := 864 - 1;
	constant v_pixels_down		: integer := 576 - 1;
	constant v_sync_start		: integer := 576 + 5 - 1; -- 580
	constant v_sync_end		: integer := 576 + 5 + 5 - 1; -- 585
	constant v_end_count		: integer := 625 - 1;

	signal h			: std_logic_vector(9 downto 0) := (others => '0');
	signal hcnt			: std_logic_vector(9 downto 0) := (others => '0');
	signal vcnt			: std_logic_vector(9 downto 0) := (others => '0');
	signal hsync			: std_logic;
	signal vsync			: std_logic;
	signal blank			: std_logic;
	signal int			: std_logic;
	signal counter			: std_logic_vector(5 downto 0) := (others => '0');
	signal int_n_s0			: std_logic := '1';
	signal int_n_s1			: std_logic := '1';
	signal int_n_d			: std_logic := '1';
	signal int_sync_req		: std_logic := '0';
begin
	process (I_CLK)
	begin
		if I_CLK'event and I_CLK = '1' then
			if I_EN = '1' then
				-- synchronize ZX INT into pixel clock domain
				int_n_s0 <= I_INT_N;
				int_n_s1 <= int_n_s0;
				int_n_d  <= int_n_s1;
				-- detect falling edge of ZX INT (active low) and request frame restart
				if (int_n_d = '1' and int_n_s1 = '0') then
					int_sync_req <= '1';
				end if;

				if h = h_end_count then
					h <= (others => '0');
				else
					h <= h + 1;
				end if;

				if h = h_end_count then
					hcnt <= (others => '0');
					if (int_sync_req = '1') then
						vcnt <= (others => '0'); -- align frame start to ZX INT
						int_sync_req <= '0';
					elsif vcnt = v_end_count then
						vcnt <= (others => '0');
					else
						vcnt <= vcnt + 1;
					end if;
				else
					hcnt <= hcnt + 1;
				end if;

				if int = '1' then
					counter <= counter + 1;
				end if;
			end if;
		end if;
	end process;

	hsync <= '1' when (to_integer(unsigned(hcnt)) > h_sync_start and to_integer(unsigned(hcnt)) <= h_sync_end) else '0';
	vsync <= '1' when (to_integer(unsigned(vcnt)) > v_sync_start and to_integer(unsigned(vcnt)) <= v_sync_end) else '0';
	blank <= '1' when (to_integer(unsigned(hcnt)) > h_pixels_across) or (to_integer(unsigned(vcnt)) > v_pixels_down) else '0';
	int   <= '1' when (to_integer(unsigned(hcnt)) = h_sync_start + 1 and to_integer(unsigned(vcnt)) = v_sync_start + 1) else '0';

	O_H     <= h;
	O_HCNT  <= hcnt;
	O_VCNT  <= vcnt;
	O_INT   <= int;
	O_FLASH <= counter(5);
	O_HSYNC <= hsync;
	O_BLANK <= blank;
	O_VSYNC <= vsync;
end architecture;
