# Usage: vivado -mode batch -source scripts/vivado_pynq_z2.tcl -tclargs PART OUT ?clock-only?
if {$argc ni {2 3}} {error "Expected PART OUT ?clock-only?"}
lassign $argv part out mode
if {$mode ni {{} clock-only}} {error "Unknown build mode: $mode"}
if {$mode eq "" && $part ne "xc7z020clg400-1"} {error "PYNQ-Z2 requires xc7z020clg400-1"}
if {[llength [get_parts -quiet $part]] != 1} {error "Install Vivado device support for $part before building PYNQ-Z2"}
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize $out]
file mkdir $out
foreach rtl {wc_reset wc_async_fifo wc_twiddle wc_fft wc_receiver wc_apb wavecore_top wc_demo_rom wc_demo_rom128 wavecore_demo_top wavecore_pynq_z2_top} {
    read_verilog -sv [file join $root rtl $rtl.sv]
}
if {$mode eq ""} {read_xdc [file join $root constraints pynq_z2.xdc]}
synth_design -top wavecore_pynq_z2_top -part $part
if {$mode eq "clock-only"} {create_clock -name board_clk125 -period 8.000 [get_ports sysclk]}
set core [get_clocks -of_objects [get_pins mmcm/CLKOUT0]]
if {[llength $core] != 1 || abs([get_property PERIOD $core]-10.0) > 0.001} {
    error "Expected a 10 ns generated clock on mmcm/CLKOUT0, found $core"
}
report_clocks -file [file join $out clocks.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out post_synth_timing.rpt]
if {$mode eq "clock-only"} {
    puts "PASS clock-only synthesis on $part: 8 ns primary and 10 ns MMCM output; no PYNQ-Z2 pin placement"
    return
}
foreach {port pin} {sysclk H16 btn0 D19 {led[0]} R14 {led[1]} P14 {led[2]} N16 {led[3]} M14} {
    set obj [get_ports $port]
    if {[get_property PACKAGE_PIN $obj] ne $pin || [get_property IOSTANDARD $obj] ne "LVCMOS33"} {error "Pin check failed for $port"}
}
opt_design
place_design
phys_opt_design
route_design
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out post_route_timing.rpt]
report_clock_interaction -file [file join $out clock_interaction.rpt]
check_timing -verbose -file [file join $out check_timing.rpt]
report_drc -file [file join $out drc.rpt]
report_io -file [file join $out io.rpt]
report_route_status -file [file join $out route_status.rpt]
write_checkpoint -force [file join $out routed.dcp]
foreach delay {max min} {
    set path [get_timing_paths -delay_type $delay -max_paths 1]
    if {[llength $path] != 1 || [get_property SLACK $path] < 0} {error "Timing gate failed for $delay; see post_route_timing.rpt"}
}
write_bitstream -force [file join $out wavecore_pynq_z2.bit]
