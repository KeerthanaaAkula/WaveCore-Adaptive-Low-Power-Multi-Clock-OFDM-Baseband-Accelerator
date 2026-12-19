# WaveCore

WaveCore is a configurable, fixed-point OFDM receive accelerator in SystemVerilog. It accepts complex I/Q over AXI4-Stream, removes the cyclic prefix, computes a 64- or 128-point FFT, optionally corrects common pilot phase, and emits I/Q and QPSK or 16-QAM hard decisions. APB4 controls configuration, interrupts, counters, and FFT self-test.

## Verified results

The optional three-cycle butterfly meets the **100 MHz internal core-clock target** on the `xc7a35tcpg236-1` in Vivado 2025.2 out-of-context implementation. The sample clock is 50 MHz in these runs.

| Pipelined FFT | Post-route setup slack | Post-route hold slack |
| --- | ---: | ---: |
| 64 points | +0.425 ns | +0.099 ns |
| 128 points | +0.524 ns | +0.100 ns |

The 128-point carry-free butterfly addressing improved setup slack from **+0.096 ns to +0.524 ns**. Before-and-after nominal and saturated simulations matched exactly. The saturated run processed 64 frames and 8,064 checked output beats in 1.053345 ms of simulated time, with 14.765 µs from each frame's last input to last output. The default two-cycle butterfly remains available as a comparison baseline. [Timing results](docs/TIMING_128.md) · [Timing and utilization CSV](reports/vivado_timing_comparison.csv)

- **Verification:** 28 XSim scenarios and four UVM runs passed across both FFT sizes and butterfly configurations. UVM reported zero errors or fatals. The independent C++ reference matched 24,064 Python-generated bins. [Verification plan](docs/VERIFICATION.md)
- **Clock-domain crossing:** The ingress FIFO packs I/Q and TLAST into one dual-clock block-RAM word. Its synchronous core-side read and two-stage Gray-pointer synchronizers preserve capacity and output stability under stalls. Vivado reported only the expected pointer entries, and both buses met their delay and skew constraints. [FIFO design and routed CDC results](docs/FIFO_CDC.md)
- **Power:** At 64 points, operand hold reduced Vivado's estimated dynamic power from 24 to 23 mW for the pipeline in a matched 2 ms workload. Approximately 25% of routed nets matched the SAIF data, and the tool rated confidence Medium. [Power CSV](reports/vivado_power_comparison.csv)
- **PYNQ-Z2:** The documented pinout, 125-to-100 MHz clock conversion, golden-frame LED result, and BTN0 restart were covered by source review and UNISIM simulation. The exact Zynq Vivado build stopped at the missing `xc7z020clg400-1` device-support check. Board routing, setup/hold timing, bitstream generation, and physical testing are pending. [Board handoff](docs/PYNQ_Z2.md)

## Reproduce

Use Python 3 and Vivado 2025.2 in a short checkout path on Windows. Put the Vivado tools on PATH or set `VIVADO_BIN` to the installation's `bin` directory.

```bat
run_vivado.bat --mode sim --pipelined --fft-size 128 --waves
run_vivado.bat --mode uvm --pipelined --fft-size 128
run_vivado.bat --mode impl --pipelined --fft-size 128 --part xc7a35tcpg236-1
```

Select `--fft-size 64` for the smaller FFT. For the exact PYNQ-Z2 flow, install Zynq-7000 support and follow the [board build instructions](docs/PYNQ_Z2.md#resume-on-vivado-20252). For the independent reference comparison, install `requirements.txt` and run `python scripts/run_reference.py` with a C++17 compiler available.

## Repository guide

`rtl/` contains the accelerator, board demos, and testability modules. `tb/` and `verification/` contain self-checking benches, protocol assertions, and UVM. `reference/` and `tests/` contain the models and golden vectors. `scripts/` and `constraints/` reproduce the simulator and implementation flows. `reports/` contains selected measurements and plots. Large generated build and waveform files are kept out of Git.

[Architecture](docs/ARCHITECTURE.md) · [Diagrams](docs/DESIGN_DIAGRAMS.md) · [Windows/Vivado guide](docs/VIVADO_WINDOWS.md) · [Contributions](CONTRIBUTIONS.md)

WaveCore is an educational baseband IP project for aligned frames with a known pilot. RF, frame acquisition, channel equalization, FEC, and a standardized PHY are outside its scope. The board demo shares one clock across the ROM source and receiver. The [contribution log](CONTRIBUTIONS.md) records AI-assisted work.
