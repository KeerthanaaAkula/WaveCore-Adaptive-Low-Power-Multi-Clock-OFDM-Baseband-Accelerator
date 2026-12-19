# Use a fresh DCP for each profile to prevent activity settings carrying over.
if {$argc != 3} {error "Expected routed DCP, SAIF, output RPT"}
lassign $argv dcp saif report
open_checkpoint [file normalize $dcp]
# RTL SAIF may only match a subset of routed nets; inspect read_saif output and
# report confidence. Do not label this as measured board power or sign-off.
read_saif -strip_path tb_wavecore_cfg/i_test/dut [file normalize $saif]
report_power -file [file normalize $report]
close_design
