# 128-point FFT pipeline timing follow-up

At the same 100 MHz core and 50 MHz sample clock constraints, the 128-point pipelined build gained **0.428 ns** of post-route setup slack on `xc7a35tcpg236-1` using Vivado 2025.2. The nominal and saturated XSim burst summaries match the previous build exactly.

## Change and timing evidence

The previous worst path started at the FFT `group_base` register, traversed butterfly-address arithmetic and distributed FFT RAM, and ended at the receiver's `frame_error` register through the weak-pilot decision. Three carry primitives appeared along that path. The new address logic replaces the two sums with bitwise OR for the pipelined 128-point configuration.

For half-span `h = 2^stage`, `group_base` is a multiple of `2h` and `j` ranges from `0` to `h−1`. The fields do not overlap, so `group_base + j = group_base | j`. Bit `h` is clear in that address, so the partner is `addr_a | h`. The testbench asserts the new and old formulas agree throughout every active 128-point pipelined transform. The three-cycle butterfly schedule and one-bin-per-core-clock output interface are unchanged. The 64-point and two-cycle configurations retain their prior address logic.

| Routed metric at 100 MHz | Previous BRAM-FIFO build | Carry-free address build |
| --- | ---: | ---: |
| Setup WNS | +0.096 ns | **+0.524 ns** |
| Hold WHS | +0.100 ns | +0.100 ns |
| Setup or hold failing endpoints | 0 | 0 |
| LUTs | 1,183 | 1,122 |
| Registers | 405 | 405 |
| DSPs | 8 | 8 |
| Block RAM tiles | 0.5 | 0.5 |

The new longest setup path starts at `tw_latched_reg[1]` and ends at the registered FFT rotation result. No additional pipeline stage, timing exception, or clock constraint was introduced. Vivado reported zero nets with routing errors.

## Throughput and verification

| 128-point pipelined burst measure | Before | After |
| --- | ---: | ---: |
| Input beats / verified output beats per test | 9,216 / 8,064 | 9,216 / 8,064 |
| Nominal burst wall time, 64 frames at period 14 | 2,594,965 ns | 2,594,965 ns |
| Nominal input stalls | 0 | 0 |
| Saturated burst wall time, 64 frames at period 1 | 1,053,345 ns | 1,053,345 ns |
| Saturated input stall cycles | 42,714 | 42,714 |
| Last-input-to-last-output latency | 14,765 ns | 14,765 ns |

Wall time here is simulated time from the first accepted input to the last output. Both tests ran at the same clocks, FIFO depth, and offered load. The complete pass lines were compared verbatim before and after.

The 28 procedural scenarios and four UVM suites cover both sizes and both FFT architectures. The revised configuration passed bit-exact vectors, the address identity assertion, reset and backpressure cases, the cyclic-prefix sweep, and the queued-configuration check. Its UVM run checked 20,538 output beats and reported zero warnings, errors, or fatals.

The routed CDC audit found one dual-clock SDP RAMB18E1 on the expected clock pins and only the previous CDC-3 and CDC-6 Gray-pointer entries. Both pointer buses meet their existing limits. The worst max-delay slack is +8.853 ns, and worst bus-skew slack is +9.086 ns. No CDC waivers were added.

The handoff includes the previous 128-point timing, utilization, CDC, skew, and burst reports for comparison. The other three routed configurations and the 64-point power estimates remain the previously verified FIFO-revision artifacts. The timing results constrain the internal out-of-context design; board I/O and hardware validation require a separate integration run.

```bat
run_vivado.bat --mode sim --pipelined --fft-size 128 --waves
run_vivado.bat --mode uvm --pipelined --fft-size 128
run_vivado.bat --mode impl --pipelined --fft-size 128 --out build_timing128
vivado -mode batch -source scripts/verify_fifo_cdc.tcl -tclargs build_timing128/impl/post_route.dcp
```
