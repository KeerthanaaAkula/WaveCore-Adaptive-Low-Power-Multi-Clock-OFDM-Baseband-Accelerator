# WaveCore local engineering audit

This page records the initial Vivado results with the distributed-RAM FIFO. The [FIFO CDC follow-up](FIFO_CDC.md) records the current block-RAM revision, CDC findings, and refreshed implementation evidence.

The original source and historical reports were archived before the runner changes. The working design is a frame-based OFDM receiver with a compile-time 64- or 128-point FFT, cyclic-prefix removal, hard demapping, optional pilot correction, and a dual-clock ingress FIFO. The FFT uses bit-reversed writes and natural-order reads. The XOR parity of butterfly addresses flips between banks because the addresses differ in one bit. Each bank has one asynchronous read and one write port.

## Reproduced functional evidence

| Vivado 2025.2 XSim scenario | Result |
| --- | --- |
| N=64, nominal and fast ingress | 128 frames and 7,936 bit-exact checked bins per run |
| N=128, nominal and fast ingress | 128 frames and 16,128 bit-exact checked bins per run |
| Async FIFO | 3,000 words in order, 7,435 write stall cycles, 3 empty cycles |
| N=64 burst at 10 MS/s | 64 frames, 5,120 input samples, 3,968 output bins, 0 input stall cycles |
| N=64 burst at maximum offered input rate | Same counts, 11,636 input stall cycles |
| N=128 burst at 5 MS/s | 64 frames, 9,216 input samples, 8,064 output bins, 0 input stall cycles |
| N=128 burst at maximum offered input rate | Same counts, 28,602 input stall cycles |
| Standalone testability | Scan capture and shift, scratch-memory clean and injected-read-fault checks |
| Board-neutral demo | ROM-to-FFT-to-scoreboard PASS in simulation, with a reset and restart |

Each datapath run tested both modulation modes, output stalls, the golden vector sample gaps and extreme inputs, three malformed-frame scenarios, partial-input reset recovery, APB error handling and byte strobes, interrupts, and FFT BIST. Final procedural runs also checked reset during active FFT processing and during output backpressure, followed by a fresh reference-checked frame. The four main datapath runs per architecture cover 256 distinct vectors and 48,128 aggregate golden bins. The clean-copy test matrix runs seven scenarios for each of the two FFT sizes and two butterfly configurations. The LED demo uses the N=64 ROM workload.

The independent C++ model matched 24,064 bins using regenerated Python vectors. The C register-driver host mock passed. The Python BER experiment completed 5,120 synthetic model frames. Its BER is model evidence under the AWGN experiment assumptions.

## Issues and changes

- The Windows launcher split `N=64` and other `NAME=value` arguments. The runner now compiles a generated SystemVerilog wrapper with explicit parameters for FFT size, clock periods, test seed, test profile, and burst period.
- The precompiled XSim UVM library initially failed with `XSIM 43-4099`. The runner stages project sources without their explicit timescale under XSim's default 1 ns / 1 ps. A long-path run reached generated C compilation and failed with `XSIM 43-3409`. Two-job runs from the short project path passed both sizes and both butterfly configurations. Each UVM run checked 128 golden frames, 33 directed CP-sweep frames, and two queued-configuration frames, with zero UVM warnings, errors, or fatals. The N=64 and N=128 scoreboards checked 10,106 and 20,538 output beats per butterfly configuration.
- The defined frame covergroup reached 100% at both sizes. The group explicitly defines five CP lengths. Separate observed CP × modulation counters report 38 of 66 combinations, with all 33 lengths tested in QPSK and five lengths in 16-QAM. The logs also preserve the eight modulation × pilot × power bins and source-gap bin hits.
- Vivado's Tcl Store initialization failed in the restricted environment. The Windows child process uses the installed catalog via `XILINX_LOCAL_USER_DATA=NO` unless the caller supplies a setting. This is local to the child process.
- The implementation run reached synthesis but the original hierarchy-relative regex missed the Gray pointer registers. The revised constraint locates synchronizer stages through full cell names and traces the actual launch FF from each first-stage D pin. This accommodates logic-equivalent binary and Gray MSBs after synthesis. CDC safety requires review of both directions and physical timing. The FIFO storage uses a data-stability protocol with the synchronized Gray pointers.
- The generated test wrapper changes the waveform and SAIF hierarchy. The runner uses that hierarchy explicitly and checks that it finds DUT signals before logging activity.

