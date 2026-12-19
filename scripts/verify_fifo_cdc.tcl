# Audit one or more routed WaveCore checkpoints without editing them.
if {$argc < 1} {error "Expected at least one routed checkpoint"}
foreach checkpoint $argv {
 open_checkpoint [file normalize $checkpoint]
 set fiforams [get_cells -quiet -hier -filter {NAME =~ ingress/* && REF_NAME =~ RAMB*}]
 if {[llength $fiforams] == 0} {error "Ingress payload did not map to block RAM"}
 foreach ram $fiforams {
  set read_clk [get_pins -of_objects $ram -filter {REF_PIN_NAME == CLKARDCLK}]
  set write_clk [get_pins -of_objects $ram -filter {REF_PIN_NAME == CLKBWRCLK}]
  if {[get_property RAM_MODE $ram] ne "SDP" ||
      [get_clocks -quiet -of_objects $read_clk] ne "core_clk" ||
      [get_clocks -quiet -of_objects $write_clk] ne "sample_clk"} {
   error "Unexpected dual-clock SDP mapping for $ram ($read_clk, $write_clk)"
  }
  puts "FIFO RAM $ram [get_property REF_NAME $ram] read=core_clk write=sample_clk"
 }
 set cdc [report_cdc -details -return_string]
 set rules [lsort -unique [regexp -all -inline -line {^CDC-[0-9]+} $cdc]]
 if {$rules ne {CDC-3 CDC-6}} {error "Unexpected CDC rules in $checkpoint: $rules"}
 set skew [report_bus_skew -return_string]
 if {[regexp -all {Slack \(MET\)} $skew] != 2 || [regexp {Slack \(VIOLATED\)} $skew]} {
  error "Expected both Gray pointer bus skew constraints to pass in $checkpoint"
 }
 puts "PASS FIFO routed CDC audit $checkpoint: [llength $fiforams] SDP RAM, Gray synchronizers only, both bus skew checks met"
 close_design
}
