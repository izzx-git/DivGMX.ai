--modified by izzx
--Когда идёт запись/чтение данных из vram со стороны компьютера, расширенный экран читает память по тем же адресам, поэтому будет "снег" на экране
--Для чтения из SDRAM уходит 6T	= 71,42857142857143 ns
--Один такт HDMI 1/25.2Мгц = 39,6825396825397 ns
--Для чтения из внутренней памяти VRAM адрес нужно выставлять на такт раньше (?), успевает читать за 1Т


-------------------------------------------------------------------[21.11.2016]
-- VGA ZX-Spectum screen
-------------------------------------------------------------------------------
-- Engineer: MVV <mvvproject@gmail.com>

library IEEE; 
use IEEE.std_logic_1164.all; 
use IEEE.numeric_std.ALL;
use IEEE.std_logic_unsigned.all;

--library type;
--use work.types.all; --свои типы данных для массива

entity vga_zx is port (
	I_CLK		: in std_logic; --синхросигнал clk_vga
	I_CLKEN		: in std_logic;
	I_DATA		: in std_logic_vector(7 downto 0);--данные из памяти vram для отображения
	I_DATA_SDRAM_ESCR		: in std_logic_vector(7 downto 0);--данные из памяти sdram для отображения
	I_DATA_ESCR_OK	: in std_logic;--флаг что данные из памяти sdram для отображения готовы
	
--	I_ESCR_PORT_ARRAY : in escr_port_array;
	
	I_ESCR_PORT_00	: in std_logic_vector(7 downto 0); --значение порт
	
	I_ESCR_PORT_03	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_04	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_05	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_06	: in std_logic_vector(7 downto 0); --значение порт
	
	I_ESCR_PORT_10	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_11	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_12	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_13	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_14	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_15	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_16	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_17	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_18	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_19	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_1f	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_20	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_21	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_22	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_23	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_24	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_25	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_26	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_27	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_28	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_29	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_2f	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_30	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_31	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_32	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_33	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_34	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_35	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_36	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_37	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_38	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_39	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_3f	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_40	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_41	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_42	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_43	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_44	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_45	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_46	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_47	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_48	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_49	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_4f	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_50	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_51	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_52	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_53	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_54	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_55	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_56	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_57	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_58	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_59	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_5f	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_60	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_61	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_62	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_63	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_64	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_65	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_66	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_67	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_68	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_69	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6b	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6c	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6d	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6e	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_6f	: in std_logic_vector(7 downto 0); --значение порт
	
	I_ESCR_PORT_80	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_81	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_82	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_83	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_84	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_85	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_86	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_87	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_88	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_89	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_8a	: in std_logic_vector(7 downto 0); --значение порт
	I_ESCR_PORT_8b	: in std_logic_vector(7 downto 0); --значение порт

	I_ESCR_SDRAM_SCR	: in std_logic; --флаг чтения/записи в память sdram
	O_ADDR_VRAM_ESCR_WR	: out std_logic_vector(14 downto 0); --адрес для записи память vram_escr
	O_ADDR_VRAM_ESCR_RD	: out std_logic_vector(14 downto 0); --адрес для чтения память vram_escr
--	O_ADDR_VRAM_ESCR_RD2	: out std_logic_vector(12 downto 0); --адрес для чтения память vram_escr
--	O_ADDR_VRAM_ESCR_RD3	: out std_logic_vector(12 downto 0); --адрес для чтения память vram_escr
	O_ADDR_VRAM_SPR00_RD	: out std_logic_vector(9 downto 0); --адрес для чтения память vram_escr
	O_ADDR_VRAM_SPR01_RD	: out std_logic_vector(9 downto 0); --адрес для чтения память vram_escr
--	O_VRAM_WR_ESCR 	: out std_logic; --разрешение записи в память vram_escr
	I_DATA_VRAM_ESCR 		: in std_logic_vector(7 downto 0); --данные из памяти vram_escr
--	I_DATA_VRAM_ESCR2 		: in std_logic_vector(7 downto 0); --данные из памяти vram_escr
--	I_DATA_VRAM_ESCR3 		: in std_logic_vector(7 downto 0); --данные из памяти vram_escr
	I_DATA_VRAM_SPR00 		: in std_logic_vector(7 downto 0); --данные из памяти vram_escr spr00
	I_DATA_VRAM_SPR01 		: in std_logic_vector(7 downto 0); --данные из памяти vram_escr spr00
	I_CLK_SDR	: in std_logic; --синхросигнал памяти sdram
	I_BORDER	: in std_logic_vector(2 downto 0);	-- Биты D0..D2 порта xxFE определяют цвет бордюра
	I_HCNT		: in std_logic_vector(9 downto 0);
	I_VCNT		: in std_logic_vector(9 downto 0);
	I_BLANK		: in std_logic;
	I_FLASH		: in std_logic;				-- скорость мерцания курсора 1.875Гц
	O_ADDR		: out std_logic_vector(12 downto 0);--адрес чтения из памяти vram
	O_ADDR_SDRAM_ESCR		: out std_logic_vector(24 downto 0);--адрес чтения из памяти sdram
	O_SDR_RD 	: out std_logic; --разрешение чтения sdram
	O_PAPER		: out std_logic;
	O_RED		: out std_logic_vector(7 downto 0);	-- Red
	O_GREEN		: out std_logic_vector(7 downto 0);	-- Green
	O_BLUE		: out std_logic_vector(7 downto 0));	-- Blue
end entity;

architecture rtl of vga_zx is

-- ZX-Spectum screen
	constant spec_border_left	: natural :=  30;
	constant spec_screen_h		: natural := 256;
	constant spec_border_right	: natural :=  32;

	constant spec_border_top	: natural :=  24;
	constant spec_screen_v		: natural := 192;
	constant spec_border_bot	: natural :=  24;
	constant h_sync_on		: integer := 655;	-- h_visible_area + h_front_porch - 1 = 655

---------------------------------------------------------------------------------------	
	signal spec_h_count_reg		: std_logic_vector(9 downto 0);--счётчик горизонтальный
	signal spec_h_count_reg1	: std_logic_vector(9 downto 0);--счётчик горизонтальный
	signal spec_h_count_reg2	: std_logic_vector(9 downto 0);--счётчик горизонтальный
	signal spec_v_count_reg		: std_logic_vector(9 downto 0);--счётчик вертикальный
	signal spec_v_count_reg1		: std_logic_vector(9 downto 0);--счётчик вертикальный
	signal spec_v_count_reg2		: std_logic_vector(9 downto 0);--счётчик вертикальный
