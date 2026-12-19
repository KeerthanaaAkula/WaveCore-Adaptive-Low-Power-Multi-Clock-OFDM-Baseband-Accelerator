# PYNQ-Z2 (xc7z020clg400-1), TUL manual v1.1 and AMD XUP PYNQ-Z2 pin file.
foreach {port pin} {sysclk H16 btn0 D19 {led[0]} R14 {led[1]} P14 {led[2]} N16 {led[3]} M14} {
    set_property -dict [list PACKAGE_PIN $pin IOSTANDARD LVCMOS33] [get_ports $port]
}
create_clock -name board_clk125 -period 8.000 [get_ports sysclk]
# Vivado derives the 100 MHz clock at the MMCM output.
# BTN0 is an asynchronous reset input only. LEDs have no clocked receiver.
