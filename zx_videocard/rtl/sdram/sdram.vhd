-------------------------------------------------------------------[03.12.2016]
-- SDRAM Controller
-------------------------------------------------------------------------------
-- Engineer: MVV
--
-- CLK = 112.5 MHz (clk_bus domain here; 84 MHz in the original reference).
--
-- The original state chain was tuned for 84 MHz (11.9 ns period).  At
-- 112.5 MHz (8.89 ns) it violated two JEDEC timings:
--   * ACTIVE -> READ/WRITE was only 2 clocks (17.8 ns) but tRCD >= 20 ns.
--   * REFRESH -> next command was only 6 clocks (53.3 ns) but tRFC >= 60 ns
--     (up to 80 ns on larger parts).
-- It also sampled DQ on the same edge on which the SDRAM launches CAS-2
-- read data, leaving no margin.  That produced the intermittent "snow" on
-- captured SDRAM pixels.
--
-- This version uses an explicit phase counter:
--   read/write: 8 clocks, ACTIVE at phase 0, READ/WRITE at phase 3,
--               DQ sampled at phase 7 (one full clock after CL2 launch).
--   refresh   : 10 clocks (88.9 ns), safe for tRFC up to 80 ns.
-- The O_IDLE handshake expected by the layer-2 arbiter is unchanged.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity sdram is
port (
	I_CLK		: in std_logic;
	-- Memory port
	I_ADDR		: in std_logic_vector(24 downto 0);
	I_DATA		: in std_logic_vector(7 downto 0);
	O_DATA		: out std_logic_vector(7 downto 0);
	I_WR		: in std_logic;
	I_RD		: in std_logic;
	I_RFSH		: in std_logic;
	O_IDLE		: out std_logic;
	-- SDRAM Pin
	O_CLK		: out std_logic;
	O_RAS		: out std_logic;
	O_CAS		: out std_logic;
	O_WE		: out std_logic;
	O_DQM		: out std_logic;
	O_BA		: out std_logic_vector(1 downto 0);
	O_MA		: out std_logic_vector(12 downto 0);
	IO_DQ		: inout std_logic_vector(7 downto 0) );
end sdram;

architecture rtl of sdram is
	-- SD-RAM commands
	constant SdrCmd_xx 	: std_logic_vector(2 downto 0) := "111"; -- no operation
	constant SdrCmd_ac 	: std_logic_vector(2 downto 0) := "011"; -- activate
	constant SdrCmd_rd 	: std_logic_vector(2 downto 0) := "101"; -- read
	constant SdrCmd_wr 	: std_logic_vector(2 downto 0) := "100"; -- write
	constant SdrCmd_pr 	: std_logic_vector(2 downto 0) := "010"; -- precharge all
	constant SdrCmd_re 	: std_logic_vector(2 downto 0) := "001"; -- refresh
	constant SdrCmd_ms 	: std_logic_vector(2 downto 0) := "000"; -- mode register set

	-- Power-up / init sequence.
	type init_state_t is (
		INIT_PRECHARGE, INIT_PRECHARGE_WAIT,
		INIT_REFRESH1,  INIT_REFRESH_WAIT1,
		INIT_REFRESH2,  INIT_REFRESH_WAIT2,
		INIT_LMR,       INIT_LMR_WAIT,
		INIT_FINISHED);
	signal init_state	: init_state_t := INIT_PRECHARGE;
	signal init_cnt		: unsigned(4 downto 0) := (others => '0');
	signal init_ready	: std_logic := '0';

	-- Runtime operation and phase.
	type op_t is (OP_NONE, OP_RD, OP_WR, OP_RF);
	signal op		: op_t := OP_NONE;
	signal ph		: unsigned(3 downto 0) := (others => '0'); -- 0..9
	signal ph_last		: unsigned(3 downto 0) := to_unsigned(7, 4);

	signal address		: std_logic_vector(9 downto 0) := (others => '0');
	signal data_wr		: std_logic_vector(7 downto 0) := (others => '0');
	signal data_reg		: std_logic_vector(7 downto 0) := (others => '0');
	signal idle1		: std_logic := '0';

	-- SD-RAM control signals
	signal sdr_cmd		: std_logic_vector(2 downto 0) := SdrCmd_xx;
	signal sdr_ba		: std_logic_vector(1 downto 0) := "00";
	signal sdr_dqm		: std_logic := '1';
	signal sdr_a		: std_logic_vector(12 downto 0) := (others => '0');
	signal sdr_dq		: std_logic_vector(7 downto 0) := (others => 'Z');