## Verification and architecture limits

- The default receiver processes one frame through FFT and output at a time. The ingress FIFO absorbs a finite backlog. An indefinitely fast source must honor AXI backpressure.
- Pilot correction multiplies by the pilot conjugate with nominal amplitude scaling. The core has no channel equalizer or adaptive pilot magnitude normalization.
- Configuration is captured when the receiver starts consuming a frame. Samples queued in ingress carry data and TLAST only. The directed UVM stimulus writes 16-QAM after the FIFO accepts the next frame's first beat while the previous QPSK frame is still active. Scoreboard observations confirm that the active frame keeps QPSK and the queued frame uses the new setting. Software needs an explicit boundary or drain protocol when it assigns configurations at ingress time.
- The golden vector corpus covers five CP settings. The added zero-body UVM sweep checks every accepted prefix length with nonzero samples in the discarded prefix. Full CP × modulation coverage and randomized APB writes while frames are queued remain open.
- The BIST impulse is a narrow known-answer test. The scan and scratch-memory RTL are standalone teaching blocks. The scratch fault injector models one test read mismatch.
- Out-of-context reports constrain the 50 MHz and 100 MHz clocks. Board I/O delays and hardware timing require board-specific constraints. FIFO RTL tests cannot measure metastability or MTBF.
- Vivado Hardware Manager connected to the local server and enumerated zero targets. The Artix-7 implementation part is installed. The PYNQ-Z2's `xc7z020clg400-1` part was absent from the installed part database.
- Compare routed power estimates using the same routed netlist, workloads, clocks, and observation windows. Inspect the SAIF mapping and confidence before quoting a change in watts or energy per frame.

## Routed timing and utilization

All values below are out-of-context Vivado 2025.2 results for `xc7a35tcpg236-1`, with 50 MHz sample and 100 MHz processing clocks. The revised CDC constraint uses sequential clock pins as bus-skew timing startpoints. Both pointer directions contain seven bits.

| N | Butterfly | WNS (ns) | TNS (ns) | Failing setup endpoints | WHS (ns) | THS (ns) | LUTs | FFs | LUTRAM LUTs | BRAM tiles | DSPs |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 | Baseline | −4.881 | −322.569 | 97 | +0.081 | 0.000 | 1,178 | 372 | 88 | 0 | 8 |
| 128 | Baseline | −4.846 | −298.894 | 68 | +0.099 | 0.000 | 1,233 | 377 | 132 | 0 | 8 |
| 64 | Registered rotate | +0.509 | 0.000 | 0 | +0.099 | 0.000 | 1,129 | 401 | 88 | 0 | 8 |
| 128 | Registered rotate | +0.745 | 0.000 | 0 | +0.099 | 0.000 | 1,236 | 405 | 132 | 0 | 8 |

The baseline path begins at the twiddle address register and reaches a bank write. The path traverses twiddle decoding, a DSP multiply, complex arithmetic, scaling, and saturation. Inserting a register after the rounded rotation splits that path and retains the same numerical operations. The N=64 worst routed pipeline path instead ends at the frame error register. At N=128 it ends at the registered rotation. The pipeline incurs one additional core cycle per butterfly, or 192 cycles at N=64 and 448 cycles at N=128. In the RTL burst test, last-input-to-last-output nominal latency moved from 4,525 to 6,445 ns and from 10,285 to 14,765 ns, respectively. Pipeline no-stall nominal bursts used 6.25 MS/s at N=64 and about 3.57 MS/s at N=128. The default two-cycle configuration is retained for comparison. Use `--pipelined` for the evaluated 100 MHz internal timing configuration.

The pipeline's worst routed Gray bus skew slack was +8.426 ns at N=64 and +9.021 ns at N=128 against the 10 ns limit. CDC-1, CDC-13, and CDC-15 remain reported along the FIFO's distributed-RAM-to-core payload and handshake logic. The read protocol waits for a synchronized write pointer before consuming data. The reports still require review of the bundled payload crossing and reset assumptions before CDC sign-off. No CDC rules were waived. OOC DRC retains missing board configuration-voltage settings, DSP pipelining recommendations, and an unroutable-load warning. The pipeline route-status reports show zero nets with routing errors.

