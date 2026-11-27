# Basic timing constraints for DivGMX videocard

create_clock -name CLK_50MHZ -period 20.000 [get_ports {CLK_50MHZ}]

derive_pll_clocks -create_base_clocks
derive_clock_uncertainty

# Asynchronous clock domains: 50MHz bus capture vs PLL video/HDMI clocks
set_clock_groups -asynchronous \
  -group [get_clocks {CLK_50MHZ}] \
  -group [get_clocks {U1|altpll_component|auto_generated|pll1|clk[*]}]

# Asynchronous/reset and board-level I/O not timing-critical for this monitor-only design
set_false_path -from [get_ports {BUF_NRESET}]
set_false_path -from [get_ports {BUS_* DATA0 SD_NDET USB_IO3 USB_TXD}]
set_false_path -to   [get_ports {TMDS[*] BUF_DIR[*] BUS_* NCSO ASDO DCLK SD_NCS DRAM_* OUT_L OUT_R I2C_*}]
