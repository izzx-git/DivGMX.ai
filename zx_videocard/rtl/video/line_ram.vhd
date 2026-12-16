library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

-- Small true dual-port line buffer (512 entries by default).
-- Port A is written by the fill state machine (clk_bus).
-- Port B is read by the 640x480 output (clk_vga).
-- DATA_WIDTH defaults to 8, so the original ULA line buffers are unchanged.
-- Layer 2 uses 9 bits: {pixel_valid, colour}.
--
-- ADDR_WIDTH selects the depth (2**ADDR_WIDTH).  Layer 2 and the sprite
-- layer use ADDR_WIDTH = 10 and put the ping-pong buffer bit in the top
-- address bit, so a pair of 512-entry buffers shares one M9K block.
entity line_ram is
generic (
	DATA_WIDTH	: integer := 8;
	ADDR_WIDTH	: integer := 9);
port (
	clock_a		: in std_logic;
	address_a	: in std_logic_vector(ADDR_WIDTH - 1 downto 0);
	data_a		: in std_logic_vector(DATA_WIDTH - 1 downto 0);
	wren_a		: in std_logic;
	clock_b		: in std_logic;
	address_b	: in std_logic_vector(ADDR_WIDTH - 1 downto 0);
	q_b		: out std_logic_vector(DATA_WIDTH - 1 downto 0));
end entity;

architecture rtl of line_ram is
	type ram_t is array (0 to 2 ** ADDR_WIDTH - 1) of std_logic_vector(DATA_WIDTH - 1 downto 0);
	signal mem : ram_t := (others => (others => '0'));
begin
	-- Write port (clk_bus).
	process (clock_a)
	begin
		if rising_edge(clock_a) then
			if wren_a = '1' then
				mem(to_integer(unsigned(address_a))) <= data_a;
			end if;
		end if;
	end process;

	-- Read port (clk_vga), one registered output delay.
	process (clock_b)
	begin
		if rising_edge(clock_b) then
			q_b <= mem(to_integer(unsigned(address_b)));
		end if;
	end process;
end architecture;
