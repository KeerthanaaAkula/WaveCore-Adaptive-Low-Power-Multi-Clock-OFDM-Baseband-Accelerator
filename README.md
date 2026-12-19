# WaveCore — Adaptive Low-Power, Multi-Clock OFDM Baseband Accelerator

**Configurable fixed-point DSP accelerator designed in SystemVerilog, with multi-clock RTL, AMBA interfaces, low-switching datapaths, UVM verification, and post-route FPGA timing closure.**

WaveCore implements the digital receive-processing path for aligned OFDM frames with a known pilot. It converts streamed complex I/Q samples into frequency-domain symbols and QPSK or 16-QAM hard decisions. Its architecture combines hardware-efficient signal processing, reliable clock-domain crossing, software-accessible control, and a reproducible verification-to-implementation flow.

[Architecture](docs/ARCHITECTURE.md) · [Design diagrams](docs/DESIGN_DIAGRAMS.md) · [Timing results](docs/TIMING_128.md) · [Verification plan](docs/VERIFICATION.md) · [Results](docs/RESULTS.md)

## Engineering highlights

| **100 MHz** | **64 / 128 points** | **28 + 4** | **24,064 bins** |
| :---: | :---: | :---: | :---: |
| Post-route core-clock target met | Configurable FFT size | XSim scenarios + UVM runs passed | Independent C++/Python reference matches |

| Design area | Implementation |
| --- | --- |
| **Digital RTL & microarchitecture** | Synthesizable SystemVerilog, FSM-based control, time-multiplexed butterfly, selectable two-/three-cycle execution, banked FFT memory |
| **DSP for wireless baseband** | Q1.15 complex arithmetic, cyclic-prefix removal, radix-2 DIT FFT, pilot-based common-phase correction, QPSK/16-QAM demapping |
| **SoC integration** | AXI4-Stream I/Q ingress and output, APB4 register interface, interrupts, telemetry counters, frame-boundary configuration |
| **Multi-clock & CDC** | Dual-clock BRAM FIFO, Gray-coded pointers, two-stage synchronizers, synchronized reset release, backpressure and stable stalled outputs |
| **Low-power design** | Runtime operand hold and isolation to reduce unnecessary switching activity; activity monitoring and SAIF-based power estimation |
| **Design verification** | Self-checking SystemVerilog testbenches, UVM, protocol assertions, golden vectors and independent C++/Python reference models |
| **FPGA implementation & STA** | Vivado synthesis, place-and-route, setup/hold analysis, CDC delay/skew constraints, power and utilization reports |
| **Hardware–software & testability** | Host-mock-tested firmware interface, FFT impulse BIST, standalone scan and scratch-memory test demonstrations |

## System architecture


a) **Data plane**

```text
              SAMPLE CLOCK (50 MHz)              CORE CLOCK (100 MHz)

 AXI4-Stream ──► Dual-clock FIFO ──► CP removal ──► Fixed-point FFT
                  (I/Q + TLAST)                         │
                                                       ▼
 AXI4-Stream ◄── Symbol demapper ◄── Pilot phase correction
 (I/Q + hard decisions)
```

b) **Control plane** — APB4 registers configure enable, low-power mode, cyclic-prefix length, modulation and pilot correction. The controller reports busy state, frame/error counts, activity, completion interrupts and FFT self-test status.

The 16-bit signed I/Q datapath uses rounded and saturated Q1.15 arithmetic. The in-place FFT normalizes by N through per-stage scaling. Parity-based memory banking enables one write per bank, while carry-free addressing and an optional three-cycle butterfly address critical-path timing. Configuration is captured at frame boundaries to maintain deterministic processing.

See the [interface specification and APB4 register map](docs/ARCHITECTURE.md) and [architecture diagrams](docs/DESIGN_DIAGRAMS.md).

## Measured implementation results

**FPGA target:** AMD/Xilinx Artix-7 `xc7a35tcpg236-1` · **Tool:** Vivado 2025.2 · **Flow:** Out-of-context post-route implementation · **Clock targets:** 100 MHz core, 50 MHz sample.

| Pipelined FFT | Post-route setup slack | Post-route hold slack | Timing target |
| --- | ---: | ---: | :---: |
| 64-point | +0.425 ns | +0.099 ns | Met |
| 128-point | +0.524 ns | +0.100 ns | Met |

