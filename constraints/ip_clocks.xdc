# OOC clocks: independent input sample and processing domains.
create_clock -name sample_clk -period 20.000 [get_ports sample_clk]
create_clock -name core_clk -period 10.000 [get_ports core_clk]
# No external I/O board delays/pin constraints: OOC internal timing only.
