# The BRAM ports are clocked locally. Only the Gray pointer crossings get
# datapath exceptions. Leave any unexpected fabric crossing visible to STA.
# Verify the exact synchronizer pins before applying delay and skew bounds.
proc ingress_pointer_cells {name} {
 set pattern [format {(^|/)ingress/%s_reg\[[0-9]+\]$} $name]
 set matched {}
 foreach cell [get_cells -hier] {
  if {[regexp $pattern [get_property NAME $cell]]} {lappend matched $cell}
 }
 return $matched
}
foreach {source_clock to_name next_stage} {sample_clk wgray_r1 wgray_r2 core_clk rgray_w1 rgray_w2} {
 set dst [ingress_pointer_cells $to_name]
 set next [ingress_pointer_cells $next_stage]
 if {[llength $dst] < 3 || [llength $dst] != [llength $next]} {
  error "CDC synchronizer stages do not match: $to_name ($dst) -> $next_stage ($next)"
 }
 set d [get_pins -of_objects $dst -filter {REF_PIN_NAME == D}]
 if {[llength $d] != [llength $dst]} {error "CDC pointer D pins not found: $to_name"}
 # Synthesis may merge the Gray MSB with the equivalent binary MSB.
 # Resolve the actual launch FF Q for each first-stage D.
 set q {}
 set launch_clocks {}
 foreach pin $d {
  set net [get_nets -segments -of_objects $pin]
  set driver [get_pins -leaf -of_objects $net -filter {DIRECTION == OUT}]
  set clk [get_pins -of_objects [get_cells -of_objects $driver] -filter {REF_PIN_NAME == C}]
  if {[llength $driver] != 1 || [get_property REF_PIN_NAME $driver] ne "Q" ||
      [get_clocks -quiet -of_objects $clk] ne $source_clock} {
   error "Unexpected Gray pointer driver $driver for $pin (expected $source_clock launch FF)"
  }
  lappend q $driver
  lappend launch_clocks $clk
 }
 if {[llength [lsort -unique $q]] != [llength $d]} {error "Gray launch pins are not unique: $q"}
 puts "CDC Gray pointer $source_clock -> $to_name: [llength $q] bits ($q)"
 set_max_delay -datapath_only -from $launch_clocks -to $d 10.000
 set_bus_skew -from $launch_clocks -to $d 10.000
}
