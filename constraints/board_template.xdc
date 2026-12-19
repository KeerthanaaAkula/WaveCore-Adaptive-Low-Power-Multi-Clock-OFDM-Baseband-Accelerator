# EXAMPLE/TEMPLATE ONLY. Do NOT run until edited with your board's official
# schematic/master XDC. Use board oscillator pin, voltage standard, reset
# polarity (wrapper expects active-low arst_n), and four actual LED pins.
# set_property PACKAGE_PIN <CLOCK_PIN> [get_ports clk]
# set_property IOSTANDARD <STANDARD> [get_ports clk]
# create_clock -period <ACTUAL_PERIOD_NS> [get_ports clk]
# set_property PACKAGE_PIN <RESET_PIN> [get_ports arst_n]
# set_property IOSTANDARD <STANDARD> [get_ports arst_n]
# set_property PACKAGE_PIN <LED0_PIN> [get_ports {led[0]}]
# set_property PACKAGE_PIN <LED1_PIN> [get_ports {led[1]}]
# set_property PACKAGE_PIN <LED2_PIN> [get_ports {led[2]}]
# set_property PACKAGE_PIN <LED3_PIN> [get_ports {led[3]}]
# set_property IOSTANDARD <STANDARD> [get_ports {led[*]}]