--	signal spec_h_count_reg_escr		: std_logic_vector(9 downto 0);--счётчик горизонтальный
--	signal spec_v_count_reg_escr		: std_logic_vector(9 downto 0);--счётчик вертикальный

	signal paper			: std_logic;--флаг что сейчас рисуем бумагу
	signal pixel			: std_logic;--текущий пиксель
	signal paper1			: std_logic;
	signal vid_reg			: std_logic_vector(7 downto 0);--временный регистр данных пикселей
	signal escr_vid_reg			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal escr_vid_reg0			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal escr_vid_reg1			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal escr_vid_reg2			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal escr_vid_reg3			: std_logic_vector(7 downto 0);--временный регистр данных изо
--	signal escr_vid_reg4			: std_logic_vector(7 downto 0);--временный регистр данных изо
--	signal escr_vid_reg5			: std_logic_vector(7 downto 0);--временный регистр данных изо
--	signal escr_vid_reg6			: std_logic_vector(7 downto 0);--временный регистр данных изо
--	signal escr_vid_reg7			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr00_vid_reg			: std_logic_vector(7 downto 0);--временный регистр данных изо	
	signal spr00_vid_reg0			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr00_vid_reg1			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr00_vid_reg2			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr00_vid_reg3			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr01_vid_reg			: std_logic_vector(7 downto 0);--временный регистр данных изо	
	signal spr01_vid_reg0			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr01_vid_reg1			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr01_vid_reg2			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal spr01_vid_reg3			: std_logic_vector(7 downto 0);--временный регистр данных изо
	signal pixel_reg		: std_logic_vector(7 downto 0);--временный регистр данных пикселей
	signal attr_reg			: std_logic_vector(7 downto 0);--временный регистр данных атрибутов
	signal vga_rgb			: std_logic_vector(8 downto 0);--временный регистр текущих цветов пикселя общий
--	signal vga_rgb_zx			: std_logic_vector(8 downto 0);--временный регистр текущих цветов пикселя zx
	signal addr_reg			: std_logic_vector(12 downto 0);
	signal escr_addr_reg			: std_logic_vector(24 downto 0);--временный регистр адреса в памяти
	signal sdr_rd_reg : std_logic; --разрешение чтения sdram временный регистр
--	signal addr_vram_escr_wr_reg : std_logic_vector(14 downto 0);
	signal addr_vram_escr_rd_reg : std_logic_vector(14 downto 0);
	signal addr_vram_spr00_rd_reg : std_logic_vector(9 downto 0);
	signal addr_vram_spr00_rd_reg_x : std_logic_vector(8 downto 0);
	signal addr_vram_spr00_rd_reg_y : std_logic_vector(8 downto 0);
	signal addr_vram_spr01_rd_reg : std_logic_vector(9 downto 0);
	signal addr_vram_spr01_rd_reg_x : std_logic_vector(8 downto 0);
	signal addr_vram_spr01_rd_reg_y : std_logic_vector(8 downto 0);
	signal vram_wr_escr_reg : std_logic;
--	signal escr_pal_index : std_logic_vector(127 downto 0); --все палитры вместе 16*8 бит
--	signal escr_vid_reg1_tmp	: natural :=0;
	signal red_com			: std_logic_vector(7 downto 0);--временный регистр текущих цветов общий
	signal green_com			: std_logic_vector(7 downto 0);--временный регистр текущих цветов общий 
	signal blue_com			: std_logic_vector(7 downto 0);--временный регистр текущих цветов общий 
	
	signal red_scr0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	
	signal red_scr1_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr1_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr1_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal red_scr1_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr1_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr1_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	
	signal red_scr2_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr2_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr2_0			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal red_scr2_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr2_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr2_1			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal red_scr2_2			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal green_scr2_2			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	signal blue_scr2_2			: std_logic_vector(7 downto 0);--временный регистр текущих цветов пикселя
	
	signal color_index		: std_logic_vector(7 downto 0);--текущий номер цвета
	signal color_index_spr00		: std_logic_vector(7 downto 0);--текущий номер цвета
	signal color_index_spr01		: std_logic_vector(7 downto 0);--текущий номер цвета
	
begin

