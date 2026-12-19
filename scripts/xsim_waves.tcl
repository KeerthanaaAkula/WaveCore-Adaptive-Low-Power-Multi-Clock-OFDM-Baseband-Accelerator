set dut /tb_wavecore_cfg/i_test/dut
set signals [get_objects $dut/*]
if {[llength $signals] == 0} {error "No WaveCore DUT signals found"}
log_wave $signals
open_vcd handshake.vcd
log_vcd $signals
run 50 us
close_vcd
run all
