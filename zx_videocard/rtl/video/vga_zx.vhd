library IEEE; 
use IEEE.std_logic_1164.all; 
use IEEE.numeric_std.all;
use IEEE.std_logic_unsigned.all;

entity vga_zx is port (
	I_CLK		: in std_logic;
	I_CLKEN		: in std_logic;
	I_DATA		: in std_logic_vector(7 downto 0);
	I_BORDER	: in std_logic_vector(2 downto 0);
	I_HCNT		: in std_logic_vector(9 downto 0);
	I_VCNT		: in std_logic_vector(9 downto 0);
	I_BLANK		: in std_logic;
	I_FLASH		: in std_logic;
	O_ADDR		: out std_logic_vector(12 downto 0);
	O_PAPER		: out std_logic;
	O_RED		: out std_logic_vector(7 downto 0);
	O_GREEN		: out std_logic_vector(7 downto 0);
	O_BLUE		: out std_logic_vector(7 downto 0));
end entity;

architecture rtl of vga_zx is
-- 720x576@50 visible area. Center 256x192 ZX screen scaled 2x => 512x384.
	constant spec_offset_h	: integer := 104; -- (720-512)/2
	constant spec_offset_v	: integer := 96;  -- (576-384)/2
	constant spec_screen_h	: integer := 512;
	constant spec_screen_v	: integer := 384;

	signal paper		: std_logic := '0';
	signal pixel		: std_logic := '0';
	signal paper1		: std_logic := '0';
	signal vid_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal pixel_reg	: std_logic_vector(7 downto 0) := (others => '0');
	signal attr_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal rgb		: std_logic_vector(5 downto 0) := (others => '0');
	signal addr_reg		: std_logic_vector(12 downto 0) := (others => '0');
begin
	process (I_CLK)
		variable hx, vy : integer;
		variable sx, sy : integer;
		variable zx_x, zx_y : integer;
	begin
		if (I_CLK'event and I_CLK = '1' and I_CLKEN = '1') then
			hx := to_integer(unsigned(I_HCNT));
			vy := to_integer(unsigned(I_VCNT));

			if (hx >= spec_offset_h and hx < spec_offset_h + spec_screen_h and
			    vy >= spec_offset_v and vy < spec_offset_v + spec_screen_v) then
				paper <= '1';
				sx := hx - spec_offset_h;
				sy := vy - spec_offset_v;
				zx_x := sx / 2; -- 0..255
				zx_y := sy / 2; -- 0..191

				-- advance fetch/shift state once per ZX pixel (on even subpixel)
				if (sx mod 2) = 0 then
					case (zx_x mod 8) is
						when 0 =>
							pixel <= pixel_reg(6); -- shift left by 1 ZX pixel
							addr_reg <= std_logic_vector(to_unsigned(((zx_y/64)*2048) + ((zx_y mod 8)*256) + (((zx_y/8) mod 8)*32) + (zx_x/8), 13));
						when 1 =>
							pixel <= pixel_reg(5);
						when 2 =>
							pixel <= pixel_reg(4);
						when 3 =>
							pixel <= pixel_reg(3);
						when 4 =>
							pixel <= pixel_reg(2);
						when 5 =>
							pixel <= pixel_reg(1);
							-- bitmap byte fetched at address set in state 0 (registered q_b)
							vid_reg <= I_DATA;
						when 6 =>
							pixel <= pixel_reg(0);
							addr_reg <= std_logic_vector(to_unsigned(6144 + ((zx_y/8)*32) + (zx_x/8), 13));
						when 7 =>
							pixel <= vid_reg(7); -- first pixel of next byte
							pixel_reg <= vid_reg;
							attr_reg <= I_DATA; -- attr fetched at address set in state 6
							paper1 <= paper;
						when others => null;
					end case;
				end if;
			else
				paper <= '0';
				pixel <= '0';
				paper1 <= '0';
			end if;
		end if;
	end process;

	rgb <= 	(others => '0') when (I_BLANK = '1') else
		attr_reg(4) & (attr_reg(4) and attr_reg(6)) & attr_reg(5) & (attr_reg(5) and attr_reg(6)) & attr_reg(3) & (attr_reg(3) and attr_reg(6)) when paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '0' else
		attr_reg(1) & (attr_reg(1) and attr_reg(6)) & attr_reg(2) & (attr_reg(2) and attr_reg(6)) & attr_reg(0) & (attr_reg(0) and attr_reg(6)) when paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '1' else
		I_BORDER(1) & '0' & I_BORDER(2) & '0' & I_BORDER(0) & '0';

	O_ADDR  <= addr_reg;
	O_PAPER <= paper1;
	O_RED   <= rgb(5 downto 4) & rgb(5 downto 4) & rgb(5 downto 4) & rgb(5 downto 4);
	O_GREEN <= rgb(3 downto 2) & rgb(3 downto 2) & rgb(3 downto 2) & rgb(3 downto 2);
	O_BLUE  <= rgb(1 downto 0) & rgb(1 downto 0) & rgb(1 downto 0) & rgb(1 downto 0);
end architecture;