process (I_CLK, I_CLKEN, I_HCNT, I_VCNT)
begin
	if (I_CLK'event and I_CLK = '1' and I_CLKEN = '1') then
		--счётчик h экрана 0
		if (I_HCNT = spec_border_left * 2) then
			spec_h_count_reg <= (others => '0'); --начинаем горизонтальный отсчёт слева после бордюра
		else
			spec_h_count_reg <= spec_h_count_reg + 1; --шагнуть вправо
		end if;
		--счётчик v экрана 0
		if (I_HCNT = h_sync_on) then
			if (I_VCNT = spec_border_top * 2) then
				spec_v_count_reg <= (others => '0'); --начинаем вертикальный отсчёт сверху после бордюра
			else
				spec_v_count_reg <= spec_v_count_reg + 1; --шагнуть вниз
			end if;
		end if;
	


	
		--счётчик h экрана 1
		if (I_HCNT = (spec_border_left * 2) - 16) then --подгонка (кратно 2м!) под позицию первого пикселя, + вправо
			spec_h_count_reg1 <= ("0" & I_ESCR_PORT_03 & "0") - 16; --начинаем горизонтальный отсчёт с учётом скрола, и заранее до 0 пикселя
		else
			spec_h_count_reg1 <= spec_h_count_reg1 + 1; --шагнуть вправо
		end if;
		
		--счётчик v экрана 1
		if (I_HCNT = h_sync_on) then
			if (I_VCNT = spec_border_top * 2) then
				spec_v_count_reg1 <= "0" & I_ESCR_PORT_04 & "0"; --начинаем вертикальный отсчёт сверху с учётом скрола
			else
				if spec_v_count_reg1 >= (spec_screen_v * 2) then
						spec_v_count_reg1 <= (others => '0'); 
					else
						spec_v_count_reg1 <= spec_v_count_reg1 + 1; --шагнуть вниз
				end if;
			end if;
		end if;

		
		

	
		--счётчик h экрана 2 спрайты
		if (I_HCNT = 0) then --подгонка (кратно 2м!) под позицию первого пикселя, + вправо
			spec_h_count_reg2 <= (others => '0'); --начинаем горизонтальный отсчёт
		else
			spec_h_count_reg2 <= spec_h_count_reg2 + 1; --шагнуть вправо
		end if;
		
		--счётчик v экрана 2
		if (I_HCNT = h_sync_on) then
			if (I_VCNT = 0) then
				spec_v_count_reg2 <= (others => '0'); --начинаем вертикальный отсчёт сверху 
			else
				if spec_v_count_reg2 >= ((spec_screen_v * 2) + (spec_border_top * 2)) then
						spec_v_count_reg2 <= (others => '0'); --не ниже видимой границы
					else
						spec_v_count_reg2 <= spec_v_count_reg2 + 1; --шагнуть вниз
				end if;
			end if;
		end if;
	


	
		
		--обработка стандартного экрана screen0 (слой 0)
		if (I_ESCR_PORT_00(1 downto 0) = "00") then --когда выключен бит 0
		case spec_h_count_reg(3 downto 1) is --на 1 пиксель два такта. отбрасываем нулевой бит
			when "000" => --0
				pixel <= pixel_reg(6); --берём 6й бит. Почему он первый?
				
			when "001" => --1
				pixel <= pixel_reg(5);
				
			when "010" => --2
				pixel <= pixel_reg(4);
	
			when "011" => --3
				pixel <= pixel_reg(3);
				
			when "100" => --4
				pixel <= pixel_reg(2);
				addr_reg <= spec_v_count_reg(8 downto 7) & spec_v_count_reg(3 downto 1) & spec_v_count_reg(6 downto 4) & spec_h_count_reg(8 downto 4); --готовим адрес пикселя
				
			when "101" => --5
				pixel <= pixel_reg(1); 
				vid_reg <= I_DATA; --берём байт пикселей zx из памяти vram

			when "110" => --6
				pixel <= pixel_reg(0); --правый пиксель знакоместа zx
				addr_reg <= "110" & spec_v_count_reg(8 downto 4) & spec_h_count_reg(8 downto 4); --готовим адрес атрибута?

			when "111" => --7
				pixel <= vid_reg(7); --левый пиксель, тут начало
				pixel_reg <= vid_reg; --сохранить байт пикселей
				attr_reg <= I_DATA; --берём байт атрибута zx
		
				paper1 <= paper;
				
			when others => null; --O_SDR_RD <= '0'
		end case;
		end if;
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
		
			--обработка экрана screen1, 256 цветов (слой 1)
		if (I_ESCR_PORT_00(3 downto 2) = "01") then --когда включен бит
		case spec_h_count_reg(3 downto 1) is --на 1 пиксель два такта. отбрасываем нулевой бит
			when "000" => --0

					escr_vid_reg3 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg0(7 downto 4); --номер цвета
						case escr_vid_reg0(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg0(3 downto 0); --номер цвета
						case escr_vid_reg0(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;					
					end if;
			
				
			when "001" => --1
				
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr
--					escr_vid_reg7 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg0(3 downto 0); --номер цвета
						case escr_vid_reg0(3 downto 0) is --левый пиксель
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg1(7 downto 4); --номер цвета
						case escr_vid_reg1(7 downto 4) is --левый пиксель
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;

			
			when "010" => --2
	
					escr_vid_reg0 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg1(7 downto 4); --номер цвета
						case escr_vid_reg1(7 downto 4) is --правый пиксель
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg1(3 downto 0); --номер цвета
							case escr_vid_reg1(3 downto 0) is --правый пиксель
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;
				
				
			
			when "011" => --3
	
				addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg1(3 downto 0); --номер цвета
						case escr_vid_reg1(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg2(7 downto 4); --номер цвета
						case escr_vid_reg2(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;
					

			
			when "100" => --4
				
					escr_vid_reg1 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg2(7 downto 4); --номер цвета
						case escr_vid_reg2(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg2(3 downto 0); --номер цвета
						case escr_vid_reg2(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;
					
					
			
			when "101" => --5
		
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg2(3 downto 0); --номер цвета
						case escr_vid_reg2(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg3(7 downto 4); --номер цвета
						case escr_vid_reg3(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;

						
			
			when "110" => --6
	
					escr_vid_reg2 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg3(7 downto 4); --номер цвета
						case escr_vid_reg3(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg3(3 downto 0); --номер цвета
						case escr_vid_reg3(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;
			

			
			when "111" => --7
	
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg3(3 downto 0); --номер цвета
						case escr_vid_reg3(3 downto 0) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg0(7 downto 4); --номер цвета
						case escr_vid_reg0(7 downto 4) is
							when X"0" =>
								escr_vid_reg <= I_ESCR_PORT_10;
							when X"1" =>
								escr_vid_reg <= I_ESCR_PORT_11;
							when X"2" =>
								escr_vid_reg <= I_ESCR_PORT_12;
							when X"3" =>
								escr_vid_reg <= I_ESCR_PORT_13;
							when X"4" =>
								escr_vid_reg <= I_ESCR_PORT_14;
							when X"5" =>
								escr_vid_reg <= I_ESCR_PORT_15;
							when X"6" =>
								escr_vid_reg <= I_ESCR_PORT_16;
							when X"7" =>
								escr_vid_reg <= I_ESCR_PORT_17;
							when X"8" =>
								escr_vid_reg <= I_ESCR_PORT_18;
							when X"9" =>
								escr_vid_reg <= I_ESCR_PORT_19;
							when X"a" =>
								escr_vid_reg <= I_ESCR_PORT_1a;
							when X"b" =>
								escr_vid_reg <= I_ESCR_PORT_1b;
							when X"c" =>
								escr_vid_reg <= I_ESCR_PORT_1c;
							when X"d" =>
								escr_vid_reg <= I_ESCR_PORT_1d;
							when X"e" =>
								escr_vid_reg <= I_ESCR_PORT_1e;
							when X"f" =>
								escr_vid_reg <= I_ESCR_PORT_1f;
						end case;
					end if;
					
			when others => null; --O_SDR_RD <= '0'
		end case;
		else
			escr_vid_reg <= (others => '0');
		end if;
		
		
	

	
	
	
	
	

	
	
	
	
	
	
	
	
	
	


			--обработка экрана screen1, 16млн цветов
		if (I_ESCR_PORT_00(3 downto 2) = "10") then --когда включен бит 2
		case spec_h_count_reg(3 downto 1) is --на 1 пиксель два такта. отбрасываем нулевой бит
			when "000" => --0

					escr_vid_reg3 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg0(7 downto 4); --номер цвета
						case escr_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg0(3 downto 0); --номер цвета
						case escr_vid_reg0(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;					
					end if;
			
				
			when "001" => --1
				
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr
--					escr_vid_reg7 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg0(3 downto 0); --номер цвета
						case escr_vid_reg0(3 downto 0) is --левый пиксель
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg1(7 downto 4); --номер цвета
						case escr_vid_reg1(7 downto 4) is --левый пиксель
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;

			
			when "010" => --2
	
					escr_vid_reg0 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg1(7 downto 4); --номер цвета
						case escr_vid_reg1(7 downto 4) is --правый пиксель
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg1(3 downto 0); --номер цвета
							case escr_vid_reg1(3 downto 0) is --правый пиксель
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;
				
				
			
			when "011" => --3
	
				addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg1(3 downto 0); --номер цвета
						case escr_vid_reg1(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg2(7 downto 4); --номер цвета
						case escr_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;
					

			
			when "100" => --4
				
					escr_vid_reg1 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg2(7 downto 4); --номер цвета
						case escr_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg2(3 downto 0); --номер цвета
						case escr_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;
					
					
			
			when "101" => --5
		
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg2(3 downto 0); --номер цвета
						case escr_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg3(7 downto 4); --номер цвета
						case escr_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;

						
			
			when "110" => --6
	
					escr_vid_reg2 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg3(7 downto 4); --номер цвета
						case escr_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg3(3 downto 0); --номер цвета
						case escr_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;
			

			
			when "111" => --7
	
					addr_vram_escr_rd_reg <= spec_v_count_reg1 (8 downto 1) & spec_h_count_reg1(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_03(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index <= "0000" & escr_vid_reg3(3 downto 0); --номер цвета
						case escr_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					else
						color_index <= "0000" & escr_vid_reg0(7 downto 4); --номер цвета
						case escr_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr1_1 <= I_ESCR_PORT_10;
								green_scr1_1 <= I_ESCR_PORT_11;
								blue_scr1_1 <= I_ESCR_PORT_12;
							when X"1" =>
								red_scr1_1 <= I_ESCR_PORT_13;
								green_scr1_1 <= I_ESCR_PORT_14;
								blue_scr1_1 <= I_ESCR_PORT_15;
							when X"2" =>
								red_scr1_1 <= I_ESCR_PORT_16;
								green_scr1_1 <= I_ESCR_PORT_17;
								blue_scr1_1 <= I_ESCR_PORT_18;
							when X"3" =>
								red_scr1_1 <= I_ESCR_PORT_19;
								green_scr1_1 <= I_ESCR_PORT_1a;
								blue_scr1_1 <= I_ESCR_PORT_1b;
							when X"4" =>
								red_scr1_1 <= I_ESCR_PORT_1c;
								green_scr1_1 <= I_ESCR_PORT_1d;
								blue_scr1_1 <= I_ESCR_PORT_1e;
							when X"5" =>
								red_scr1_1 <= I_ESCR_PORT_1f;
								green_scr1_1 <= I_ESCR_PORT_20;
								blue_scr1_1 <= I_ESCR_PORT_21;
							when X"6" =>
								red_scr1_1 <= I_ESCR_PORT_22;
								green_scr1_1 <= I_ESCR_PORT_23;
								blue_scr1_1 <= I_ESCR_PORT_24;
							when X"7" =>
								red_scr1_1 <= I_ESCR_PORT_25;
								green_scr1_1 <= I_ESCR_PORT_26;
								blue_scr1_1 <= I_ESCR_PORT_27;
							when X"8" =>
								red_scr1_1 <= I_ESCR_PORT_28;
								green_scr1_1 <= I_ESCR_PORT_29;
								blue_scr1_1 <= I_ESCR_PORT_2a;
							when X"9" =>
								red_scr1_1 <= I_ESCR_PORT_2b;
								green_scr1_1 <= I_ESCR_PORT_2c;
								blue_scr1_1 <= I_ESCR_PORT_2d;
							when X"a" =>
								red_scr1_1 <= I_ESCR_PORT_2e;
								green_scr1_1 <= I_ESCR_PORT_2f;
								blue_scr1_1 <= I_ESCR_PORT_30;
							when X"b" =>
								red_scr1_1 <= I_ESCR_PORT_31;
								green_scr1_1 <= I_ESCR_PORT_32;
								blue_scr1_1 <= I_ESCR_PORT_33;
							when X"c" =>
								red_scr1_1 <= I_ESCR_PORT_34;
								green_scr1_1 <= I_ESCR_PORT_35;
								blue_scr1_1 <= I_ESCR_PORT_36;
							when X"d" =>
								red_scr1_1 <= I_ESCR_PORT_37;
								green_scr1_1 <= I_ESCR_PORT_38;
								blue_scr1_1 <= I_ESCR_PORT_39;
							when X"e" =>
								red_scr1_1 <= I_ESCR_PORT_3a;
								green_scr1_1 <= I_ESCR_PORT_3b;
								blue_scr1_1 <= I_ESCR_PORT_3c;
							when X"f" =>
								red_scr1_1 <= I_ESCR_PORT_3d;
								green_scr1_1 <= I_ESCR_PORT_3e;
								blue_scr1_1 <= I_ESCR_PORT_3f;
						end case;
					end if;
					
			when others => null; --O_SDR_RD <= '0'
		end case;
		else 
			red_scr1_1 <= (others => '0');
			green_scr1_1 <= (others => '0');
			blue_scr1_1 <= (others => '0');
		end if;


					
					
					
					
	


















	
					
					
					
					
					
			--обработка экрана sprite0 (слой 2), 16млн цветов -- спрайт 00
		if (I_ESCR_PORT_00(4 downto 4) = "1" and I_ESCR_PORT_80(0 downto 0) = "1") then --когда включен бит 

			if (spec_h_count_reg2 (9 downto 1) >= (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)) and spec_h_count_reg2 (9 downto 1) < ((I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)) + 32)
				and spec_v_count_reg2 (9 downto 1) >= (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0)) and spec_v_count_reg2 (9 downto 1) < ((I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0)) + 64)) then --если текущие координаты попали на спрайт
			
--				addr_vram_spr00_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0));
--				addr_vram_spr00_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)); --вычислить адрес байта escr
--				addr_vram_spr00_rd_reg <= addr_vram_spr00_rd_reg_y(5 downto 0) & addr_vram_spr00_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
--			

				case spec_h_count_reg(3 downto 1) is --на 1 пиксель два такта. отбрасываем нулевой бит
					when "000" => --0

					spr00_vid_reg3 <= I_DATA_VRAM_SPR00; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от x какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg0(7 downto 4); --номер цвета
						case spr00_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg0(3 downto 0); --номер цвета
						case spr00_vid_reg0(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;					
					end if;
			
				
			when "001" => --1
				
				addr_vram_spr00_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0));
				addr_vram_spr00_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr00_rd_reg <= addr_vram_spr00_rd_reg_y(5 downto 0) & addr_vram_spr00_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
			
					--addr_vram_spr00_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr
--					spr00_vid_reg7 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg0(3 downto 0); --номер цвета
						case spr00_vid_reg0(3 downto 0) is --левый пиксель
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg1(7 downto 4); --номер цвета
						case spr00_vid_reg1(7 downto 4) is --левый пиксель
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;

			
			when "010" => --2
	
					spr00_vid_reg0 <= I_DATA_VRAM_SPR00; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg1(7 downto 4); --номер цвета
						case spr00_vid_reg1(7 downto 4) is --правый пиксель
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg1(3 downto 0); --номер цвета
							case spr00_vid_reg1(3 downto 0) is --правый пиксель
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;
				
				
			
			when "011" => --3
	
				addr_vram_spr00_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0));
				addr_vram_spr00_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr00_rd_reg <= addr_vram_spr00_rd_reg_y(5 downto 0) & addr_vram_spr00_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
				
				--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg1(3 downto 0); --номер цвета
						case spr00_vid_reg1(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg2(7 downto 4); --номер цвета
						case spr00_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;
					

			
			when "100" => --4
				
					spr00_vid_reg1 <= I_DATA_VRAM_SPR00; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg2(7 downto 4); --номер цвета
						case spr00_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg2(3 downto 0); --номер цвета
						case spr00_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;
					
					
			
			when "101" => --5
		
				addr_vram_spr00_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0));
				addr_vram_spr00_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr00_rd_reg <= addr_vram_spr00_rd_reg_y(5 downto 0) & addr_vram_spr00_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
			
					--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg2(3 downto 0); --номер цвета
						case spr00_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg3(7 downto 4); --номер цвета
						case spr00_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;

						
			
			when "110" => --6
	
					spr00_vid_reg2 <= I_DATA_VRAM_SPR00; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg3(7 downto 4); --номер цвета
						case spr00_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg3(3 downto 0); --номер цвета
						case spr00_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;
			

			
			when "111" => --7
	
				addr_vram_spr00_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_84 (0 downto 0) & I_ESCR_PORT_83 (7 downto 0));
				addr_vram_spr00_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_82 (0 downto 0) & I_ESCR_PORT_81 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr00_rd_reg <= addr_vram_spr00_rd_reg_y(5 downto 0) & addr_vram_spr00_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
			
					--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_81(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr00 <= "0000" & spr00_vid_reg3(3 downto 0); --номер цвета
						case spr00_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr00 <= "0000" & spr00_vid_reg0(7 downto 4); --номер цвета
						case spr00_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr2_1 <= I_ESCR_PORT_40;
								green_scr2_1 <= I_ESCR_PORT_41;
								blue_scr2_1 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_1 <= I_ESCR_PORT_43;
								green_scr2_1 <= I_ESCR_PORT_44;
								blue_scr2_1 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_1 <= I_ESCR_PORT_46;
								green_scr2_1 <= I_ESCR_PORT_47;
								blue_scr2_1 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_1 <= I_ESCR_PORT_49;
								green_scr2_1 <= I_ESCR_PORT_4a;
								blue_scr2_1 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_1 <= I_ESCR_PORT_4c;
								green_scr2_1 <= I_ESCR_PORT_4d;
								blue_scr2_1 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_1 <= I_ESCR_PORT_4f;
								green_scr2_1 <= I_ESCR_PORT_50;
								blue_scr2_1 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_1 <= I_ESCR_PORT_52;
								green_scr2_1 <= I_ESCR_PORT_53;
								blue_scr2_1 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_1 <= I_ESCR_PORT_55;
								green_scr2_1 <= I_ESCR_PORT_56;
								blue_scr2_1 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_1 <= I_ESCR_PORT_58;
								green_scr2_1 <= I_ESCR_PORT_59;
								blue_scr2_1 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_1 <= I_ESCR_PORT_5b;
								green_scr2_1 <= I_ESCR_PORT_5c;
								blue_scr2_1 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_1 <= I_ESCR_PORT_5e;
								green_scr2_1 <= I_ESCR_PORT_5f;
								blue_scr2_1 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_1 <= I_ESCR_PORT_61;
								green_scr2_1 <= I_ESCR_PORT_62;
								blue_scr2_1 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_1 <= I_ESCR_PORT_64;
								green_scr2_1 <= I_ESCR_PORT_65;
								blue_scr2_1 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_1 <= I_ESCR_PORT_67;
								green_scr2_1 <= I_ESCR_PORT_68;
								blue_scr2_1 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_1 <= I_ESCR_PORT_6a;
								green_scr2_1 <= I_ESCR_PORT_6b;
								blue_scr2_1 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_1 <= I_ESCR_PORT_6d;
								green_scr2_1 <= I_ESCR_PORT_6e;
								blue_scr2_1 <= I_ESCR_PORT_6f;
						end case;
					end if;
					

					when others => null; --O_SDR_RD <= '0'
					end case;
				
				else
					red_scr2_1 <= (others => '0');
					green_scr2_1 <= (others => '0');
					blue_scr2_1 <= (others => '0');
				end if;
			else
				red_scr2_1 <= (others => '0');
				green_scr2_1 <= (others => '0');
				blue_scr2_1 <= (others => '0');
			end if;
				
				
					
					
					
					
					
					
					
					
					
					
	




	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	






			--обработка экрана sprite0 (слой 2), 16млн цветов -- спрайт 01
		if (I_ESCR_PORT_00(4 downto 4) = "1" and I_ESCR_PORT_85(0 downto 0) = "1") then --когда включен бит 

			if (spec_h_count_reg2 (9 downto 1) >= (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)) and spec_h_count_reg2 (9 downto 1) < ((I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)) + 32)
				and spec_v_count_reg2 (9 downto 1) >= (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0)) and spec_v_count_reg2 (9 downto 1) < ((I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0)) + 64)) then --если текущие координаты попали на спрайт
			
