# Verification plan

| Plan item | Evidence | Status |
|---|---|---|
| Exact 64/128-point I/Q and symbol output | 128 vectors per size, nominal and fast input, baseline and pipeline | PASS |
| CP 0/1/8/16/32, QPSK/16-QAM, phase correction/bypass, both LP modes | tests/cases_*.json | PASS |
| Signed numerical extremes | cases 120–123 | PASS |
| Phase and AWGN | vectors plus model sweep | PASS |
| Independent recursive C++ model | reports/cpp_reference.log | PASS |
| AXIS stable payload under stall, TLAST, APB setup/access | protocol SVA + procedural monitor | PASS |
| Non-harmonic clocks and ordered FIFO | 3,000-word FIFO test and two datapath clock configurations | PASS |
| Continuous nominal and maximum-rate burst tests | tb_burst, both sizes and architectures | PASS (RTL simulation) |
| APB PSTRB, invalid CP/address/RO write, illegal BIST | tb_wavecore | PASS |
| Early/missing TLAST and weak pilot rejection | tb_wavecore | PASS |
| Reset during partial input, active FFT or output stall, clean recovery and FFT BIST | tb_wavecore | PASS |
| ROM/LED demo replay | tb_demo | PASS (RTL simulation) |
| Standalone scan and scratch-memory fault injection | tb_testability | PASS |
| C register-driver mock | firmware/test_driver.c | PASS |
| UVM agents, scoreboard, constrained-random gaps/ready, covergroups | XSim UVM and per-bin logs | PASS |
| All 33 CP lengths and queued APB configuration change | XSim UVM directed sequences | PASS |
| CDC, bus skew, setup/hold timing and DRC | Vivado post-route reports and checkpoint RAM audit | Pipeline internal timing and pointer skew pass. Payload crosses internally through a verified dual-clock RAM macro. |
| FIFO block RAM inference and behavior | Standalone functional UNISIM netlist | PASS, including capacity and ordering |
| Device resource mapping | Vivado mapped and routed utilization | PASS |
| SAIF estimated watts | Matched 2 ms profiles at N=64 | Measured RTL capture activity and Medium-confidence 25%-matched power estimates |
| Physical FPGA | Hardware Manager enumeration | No JTAG target observed |

UVM drives APB configuration through one agent and streams input through a separate AXI4-Stream agent. Input and output monitors independently check their expected-transaction queues. Source gaps are randomized in the range 0–7 and output ready is randomized. The frame covergroup samples completed golden and CP-sweep frames. The reported 100% refers to its defined bins. The separate CP × modulation counters record 38 of 66 combinations and expose the missing 16-QAM lengths.

See [the local audit](LOCAL_AUDIT.md) for results and the remaining randomized concurrency, formal CDC and hardware verification work.