- **Timing optimization:** Carry-free addressing improved 128-point post-route setup slack from +0.096 ns to +0.524 ns, with exact before/after nominal and saturated simulation matches.
- **Stress test:** The saturated 128-point simulation processed 64 frames and 8,064 checked output beats in 1.053345 ms of simulated time; last-input-to-last-output latency was 14.765 µs per frame.
- **Power optimization:** At 64 points, operand hold reduced estimated dynamic power from 24 mW to 23 mW (~4.2%) in a matched 2 ms pipelined workload. Vivado's SAIF-based estimate had Medium confidence, with approximately 25% of routed nets matched.
- **CDC:** The routed Gray-pointer buses met their delay and skew constraints; the dual-clock FIFO preserves allocation and output stability under stalls.

[Timing and utilization data](reports/vivado_timing_comparison.csv) · [Power analysis data](reports/vivado_power_comparison.csv) · [CDC design and routed checks](docs/FIFO_CDC.md)

## Functional verification

The verification flow cross-checks fixed-point behavior at both FFT sizes and butterfly configurations against independently generated reference data, while exercising stream protocol behavior and core control.

| Verification layer | Recorded result |
| --- | --- |
| RTL simulation (XSim) | 28 passing scenarios |
| UVM regression | 4 passing runs; zero UVM errors or fatals |
| C++17 vs. Python reference | 24,064 matching output bins |
| 128-point optimization regression | Exact nominal and saturated before/after matches |
| PYNQ-Z2 demo logic | Source review and UNISIM simulation of clocking, golden-frame LED indication and BTN0 restart |

The FPGA implementation figures above are Artix-7 post-route results; the PYNQ-Z2 board demo is documented at the simulation stage in the [board handoff](docs/PYNQ_Z2.md).

[Verification methodology](docs/VERIFICATION.md) · [Results and reports](reports/)

## Reproduce the engineering flow

**Prerequisites:** Windows, Python 3, Vivado 2025.2 and a C++17 compiler for reference-model checks. Add the Vivado tools to PATH or set `VIVADO_BIN` to the installation's `bin` directory.

Clone the repository and generate reference results:

```bat
git clone https://github.com/KeerthanaaAkula/WaveCore-Adaptive-Low-Power-Multi-Clock-OFDM-Baseband-Accelerator.git
cd WaveCore-Adaptive-Low-Power-Multi-Clock-OFDM-Baseband-Accelerator
python -m pip install -r requirements.txt
python scripts/run_reference.py
```

Run the RTL simulation, UVM regression and implementation flow:

```bat
run_vivado.bat --mode sim --pipelined --fft-size 128 --waves
run_vivado.bat --mode uvm --pipelined --fft-size 128
run_vivado.bat --mode impl --pipelined --fft-size 128 --part xc7a35tcpg236-1
```

Use `--fft-size 64` for the 64-point configuration. The default two-cycle butterfly is available as the comparison baseline. Refer to the [Vivado setup guide](docs/VIVADO_WINDOWS.md) and [PYNQ-Z2 build guide](docs/PYNQ_Z2.md#resume-on-vivado-20252).

## Repository map

| Directory | Purpose |
| --- | --- |
| [`rtl/`](rtl/) | Accelerator datapath, control, board demos and testability RTL |
| [`tb/`](tb/) · [`verification/`](verification/) | Self-checking testbenches, assertions and UVM |
| [`reference/`](reference/) · [`tests/`](tests/) | Reference models and golden vectors |
| [`firmware/`](firmware/) | Software-facing control interface |
| [`constraints/`](constraints/) · [`scripts/`](scripts/) | FPGA constraints and repeatable build/simulation flows |
| [`experiments/`](experiments/) · [`reports/`](reports/) | Design trade-off experiments, timing, power and verification evidence |
| [`docs/`](docs/) | Architecture, specifications, design diagrams and implementation guides |

## Technologies

SystemVerilog · RTL Design · FPGA · Fixed-Point DSP · OFDM · FFT · AXI4-Stream · APB4 · CDC · Asynchronous FIFO · BRAM · UVM · SystemVerilog Assertions · Python · C++17 · Vivado · XSim · Static Timing Analysis · SAIF Power Analysis · BIST

WaveCore is an educational digital baseband IP project, focused on the aligned-frame receive-processing stage. Project authorship and AI-assisted work are recorded in [CONTRIBUTIONS.md](CONTRIBUTIONS.md).
