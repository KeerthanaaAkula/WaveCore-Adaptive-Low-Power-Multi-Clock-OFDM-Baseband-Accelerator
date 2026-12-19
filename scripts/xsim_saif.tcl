# Run with xsim -onfinish stop so Tcl can close the SAIF after $finish.
open_saif activity.saif
set dut_objects [get_objects -r /tb_wavecore_cfg/i_test/dut/*]
if {[llength $dut_objects] == 0} {error "No simulated DUT objects found for SAIF"}
log_saif $dut_objects
run all
close_saif
quit
