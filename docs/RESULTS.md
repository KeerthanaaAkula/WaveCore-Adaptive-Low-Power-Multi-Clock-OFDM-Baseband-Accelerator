# Results and engineering audit trail

This page preserves the original portable-tool experiments. See [the local Vivado audit](LOCAL_AUDIT.md) for the subsequent XSim, UVM, Vivado and Hardware Manager runs.

## Executed here
Verilator 5.054 (report version 5.54), GCC/G++ 14, Yosys 0.72 YoWASP, Python 3.12, NumPy/Matplotlib. Report logs are evidence. No data reused from RISC-V.

- 128 distinct vectors per FFT size, 256 unique frames. Exact independent C++ recursive model cross-checks Python iterative model: 7,936 + 16,128 = 24,064 bins.
- Five RTL runs (three N64, two N128), 640 frame-runs and 56,064 exact complex I/Q, symbol, bin and TLAST checks. Same vector set repeated at several clocks; not 640 unique frames. Additional paired power runs each check 128 N64 frames and 7,936 bins.
- FIFO accepts/returns 3,000 ordered words at two clocks, 7,435 write-stall cycles. Fast-input main test 91 stalls. SVA compiled with assertions enabled.
- Simulated 10 MS/s at sample 50/core 100 MHz, CP16, FIFO depth64: 64 frames, 5,120 inputs, 3,968 outputs, 511,900 ns first-to-last input, 4,525 ns last accepted input to final output, no input stalls. High offered rate: identical counts, 11,636 stalls and 335,100 ns first-to-last input. No routed timing claim.
- Model-only 5,120 synthetic AWGN frames. CSV includes exact finite-sample BER, rejected frames counted as lost bits, clipping and fixed-vs-float RMS. Not hardware or standardized link BER. Zero errors doesn't prove zero population BER. The separate model-only precision sweep processes 2,560 frames at 20 dB with effective input precisions 16/14/12/10/8 bits; it does not implement variable-width hardware.

### Switching optimization
Two matched profile traces, same seed, input, clocks and time. Hamming transitions of selected FFT arithmetic signals: 5,874,701 → 4,564,359 (22.30% fewer). Operand-capture cycles: 132,764 → 24,768 (81.35% fewer); identical 127,127 busy cycles. This is not measured total chip power, nor an energy or watt figure. Per-net counts and full simulator logs included; rerun with --profiles to generate large VCDs.

Earlier forced-zero isolation made the selected nets toggle MORE (+23.13%, 7,233,595 instead of 5,874,701). The raw comparison is retained in toggle_zero_isolation_experiment.* and the snapshot in experiments/baseline. Final strategy holds input registers to avoid zero/restore transitions.

### Memory and throughput optimization
Initial 16-entry ingress FIFO failed no-stall burst criterion (burst_depth16_initial_failure.log). Increasing to 64 absorbs the next frame during compute. Final nominal test passes. Dimensioning FIFO from burst and service rate is essential.

Same XC7 partial synthesis command, top and N64 before/after parity-banking:

| Intermediate statistic | Unbanked | Banked |
|---|---:|---:|
| Generic enabled storage flop cells ($_DFFE_PP_) | 2048 | absent |
| RAM32M | absent | 12 |
| RAM64M (FIFO) | 11 | 11 |
| Generic mux cells ($_MUX_) | 9409 | 1605 |
| DSP48E1 | 8 | 8 |

Successful Yosys partial map stops before LUT mapping; see reports/partial_map_baseline.log and partial_map_banked.log. Structural netlist check reported zero problems. The full YoWASP ABC9 run stopped before final LUT mapping. No final LUT utilization, timing or routed Fmax is reported. Baseline snapshot uses current operand-hold mode to isolate banking comparison. Run the Vivado flow for final results.

### Items pending when the portable runs finished
The portable runs stopped before Vivado, XSim UVM, and physical hardware verification. The [subsequent local audit](LOCAL_AUDIT.md) records the completed Vivado and XSim runs and remaining board and CDC work.
