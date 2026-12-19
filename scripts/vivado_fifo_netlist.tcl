# Run from the build output directory. The specialized netlist matches tb_fifo.
set root [file normalize [file join [file dirname [info script]] ..]]
read_verilog -sv [file join $root rtl wc_async_fifo.sv]
synth_design -top wc_async_fifo -part xc7a35tcpg236-1 -mode out_of_context -generic {AW=3 WIDTH=33}
if {[llength [get_cells -quiet -hier -filter {REF_NAME =~ RAMB*}]] == 0} {
 error "FIFO did not infer a block RAM"
}
write_verilog -mode funcsim fifo_funcsim.v