begin
	-- Command / phase engine, updated on the falling edge so that command
	-- pins are stable well before the SDRAM's next rising edge.
	process (I_CLK)
	begin
		if falling_edge(I_CLK) then
			-- Defaults every clock: NOP, DQ released.
			sdr_cmd <= SdrCmd_xx;
			sdr_dqm <= '0';
			sdr_dq  <= (others => 'Z');

			if init_ready = '0' then
				sdr_dqm <= '1';
				case init_state is
					when INIT_PRECHARGE =>
						sdr_cmd		<= SdrCmd_pr;
						sdr_a		<= (others => '1');
						sdr_ba		<= "00";
						init_cnt	<= (others => '0');
						init_state	<= INIT_PRECHARGE_WAIT;

					when INIT_PRECHARGE_WAIT =>
						if init_cnt = to_unsigned(3, 5) then
							init_state <= INIT_REFRESH1;
						else
							init_cnt <= init_cnt + 1;
						end if;

					when INIT_REFRESH1 =>
						sdr_cmd		<= SdrCmd_re;
						init_cnt	<= (others => '0');
						init_state	<= INIT_REFRESH_WAIT1;

					when INIT_REFRESH_WAIT1 =>
						if init_cnt = to_unsigned(9, 5) then
							init_state <= INIT_REFRESH2;
						else
							init_cnt <= init_cnt + 1;
						end if;

					when INIT_REFRESH2 =>
						sdr_cmd		<= SdrCmd_re;
						init_cnt	<= (others => '0');
						init_state	<= INIT_REFRESH_WAIT2;

					when INIT_REFRESH_WAIT2 =>
						if init_cnt = to_unsigned(9, 5) then
							init_state <= INIT_LMR;
						else
							init_cnt <= init_cnt + 1;
						end if;

					when INIT_LMR =>
						sdr_cmd		<= SdrCmd_ms;
						-- burst length 1, sequential, CL=2, standard op
						sdr_a		<= "000" & "1" & "00" & "010" & "0" & "000";
						init_cnt	<= (others => '0');
						init_state	<= INIT_LMR_WAIT;

					when INIT_LMR_WAIT =>
						if init_cnt = to_unsigned(3, 5) then
							init_state <= INIT_FINISHED;
						else
							init_cnt <= init_cnt + 1;
						end if;

					when INIT_FINISHED =>
						init_ready	<= '1';
						ph		<= (others => '0');
						idle1		<= '1';
				end case;

			else
				case to_integer(ph) is
					when 0 =>
						-- Idle: accept one operation from the arbiter.
						idle1 <= '1';

						if I_RFSH = '1' then
							op		<= OP_RF;
							ph_last		<= to_unsigned(9, 4);
							sdr_cmd		<= SdrCmd_re;
							idle1		<= '0';
							ph		<= to_unsigned(1, 4);

						elsif I_WR = '1' then
							op		<= OP_WR;
							ph_last		<= to_unsigned(7, 4);
							address		<= I_ADDR(9 downto 0);
							data_wr		<= I_DATA;
							sdr_cmd		<= SdrCmd_ac;
							sdr_ba		<= I_ADDR(11 downto 10);
							sdr_a		<= I_ADDR(24 downto 12);
							idle1		<= '0';
							ph		<= to_unsigned(1, 4);

						elsif I_RD = '1' then
							op		<= OP_RD;
							ph_last		<= to_unsigned(7, 4);
							address		<= I_ADDR(9 downto 0);
							sdr_cmd		<= SdrCmd_ac;
							sdr_ba		<= I_ADDR(11 downto 10);
							sdr_a		<= I_ADDR(24 downto 12);
							idle1		<= '0';
							ph		<= to_unsigned(1, 4);
						end if;

					when 3 =>
						-- ACTIVE has been on the pins for 3 clocks now:
						-- tRCD is satisfied at 112.5 MHz.
						if op = OP_RD then
							sdr_cmd		<= SdrCmd_rd;
							sdr_a		<= "001" & address; -- A10 = auto precharge
							sdr_dqm		<= '0';
						elsif op = OP_WR then
							sdr_cmd		<= SdrCmd_wr;
							sdr_a		<= "001" & address; -- A10 = auto precharge
							sdr_dq		<= data_wr;
							sdr_dqm		<= '0';
						end if;
						ph <= ph + 1;

					when others =>
						if ph = ph_last then
							ph	<= (others => '0');
							idle1	<= '1';
						else
							ph <= ph + 1;
						end if;
				end case;
			end if;
		end if;
	end process;

	-- Read data capture: one full clock after the CL2 launch edge, which
	-- gives the SDRAM clock-to-out / board delay enough margin.
	process (I_CLK)
	begin
		if rising_edge(I_CLK) then
			if init_ready = '1' and op = OP_RD and ph = to_unsigned(7, 4) then
				data_reg <= IO_DQ;
			end if;
		end if;
	end process;

	O_IDLE	<= idle1;
	O_DATA 	<= data_reg;
	O_CLK 	<= I_CLK;
	O_RAS 	<= sdr_cmd(2);
	O_CAS 	<= sdr_cmd(1);
	O_WE 	<= sdr_cmd(0);
	O_DQM 	<= sdr_dqm;
	O_BA	<= sdr_ba;
	O_MA	<= sdr_a;
	IO_DQ 	<= sdr_dq;

end rtl;
