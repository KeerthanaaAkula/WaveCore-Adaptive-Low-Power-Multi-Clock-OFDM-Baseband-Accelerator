# Physical pin template must be supplied by the user, for the exact board.
if {$argc != 3} {error "Expected PART BOARD_XDC OUT"}
lassign $argv part xdc out
set root [file normalize [file join [file dirname [info script]] ..]]
file mkdir $out
if {![file exists $xdc]} {error "Supply board-specific XDC"}
foreach p {wc_reset wc_async_fifo wc_twiddle wc_fft wc_receiver wc_apb wavecore_top wc_demo_rom wavecore_demo_top} {
 read_verilog -sv [file join $root rtl $p.sv]
}
read_xdc $xdc
synth_design -top wavecore_demo_top -part $part
opt_design
place_design
route_design
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out timing.rpt]
report_utilization -file [file join $out utilization.rpt]
report_drc -file [file join $out drc.rpt]
report_route_status -file [file join $out route_status.rpt]
write_checkpoint -force [file join $out routed.dcp]
# Bitstream writes only if Vivado accepts actual pin/IO standards/DRC.
write_bitstream -force [file join $out wavecore_demo.bit]
