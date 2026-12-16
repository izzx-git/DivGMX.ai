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
	constant spec_offset_h	: integer := 103; -- 104 would center the window, but HDMI output is one pixel late: shift the active ZX area left by one monitor pixel and keep the border unchanged
	constant spec_offset_v	: integer := 96;  -- (576-384)/2
	constant spec_screen_h	: integer := 512;
	constant spec_screen_v	: integer := 384;

	signal pixel		: std_logic := '0';
	signal vid_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal pixel_reg	: std_logic_vector(7 downto 0) := (others => '0');
	signal attr_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal rgb		: std_logic_vector(5 downto 0) := (others => '0');
	signal addr_reg		: std_logic_vector(12 downto 0) := (others => '0');
	signal in_screen	: std_logic := '0';

	function bitmap_addr(y : integer; col : integer) return integer is
	begin
		return ((y/64)*2048) + ((y mod 8)*256) + (((y/8) mod 8)*32) + col;
	end function;

	function attr_addr(y : integer; col : integer) return integer is
	begin
		return 6144 + ((y/8)*32) + col;
	end function;
begin
	in_screen <= '1' when (to_integer(unsigned(I_HCNT)) >= spec_offset_h and
	                       to_integer(unsigned(I_HCNT)) < spec_offset_h + spec_screen_h and
	                       to_integer(unsigned(I_VCNT)) >= spec_offset_v and
	                       to_integer(unsigned(I_VCNT)) < spec_offset_v + spec_screen_v) else '0';

	-- Prefetch bitmap/attributes for the next character cell while displaying the current one.
	-- This keeps pixels and attributes aligned and does not crop the last character cell.
	process (I_CLK)
		variable hx, vy : integer;
		variable sx, sy : integer;
		variable zx_x, zx_y : integer;
		variable next_x, next_y : integer;
		variable cur_y : integer;
	begin
		if (I_CLK'event and I_CLK = '1' and I_CLKEN = '1') then
			hx := to_integer(unsigned(I_HCNT));
			vy := to_integer(unsigned(I_VCNT));

			if (in_screen = '1') then
				sx := hx - spec_offset_h;
				sy := vy - spec_offset_v;
				zx_x := sx / 2; -- 0..255
				zx_y := sy / 2; -- 0..191

				-- zx_x is a pixel index (0,2,...,248); a character cell is 8 ZX pixels.
				-- Each ZX scanline is drawn twice (sy even/odd), so only the second
				-- scanline may prefetch the next row; the first must repeat this row.
				if (zx_x >= 248) then
					next_x := 0; -- first character of next row
					if (sy mod 2) = 1 then
						if (zx_y = 191) then next_y := 0; else next_y := zx_y + 1; end if;
					else
						next_y := zx_y; -- second copy of the same ZX row
					end if;
				else
					next_x := zx_x + 8; -- next character cell
					next_y := zx_y;
				end if;

				-- advance fetch/shift state once per ZX pixel (on even subpixel)
				if (sx mod 2) = 0 then
					case (zx_x mod 8) is
						when 0 =>
							pixel <= vid_reg(7);
							pixel_reg <= vid_reg;
							attr_reg <= I_DATA; -- attributes prefetched in state 6 of previous cell
							addr_reg <= std_logic_vector(to_unsigned(bitmap_addr(next_y, next_x/8), 13));
						when 1 =>
							pixel <= pixel_reg(6);
						when 2 =>
							pixel <= pixel_reg(5);
						when 3 =>
							pixel <= pixel_reg(4);
						when 4 =>
							pixel <= pixel_reg(3);
						when 5 =>
							pixel <= pixel_reg(2);
							vid_reg <= I_DATA; -- bitmap of next cell
						when 6 =>
							pixel <= pixel_reg(1);
							addr_reg <= std_logic_vector(to_unsigned(attr_addr(next_y, next_x/8), 13));
						when 7 =>
							pixel <= pixel_reg(0);
						when others => null;
					end case;
				end if;
			elsif (vy >= spec_offset_v and vy < spec_offset_v + spec_screen_v) then
				-- Prefetch first character cell of the current row during the left border.
				-- Start two clocks earlier than before: the VRAM address is registered
				-- inside altsyncram too, so the old -4/-2 sequence could leave the very
				-- first monitor pixel showing the previous row/cell paper colour.
				cur_y := (vy - spec_offset_v) / 2;
				if (hx = spec_offset_h - 8) then
					addr_reg <= std_logic_vector(to_unsigned(bitmap_addr(cur_y, 0), 13));
				elsif (hx = spec_offset_h - 6) then
					vid_reg <= I_DATA;
					addr_reg <= std_logic_vector(to_unsigned(attr_addr(cur_y, 0), 13));
				elsif (hx = spec_offset_h - 4) then
					attr_reg <= I_DATA;
				end if;
				pixel <= '0';
			else
				pixel <= '0';
			end if;
		end if;
	end process;

	rgb <= 	(others => '0') when (I_BLANK = '1') else
		attr_reg(4) & (attr_reg(4) and attr_reg(6)) & attr_reg(5) & (attr_reg(5) and attr_reg(6)) & attr_reg(3) & (attr_reg(3) and attr_reg(6)) when in_screen = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '0' else
		attr_reg(1) & (attr_reg(1) and attr_reg(6)) & attr_reg(2) & (attr_reg(2) and attr_reg(6)) & attr_reg(0) & (attr_reg(0) and attr_reg(6)) when in_screen = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '1' else
		I_BORDER(1) & '0' & I_BORDER(2) & '0' & I_BORDER(0) & '0';

	O_ADDR  <= addr_reg;
	O_PAPER <= in_screen;
	O_RED   <= rgb(5 downto 4) & rgb(5 downto 4) & rgb(5 downto 4) & rgb(5 downto 4);
	O_GREEN <= rgb(3 downto 2) & rgb(3 downto 2) & rgb(3 downto 2) & rgb(3 downto 2);
	O_BLUE  <= rgb(1 downto 0) & rgb(1 downto 0) & rgb(1 downto 0) & rgb(1 downto 0);
end architecture;