AMD's command documentation describes valid bus-skew launch and endpoint objects and the reporting workflow. [Vivado UG903, bus-skew constraints](https://docs.amd.com/r/2025.1-English/ug903-vivado-using-constraints/Syntax-of-the-set_bus_skew-Command)

## Matched switching and routed power estimates

Each N=64 profile replayed the same 128 golden frames and control tests with the same clocks and seed. XSim logged a fixed 2 ms window including post-workload idle. Vivado annotated each SAIF on the corresponding routed checkpoint using a fresh design session. The data below reflects Vivado's report precision.

| Architecture | Operand mode | Capture cycles during golden portion | Static (mW) | Dynamic (mW) | Total (mW) | Estimated dynamic energy per checked frame (µJ) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Baseline | Continuous | 132,764 | 68 | 26 | 94 | 0.41 |
| Baseline | Hold | 24,768 | 68 | 25 | 93 | 0.39 |
| Pipeline | Continuous | 157,432 | 68 | 23 | 91 | 0.36 |
| Pipeline | Hold | 24,768 | 68 | 22 | 90 | 0.34 |

Estimated energy divides dynamic power times 2 ms by 128 checked frames. The result includes workload control and idle costs. Annotated nets were 674/2,729 for the baseline and 694/2,740 for the pipeline, about 25% of each design. Both tool confidence ratings were Medium. The baseline uses a common nominal clock assumption for the comparison despite its negative setup slack. Treat the power deltas as estimates with limited annotation. The operand capture counts are direct RTL activity measurements. Board power remains unmeasured.

The workload and timing tables are available as `reports/vivado_power_comparison.csv` and `reports/vivado_timing_comparison.csv`. The design retains runtime selection between operand hold and continuous capture, and compile-time selection between the two-cycle and three-cycle butterflies.

## Remaining work

- Review bundled ingress payload CDC and reset behavior against integration-level requirements. Add physical closure evidence and a supported MTBF assessment where required.
- Apply pin and I/O timing constraints for identified hardware, install target part support as needed, and validate bitstream, LEDs, and board power. Hardware Manager enumerated zero targets.
- Add randomized clock phase and APB concurrency stress, broader randomized data beyond the fixed reference vectors, and the remaining CP × modulation bins. The current UVM test uses one nominal clock configuration. Procedural tests use separate nominal and fast-input clock configurations.

The handoff archive contains four clean-copy procedural suites of seven scenarios each, four UVM suites, four routed implementations, four matched power profiles, two nominal WDB/VCD traces, and their source and reports. The original project backup remains separate from the handoff archive.

## Reproduction

Run from the project root using Python and Vivado 2025.2. The commands create new output directories. Supply `--vivado-bin` when the installation is neither on PATH nor at the location detected by the Windows launcher.

```bat
run_vivado.bat --mode sim --fft-size 64 --waves
run_vivado.bat --mode sim --fft-size 128 --waves
run_vivado.bat --mode uvm --fft-size 64
run_vivado.bat --mode impl --part xc7a35tcpg236-1 --fft-size 64
run_vivado.bat --mode impl --part xc7a35tcpg236-1 --fft-size 128
run_vivado.bat --mode impl --part xc7a35tcpg236-1 --fft-size 64 --pipelined
run_vivado.bat --mode impl --part xc7a35tcpg236-1 --fft-size 128 --pipelined
run_vivado.bat --mode power --fft-size 64 --observe-ns 2000000 --checkpoint PATH_TO_BASELINE_POST_ROUTE_DCP
run_vivado.bat --mode power --fft-size 64 --pipelined --observe-ns 2000000 --checkpoint PATH_TO_PIPELINE_POST_ROUTE_DCP
```

Agent assistance in this audit covers the Windows runner, waveform and SAIF setup, Gray-pointer constraint lookup, and regression execution. Record personal design changes and independent reproduction in `CONTRIBUTIONS.md`.