--				addr_vram_spr01_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0));
--				addr_vram_spr01_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)); --вычислить адрес байта escr
--				addr_vram_spr01_rd_reg <= addr_vram_spr01_rd_reg_y(5 downto 0) & addr_vram_spr01_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
--				
				case spec_h_count_reg(3 downto 1) is --на 1 пиксель два такта. отбрасываем нулевой бит
					when "000" => --0

					spr01_vid_reg3 <= I_DATA_VRAM_spr01; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от x какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg0(7 downto 4); --номер цвета
						case spr01_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg0(3 downto 0); --номер цвета
						case spr01_vid_reg0(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;					
					end if;
			
				
			when "001" => --1
				
				addr_vram_spr01_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0));
				addr_vram_spr01_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr01_rd_reg <= addr_vram_spr01_rd_reg_y(5 downto 0) & addr_vram_spr01_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
				
					--addr_vram_spr01_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr
--					spr01_vid_reg7 <= I_DATA_VRAM_ESCR; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg0(3 downto 0); --номер цвета
						case spr01_vid_reg0(3 downto 0) is --левый пиксель
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg1(7 downto 4); --номер цвета
						case spr01_vid_reg1(7 downto 4) is --левый пиксель
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;

			
			when "010" => --2
	
					spr01_vid_reg0 <= I_DATA_VRAM_spr01; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg1(7 downto 4); --номер цвета
						case spr01_vid_reg1(7 downto 4) is --правый пиксель
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg1(3 downto 0); --номер цвета
							case spr01_vid_reg1(3 downto 0) is --правый пиксель
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;
				
				
			
			when "011" => --3
	
				addr_vram_spr01_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0));
				addr_vram_spr01_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr01_rd_reg <= addr_vram_spr01_rd_reg_y(5 downto 0) & addr_vram_spr01_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
					
				--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg1(3 downto 0); --номер цвета
						case spr01_vid_reg1(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg2(7 downto 4); --номер цвета
						case spr01_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;
					

			
			when "100" => --4
				
					spr01_vid_reg1 <= I_DATA_VRAM_spr01; --взять байт из памяти vram_escr
					
					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg2(7 downto 4); --номер цвета
						case spr01_vid_reg2(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg2(3 downto 0); --номер цвета
						case spr01_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;
					
					
			
			when "101" => --5
		
				addr_vram_spr01_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0));
				addr_vram_spr01_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr01_rd_reg <= addr_vram_spr01_rd_reg_y(5 downto 0) & addr_vram_spr01_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
				
					--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg2(3 downto 0); --номер цвета
						case spr01_vid_reg2(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg3(7 downto 4); --номер цвета
						case spr01_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;

						
			
			when "110" => --6
	
					spr01_vid_reg2 <= I_DATA_VRAM_spr01; --взять байт из памяти vram_escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg3(7 downto 4); --номер цвета
						case spr01_vid_reg3(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg3(3 downto 0); --номер цвета
						case spr01_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;
			

			
			when "111" => --7
	
				addr_vram_spr01_rd_reg_y <= spec_v_count_reg2 (9 downto 1) - (I_ESCR_PORT_89 (0 downto 0) & I_ESCR_PORT_88 (7 downto 0));
				addr_vram_spr01_rd_reg_x <= spec_h_count_reg2(9 downto 1) - (I_ESCR_PORT_87 (0 downto 0) & I_ESCR_PORT_86 (7 downto 0)); --вычислить адрес байта escr
				addr_vram_spr01_rd_reg <= addr_vram_spr01_rd_reg_y(5 downto 0) & addr_vram_spr01_rd_reg_x(4 downto 1); -- y 6 bit + x 4 bit = 10 bit, 
				
					--addr_vram_escr_rd_reg <= spec_v_count_reg2 (8 downto 1) & spec_h_count_reg2(8 downto 2); --вычислить адрес байта escr

					if (I_ESCR_PORT_86(0) = '1') then --зависит от порта прокрутки какую половинку байта брать
						color_index_spr01 <= "0000" & spr01_vid_reg3(3 downto 0); --номер цвета
						case spr01_vid_reg3(3 downto 0) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					else
						color_index_spr01 <= "0000" & spr01_vid_reg0(7 downto 4); --номер цвета
						case spr01_vid_reg0(7 downto 4) is
							when X"0" =>
								red_scr2_2 <= I_ESCR_PORT_40;
								green_scr2_2 <= I_ESCR_PORT_41;
								blue_scr2_2 <= I_ESCR_PORT_42;
							when X"1" =>
								red_scr2_2 <= I_ESCR_PORT_43;
								green_scr2_2 <= I_ESCR_PORT_44;
								blue_scr2_2 <= I_ESCR_PORT_45;
							when X"2" =>
								red_scr2_2 <= I_ESCR_PORT_46;
								green_scr2_2 <= I_ESCR_PORT_47;
								blue_scr2_2 <= I_ESCR_PORT_48;
							when X"3" =>
								red_scr2_2 <= I_ESCR_PORT_49;
								green_scr2_2 <= I_ESCR_PORT_4a;
								blue_scr2_2 <= I_ESCR_PORT_4b;
							when X"4" =>
								red_scr2_2 <= I_ESCR_PORT_4c;
								green_scr2_2 <= I_ESCR_PORT_4d;
								blue_scr2_2 <= I_ESCR_PORT_4e;
							when X"5" =>
								red_scr2_2 <= I_ESCR_PORT_4f;
								green_scr2_2 <= I_ESCR_PORT_50;
								blue_scr2_2 <= I_ESCR_PORT_51;
							when X"6" =>
								red_scr2_2 <= I_ESCR_PORT_52;
								green_scr2_2 <= I_ESCR_PORT_53;
								blue_scr2_2 <= I_ESCR_PORT_54;
							when X"7" =>
								red_scr2_2 <= I_ESCR_PORT_55;
								green_scr2_2 <= I_ESCR_PORT_56;
								blue_scr2_2 <= I_ESCR_PORT_57;
							when X"8" =>
								red_scr2_2 <= I_ESCR_PORT_58;
								green_scr2_2 <= I_ESCR_PORT_59;
								blue_scr2_2 <= I_ESCR_PORT_5a;
							when X"9" =>
								red_scr2_2 <= I_ESCR_PORT_5b;
								green_scr2_2 <= I_ESCR_PORT_5c;
								blue_scr2_2 <= I_ESCR_PORT_5d;
							when X"a" =>
								red_scr2_2 <= I_ESCR_PORT_5e;
								green_scr2_2 <= I_ESCR_PORT_5f;
								blue_scr2_2 <= I_ESCR_PORT_60;
							when X"b" =>
								red_scr2_2 <= I_ESCR_PORT_61;
								green_scr2_2 <= I_ESCR_PORT_62;
								blue_scr2_2 <= I_ESCR_PORT_63;
							when X"c" =>
								red_scr2_2 <= I_ESCR_PORT_64;
								green_scr2_2 <= I_ESCR_PORT_65;
								blue_scr2_2 <= I_ESCR_PORT_66;
							when X"d" =>
								red_scr2_2 <= I_ESCR_PORT_67;
								green_scr2_2 <= I_ESCR_PORT_68;
								blue_scr2_2 <= I_ESCR_PORT_69;
							when X"e" =>
								red_scr2_2 <= I_ESCR_PORT_6a;
								green_scr2_2 <= I_ESCR_PORT_6b;
								blue_scr2_2 <= I_ESCR_PORT_6c;
							when X"f" =>
								red_scr2_2 <= I_ESCR_PORT_6d;
								green_scr2_2 <= I_ESCR_PORT_6e;
								blue_scr2_2 <= I_ESCR_PORT_6f;
						end case;
					end if;
					

					when others => null; --O_SDR_RD <= '0'
					end case;
				else
					red_scr2_2 <= (others => '0');
					green_scr2_2 <= (others => '0');
					blue_scr2_2 <= (others => '0');
				end if;
			else
				red_scr2_2 <= (others => '0');
				green_scr2_2 <= (others => '0');
				blue_scr2_2 <= (others => '0');
			end if;

	
					



					
					


	
	
	
	
--формируем цвета стандартного экрана 0 (слой 0)
--цвета zx GRB биты G(2),R(1),B(0), и для бумаги G(5),R(4),B(3)
--на выходе три бита: бит цвета + (яркость (6) and бит цвета) + бит цвета, затем повтор до 8 бит
	if (I_BLANK = '0') then
		if (paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '0') then--цвет paper
			red_scr0 <= attr_reg(4) & (attr_reg(4) and attr_reg(6)) & attr_reg(4) & attr_reg(4) & (attr_reg(4) and attr_reg(6)) & attr_reg(4) & attr_reg(4) & (attr_reg(4) and attr_reg(6)); 
			green_scr0 <= attr_reg(5) & (attr_reg(5) and attr_reg(6)) & attr_reg(5) & attr_reg(5) & (attr_reg(5) and attr_reg(6)) & attr_reg(5) & attr_reg(5) & (attr_reg(5) and attr_reg(6));
			blue_scr0 <=  attr_reg(3) & (attr_reg(3) and attr_reg(6)) & attr_reg(3) & attr_reg(3) & (attr_reg(3) and attr_reg(6)) & attr_reg(3) & attr_reg(3) & (attr_reg(3) and attr_reg(6)); 	
		end if;
		
		if (paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '1') then --цвет ink
			red_scr0 <= attr_reg(1) & (attr_reg(1) and attr_reg(6)) & attr_reg(1) & attr_reg(1) & (attr_reg(1) and attr_reg(6)) & attr_reg(1) & attr_reg(1) & (attr_reg(1) and attr_reg(6));
			green_scr0 <= attr_reg(2) & (attr_reg(2) and attr_reg(6)) & attr_reg(2) & attr_reg(2) & (attr_reg(2) and attr_reg(6)) & attr_reg(2) & attr_reg(2) & (attr_reg(2) and attr_reg(6));
			blue_scr0 <= attr_reg(0) & (attr_reg(0) and attr_reg(6)) & attr_reg(0) & attr_reg(0) & (attr_reg(0) and attr_reg(6)) & attr_reg(0) & attr_reg(0) & (attr_reg(0) and attr_reg(6));
		end if;
		
		if (paper1 = '0') then -- если бордюр
			red_scr0 <= I_BORDER(1) & '0' & I_BORDER(1) & I_BORDER(1) & '0' & I_BORDER(1) & I_BORDER(1) & '0'; 
			green_scr0 <= I_BORDER(2) & '0' & I_BORDER(2) & I_BORDER(2) & '0' & I_BORDER(2) & I_BORDER(2) & '0';
			blue_scr0 <= I_BORDER(0) & '0' & I_BORDER(0) & I_BORDER(0) & '0' & I_BORDER(0) & I_BORDER(0) & '0';
		end if;
	else
		red_scr0 <= (others => '0');
		green_scr0 <= (others => '0');
		blue_scr0 <= (others => '0');
	end if;
		

		
--Сведение слоя 1	
--	if (spec_h_count_reg1(0 downto 0) = "1") then
		if (paper1 = '1' and I_ESCR_PORT_00(3 downto 2) = "01" and color_index /= I_ESCR_PORT_05) then --если включен RGB332
			--выбор экрана 1	
			red_scr1_0 <= escr_vid_reg(7) & escr_vid_reg(6) & escr_vid_reg(5) & escr_vid_reg(7) & escr_vid_reg(6) & escr_vid_reg(5) & escr_vid_reg(7) & escr_vid_reg(6);
			green_scr1_0 <= escr_vid_reg(4) & escr_vid_reg(3) & escr_vid_reg(2) & escr_vid_reg(4) & escr_vid_reg(3) & escr_vid_reg(2) & escr_vid_reg(4) & escr_vid_reg(3);
			blue_scr1_0 <= escr_vid_reg(1) & escr_vid_reg(0) & (escr_vid_reg(1) or escr_vid_reg(0)) & escr_vid_reg(1) & escr_vid_reg(0) & (escr_vid_reg(1) or escr_vid_reg(0)) & escr_vid_reg(1) & escr_vid_reg(0);
		else 
			if (paper1 = '1' and I_ESCR_PORT_00(3 downto 2) = "10" and color_index /= I_ESCR_PORT_05) then --если включен RGB888
				red_scr1_0 <= red_scr1_1;
				green_scr1_0 <= green_scr1_1;
				blue_scr1_0 <= blue_scr1_1;
			else
				red_scr1_0 <= (others => '0');
				green_scr1_0 <= (others => '0');
				blue_scr1_0 <= (others => '0');
			end if;
		end if;
--	end if;





--Сведение слоя 2
		if (paper1 = '1' and I_ESCR_PORT_00(4 downto 4) = "1") then
			if (color_index_spr00 /= I_ESCR_PORT_06 and (red_scr2_1 /= "00000000" or green_scr2_1 /= "00000000" or blue_scr2_1 /= "00000000")) then
				red_scr2_0 <= red_scr2_1; --самый верхний спрайт
				green_scr2_0 <= green_scr2_1;
				blue_scr2_0 <= blue_scr2_1;
			else
				if (color_index_spr01 /= I_ESCR_PORT_06 and (red_scr2_2 /= "00000000" or green_scr2_2 /= "00000000" or blue_scr2_2 /= "00000000")) then
					red_scr2_0 <= red_scr2_2; --ниже
					green_scr2_0 <= green_scr2_2;
					blue_scr2_0 <= blue_scr2_2;
				else
					red_scr2_0 <= (others => '0');
					green_scr2_0 <= (others => '0');
					blue_scr2_0 <= (others => '0');
				end if;
			end if;
		else 
			red_scr2_0 <= (others => '0');
			green_scr2_0 <= (others => '0');
			blue_scr2_0 <= (others => '0');
		end if;	
		
	

	
		
	end if;
end process;

--ограничение бумаги справа и снизу. дальше бордюр
paper <= '1' when (spec_h_count_reg(9 downto 1) < spec_screen_h and spec_v_count_reg(9 downto 1) < spec_screen_v) else '0';





	
		 
		 



--
--vga_rgb_zx <= 	(others => '0') when (I_BLANK = '1') else
--		attr_reg(4) & (attr_reg(4) and attr_reg(6)) & attr_reg(4) & attr_reg(5) & (attr_reg(5) and attr_reg(6)) & attr_reg(5) & attr_reg(3) & (attr_reg(3) and attr_reg(6)) & attr_reg(3) when paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '0' else --цвет paper
--		attr_reg(1) & (attr_reg(1) and attr_reg(6)) & attr_reg(1) & attr_reg(2) & (attr_reg(2) and attr_reg(6)) & attr_reg(2) & attr_reg(0) & (attr_reg(0) and attr_reg(6)) & attr_reg(0) when paper1 = '1' and (pixel xor (I_FLASH and attr_reg(7))) = '1' else --цвет ink
--		I_BORDER(1) & '0' & I_BORDER(1) & I_BORDER(2) & '0' & I_BORDER(2) & I_BORDER(0) & '0' & I_BORDER(0); --иначе бордюр



		







	
	
--vga_rgb <= vga_rgb_zx when (color_index = I_ESCR_PORT_05 or paper1 = '0' or I_ESCR_PORT_00(0) = '0') else 
--	(escr_vid_reg(7) & escr_vid_reg(6) & escr_vid_reg(5) & escr_vid_reg(4) & escr_vid_reg(3) & escr_vid_reg(2) & escr_vid_reg(1) & escr_vid_reg(0) & (escr_vid_reg(1) or escr_vid_reg(0)));	
--	
	
	
	--наложение экранов по порядку
red_com <= red_scr2_0 when (paper1 = '1' and (red_scr2_0 /= "00000000" or green_scr2_0 /= "00000000" or blue_scr2_0 /= "00000000")) 
	else red_scr1_0 when (paper1 = '1' and (red_scr1_0 /= "00000000" or green_scr1_0 /= "00000000" or blue_scr1_0 /= "00000000")) 
	else red_scr0;
green_com <= green_scr2_0 when (paper1 = '1' and (red_scr2_0 /= "00000000" or green_scr2_0 /= "00000000" or blue_scr2_0 /= "00000000")) 
	else green_scr1_0 when (paper1 = '1' and (red_scr1_0 /= "00000000" or green_scr1_0 /= "00000000" or blue_scr1_0 /= "00000000"))
	else green_scr0;
blue_com <= blue_scr2_0 when (paper1 = '1' and (red_scr2_0 /= "00000000" or green_scr2_0 /= "00000000" or blue_scr2_0 /= "00000000")) 
	else blue_scr1_0 when (paper1 = '1' and (red_scr1_0 /= "00000000" or green_scr1_0 /= "00000000" or blue_scr1_0 /= "00000000"))
	else blue_scr0;
	
--red_com <= red_scr0 when (color_index = I_ESCR_PORT_05 or paper1 = '0' or I_ESCR_PORT_00(4 downto 2) = "000") else red_scr1_0;
--green_com <= green_scr0 when (color_index = I_ESCR_PORT_05 or paper1 = '0' or I_ESCR_PORT_00(4 downto 2) = "000") else green_scr1_0;		
--blue_com <= blue_scr0 when (color_index = I_ESCR_PORT_05 or paper1 = '0' or I_ESCR_PORT_00(4 downto 2) = "000") else	blue_scr1_0;	
--escr_vid_reg7 <= 
	

--выходные сигналы
O_ADDR_VRAM_ESCR_RD <= addr_vram_escr_rd_reg;
O_ADDR_VRAM_SPR00_RD <= addr_vram_spr00_rd_reg;
O_ADDR_VRAM_SPR01_RD <= addr_vram_spr01_rd_reg;
--O_ADDR_VRAM_ESCR_WR <= addr_vram_escr_wr_reg;
--O_VRAM_WR_ESCR <= vram_wr_escr_reg;
O_ADDR_SDRAM_ESCR	<= escr_addr_reg; --на выход адрес откуда читать байт пикселя escr	
O_SDR_RD <= '0'; --sdr_rd_reg;
O_ADDR	<= addr_reg;
O_PAPER	<= paper1;
O_RED	<= red_com; --vga_rgb(8 downto 6);
O_GREEN	<= green_com; --vga_rgb(5 downto 3);
O_BLUE	<= blue_com; --vga_rgb(2 downto 0);

end architecture;