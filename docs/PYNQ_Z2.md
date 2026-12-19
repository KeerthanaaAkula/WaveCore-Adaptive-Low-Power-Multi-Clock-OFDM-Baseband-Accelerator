# PYNQ-Z2 board timing handoff

The PYNQ-Z2 PL-only demo runs the 128-point pipelined WaveCore and checks all 126 output bins and decisions of the first 128-point golden frame. The legacy 64-point demo remains available. The PYNQ-Z2 wrapper shares one generated 100 MHz clock between the ROM source and receiver. The separate 50/100 MHz out-of-context build is the evidence for the asynchronous FIFO configuration.

| Port | Pin | Board signal |
| --- | --- | --- |
| `sysclk` | H16 | 125 MHz PHY-derived PL reference, 8 ns period |
| `btn0` | D19 | Active-high BTN0 reset |
| `led[0]` | R14 | PASS |
| `led[1]` | P14 | FAIL |
| `led[2]` | N16 | RUNNING |
| `led[3]` | M14 | Heartbeat |

All six I/Os use LVCMOS33. The pinout and signal polarities were verified against the [TUL PYNQ-Z2 manual](https://dpoauwgwqsy2x.cloudfront.net/Download/PYNQ_Z2_User_Manual_v1.1.pdf) and [AMD XUP PYNQ-Z2 pin constraints](https://github.com/Xilinx/xup_fpga_vivado_flow/blob/main/source/pynq-z2/lab5/uart_led_pins_pynq.xdc). The board's 50 MHz oscillator feeds the PS, while H16 is supplied by the Ethernet PHY. Holding that PHY in reset stops H16. If the clock stops or lock is lost, ensure H16 is running before pressing BTN0 to reset the MMCM and restart the demo.

The XDC defines the 8 ns primary clock. Vivado derives the 10 ns buffered core clock through the MMCM with input divide 1, feedback multiply 8, and output divide 10. BTN0 and loss of lock hold the demo in reset, with release synchronized by the existing reset modules. BTN0 and the LEDs are asynchronous board controls and indicators, with no external synchronous I/O delay budget. The board script reports unconstrained paths for review and gates bitstream generation on nonnegative setup and hold slack. It does not fabricate external delay constraints.

## Executed evidence

- Vivado 2025.2 `get_parts` did not find `xc7z020clg400-1`. The exact board build stopped before synthesis with that explicit error. Hardware Manager connected to the local server and found zero JTAG targets.
- XSim with AMD UNISIM primitives verified the 125-to-100 MHz conversion, the 128-point LED PASS result, and a BTN0 reset and restart. The legacy 64-point LED demo also passed.
- A separate `clock-only` synthesis on the installed `xc7a35tcpg236-1` confirmed that Vivado recognized the 8 ns input and derived the 10 ns MMCM output. This run did not apply the PYNQ-Z2 package pins or route a Zynq design. It supplies no board-level timing result.
- PYNQ-Z2 part-database pin validation, placement, routing, setup/hold, DRC, bitstream generation, and physical verification remain pending.

## Resume on Vivado 2025.2

Add Zynq-7000 device support using **Add Design Tools or Devices 2025.2** on Windows. Verify that `get_parts xc7z020clg400-1` returns the exact part. Board repository files alone cannot supply the part's implementation database. [AMD installation guide](https://docs.amd.com/r/2025.2-English/ug973-vivado-release-notes-install-license/Adding-Additional-Tools-and-Devices)

From the WaveCore folder, with Vivado on PATH, run:

```bat
vivado.bat -mode batch -source scripts/vivado_pynq_z2.tcl -tclargs xc7z020clg400-1 build_pynq_z2_routed
```

Review `clocks.rpt`, `io.rpt`, `check_timing.rpt`, `post_route_timing.rpt`, `route_status.rpt`, and `drc.rpt` before programming the identified board. On hardware, verify that LD0 asserts, LD1 stays low, and the heartbeat runs. Press BTN0 and verify the same result after restart.
