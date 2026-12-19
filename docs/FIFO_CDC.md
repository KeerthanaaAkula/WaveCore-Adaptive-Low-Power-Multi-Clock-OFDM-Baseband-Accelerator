# Ingress FIFO payload CDC follow-up

The table below records the initial block-RAM FIFO implementation. See the [128-point timing follow-up](TIMING_128.md) for the current pipelined 128-point timing and CDC confirmation.

## What the routed reports showed

The earlier FIFO read asynchronously from distributed RAM written by the sample clock. Its combinational payload and TLAST then fed the core receiver and FFT write path. Vivado reported CDC-1, CDC-13, and CDC-15 for that topology. The old reports established a structural concern. The earlier functional tests did not observe dropped or corrupted data.

## Implementation

The FIFO now infers a simple dual-port block RAM. Its write port is clocked by `sample_clk` and its synchronous read port by `core_clk`. All 33 bits, including TLAST, travel through the same memory word and read enable. Gray-coded progress pointers still cross through two `ASYNC_REG` stages in each direction.

- The write pointer advances on a write handshake. The read side only fetches when that address is behind the synchronized write pointer.
- The RAM's read output acts as the output slot. The reader can fill an empty slot or replace a word on its transfer edge. While the receiver stalls, the read enable is low, and the output payload remains stable.
- The read pointer advances on consumer transfer. A prefetched word still occupies one FIFO address and the writer cannot reuse it until the updated pointer crosses back. The FIFO therefore holds exactly `2**AW` unconsumed words, including any prefetched word.
- Full and empty decisions may be conservative while pointers synchronize. A coordinated reset clears pointers and output validity before either domain can use old RAM contents. Top-level reset release is synchronized independently in each clock domain.

The implementation constrains only the two Gray pointer buses. Each bus has a 10 ns datapath-only limit and a 10 ns bus-skew limit between the actual launch register clock pins and first-stage synchronizer D pins. No CDC waivers or blanket asynchronous-clock exceptions were added. The Gray MSB can share the same register as the binary MSB, so the Tcl identifies launch registers through connectivity.

The standalone test drives the full 33-bit interface with changing TLAST, verifies exact capacity and prefetch behavior while stalled, and checks ordering through 3,000 transfers with repeated pointer wrap. The end-to-end testbench retains malformed-frame, stalled-output, active-reset, and recovery scenarios. The XSim UVM test retains its reference scoreboard, CP sweep, and queued configuration change.

Reference guidance on inference and CDC reporting is available in [AMD UG901](https://docs.amd.com/r/2025.2-English/ug901-vivado-synthesis/Memory-Inference-Capabilities) and [AMD UG906](https://docs.amd.com/r/2025.2-English/ug906-vivado-design-analysis/Report-Clock-Domain-Crossings).

## Verified results

All 28 XSim procedural scenarios and all four UVM suites passed across the two FFT sizes and both butterfly configurations. Each UVM suite checked 128 golden frames, 33 directed cyclic-prefix lengths, and two queued-configuration frames. All UVM reports showed zero warnings, errors, or fatals. The standalone post-synthesis UNISIM simulation also passed all 3,000 transfers and the eight-entry capacity check with the mapped RAMB18E1.

The out-of-context XC7A35T reports use 50 MHz and 100 MHz sample and core clocks. In both routed pipeline checkpoints, an independent Tcl audit verified one RAMB18E1 in simple-dual-port mode, with its actual read clock pin on `core_clk` and write clock pin on `sample_clk`. Vivado reported no routing errors in either pipeline checkpoint.

| Pipelined FFT | Previous payload findings¹ | Current payload findings | Setup WNS | Hold WHS | Worst pointer max-delay slack | Worst pointer skew slack |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 64-point | 90 | 0 | +0.425 ns | +0.099 ns | +8.718 ns | +9.069 ns |
| 128-point | 86 | 0 | +0.096 ns | +0.100 ns | +8.675 ns | +8.979 ns |

¹ Sum of CDC-1, CDC-13, and CDC-15 report entries, including the bundled payload and its control fanout. Both new pipeline reports contain two CDC-3 entries and two CDC-6 entries for the Gray synchronizers. The inter-clock timing summary includes seven timed endpoints per direction. The 128-point setup margin is narrow and applies to this out-of-context implementation.

The revised 64-point and 128-point pipeline use 1,080 and 1,183 LUTs, respectively, versus 1,129 and 1,236 with the old FIFO. Both use one RAMB18E1 (half a BRAM tile) and eight DSPs. The nominal RTL burst checks retained 6,445 ns and 14,765 ns last-input-to-last-output latency. The two-cycle FFT baseline routes also report only CDC-3 and CDC-6 with both pointer skew constraints met. Their setup WNS is −4.883 ns and −4.954 ns at 100 MHz.

The 64-point matched 2 ms power profiles were regenerated with the new FIFO. Vivado estimates 27 mW dynamic for continuous capture and 26 mW for operand hold in the two-cycle FFT. The pipelined FFT estimates are 24 mW and 23 mW. SAIF matched about 25% of routed nets and Vivado rated confidence Medium. Detailed estimates, design utilization, and timing are in the updated comparison CSVs and raw reports.

## Reproduce

Run these examples from the project directory using Vivado 2025.2. Repeat at `--fft-size 128` and omit `--pipelined` to exercise the other FFT architecture.

```bat
run_vivado.bat --mode sim --pipelined --fft-size 64 --waves
run_vivado.bat --mode uvm --pipelined --fft-size 64
run_vivado.bat --mode impl --pipelined --fft-size 64 --out build_fifo_route64
vivado -mode batch -source scripts/verify_fifo_cdc.tcl -tclargs build_fifo_route64/impl/post_route.dcp
run_vivado.bat --mode power --pipelined --fft-size 64 --observe-ns 2000000 --checkpoint build_fifo_route64/impl/post_route.dcp
```

For the standalone primitive check, create a short local run directory immediately under the project, change into it, then use the Vivado executables from the installation bin directory. Substitute the actual `glbl.v` from the installation.

```bat
vivado -mode batch -source ../scripts/vivado_fifo_netlist.tcl
xvlog -sv -d WC_FIFO_NETLIST fifo_funcsim.v ../tb/tb_fifo.sv PATH_TO_VIVADO/data/verilog/src/glbl.v
xelab -L unisims_ver work.tb_fifo work.glbl -s fifo_netlist
xsim fifo_netlist -runall -onfinish quit -onerror quit
```

## Scope

The remaining CDC-6 warnings describe the multi-bit Gray pointer synchronizers. Multiple source updates may be skipped by a slower destination, and the Gray encoding and routed delay/skew constraints support safe pointer observation. The report does not characterize analog metastability. Board-level validation, arbitrary unilateral resets, and a hardware MTBF claim remain outside this result.
