# Usage: vivado -mode batch -source scripts/vivado_impl.tcl -tclargs PART N OUT ?PIPELINED? ?SYNTH_DCP?
if {$argc ni {3 4 5}} {error "Expected PART N OUT ?PIPELINED? ?SYNTH_DCP?"}
lassign $argv part n out pipelined checkpoint
if {$pipelined eq ""} {set pipelined 0}
if {$pipelined ni {0 1}} {error "PIPELINED must be 0 or 1"}
if {$n ni {64 128}} {error "FFT N must be 64 or 128"}
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize $out]
file mkdir $out
if {[llength [get_parts -quiet $part]] != 1} {error "Install device support for $part"}
if {$checkpoint eq ""} {
 foreach p {wc_reset wc_async_fifo wc_twiddle wc_fft wc_receiver wc_apb wavecore_top} {
  read_verilog -sv [file join $root rtl $p.sv]
 }
 read_xdc [file join $root constraints ip_clocks.xdc]
 synth_design -top wavecore_top -part $part -mode out_of_context -flatten_hierarchy none -generic [list N=$n PIPELINED=$pipelined]
 write_checkpoint -force [file join $out synth_before_cdc.dcp]
} else {
 open_checkpoint [file normalize $checkpoint]
 if {[get_property PART [current_design]] ne $part} {error "Checkpoint part does not match $part"}
}
source [file join $root constraints cdc_after_synth.tcl]
proc save_reports {out stage} {
 report_utilization -file [file join $out ${stage}_utilization.rpt]
 report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out ${stage}_timing.rpt]
 check_timing -verbose -file [file join $out ${stage}_check_timing.rpt]
 report_cdc -details -file [file join $out ${stage}_cdc.rpt]
 report_clock_interaction -file [file join $out ${stage}_clock_interaction.rpt]
 report_exceptions -file [file join $out ${stage}_exceptions.rpt]
 report_bus_skew -file [file join $out ${stage}_bus_skew.rpt]
 report_drc -file [file join $out ${stage}_drc.rpt]
 report_methodology -file [file join $out ${stage}_methodology.rpt]
 write_checkpoint -force [file join $out ${stage}.dcp]
}
save_reports $out post_synth
opt_design
place_design
phys_opt_design
route_design
save_reports $out post_route
report_route_status -file [file join $out post_route_status.rpt]
report_power -file [file join $out post_route_vectorless_power.rpt]
set f [open [file join $out FLOW_COMPLETED.txt] w]
puts $f "Flow executed. Review timing, CDC, DRC, bus skew and constraints before claiming closure. OOC only."
close $f
