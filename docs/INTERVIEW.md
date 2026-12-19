# Qualcomm interview and personal engineering checklist

## Explain these without relying on a script
1. Why OFDM uses IFFT at transmitter and FFT at receiver; what CP removes and what it cannot solve.
2. Complex radix-2 butterfly, bit reversal, stage scaling, signed Q1.15 rounding/saturation and numerical error.
3. Why parity banking guarantees operands in separate banks; why low address bits plus parity uniquely identify an index.
4. Why 64-point operation requires 192 butterflies, and which cycles add latency. Explain 128-point throughput limitations.
5. What the pilot multiplication does, why deep fade causes reject, and why phase correction is not full channel estimation.
6. How AXIS ready/valid/TLAST works under backpressure; APB setup/access, PSTRB, W1C and illegal addressing.
7. Binary vs Gray counters, first/second synchronizer, full equation with inverted upper bits, FIFO reset contract; why simulation cannot prove metastability tolerance.
8. Why the 16-slot FIFO was insufficient at 10 MS/s and how the 64-slot version changed input buffering, not computation throughput.
9. Operand hold vs forced-zero isolation. Why toggling to zero and restoring can increase bit transitions. Distinguish VCD from SAIF-estimated dynamic power and lab watts.
10. Difference between structural check, partial synthesis mapping, fully mapped utilization, place-route STA and actual hardware validation.
11. Setup/hold slack, CDC paths, bus skew, max-delay datapath-only, why not use false paths to hide errors.
12. UVM driver, monitor, sequencer, scoreboard, constrained random, SVA and coverage. Run UVM yourself before claiming UVM verification.
13. What the known-answer FFT BIST covers and the difference between diagnostic self-test, scan, MBIST and commercial ATPG.
14. Test and explain real failures and fixes, then add at least one independent feature/test and commit it with evidence.

## Technical follow-ups to practice

**Why do the parity banks avoid write conflicts?** A radix-2 butterfly at stage `s` pairs addresses that differ only in bit `s`. Flipping one bit flips the XOR reduction of the address. The low address bits index a position within each bank. Overall parity and those low bits together determine the omitted high bit, so the mapping is one-to-one. Show the address pair for stage 3 and identify the bank and row for each operand.

**Where is precision lost?** Samples and coefficients are signed fixed-point. The complex multiply keeps full-width intermediate products, rounds the Q1.15 coefficient result, then the butterfly sum and difference are divided by two with rounding and saturation. Scaling every stage gives a nominal `1/N` normalization and headroom. Each rounding point matters for extreme inputs. Changing operation order or shortening a signed intermediate requires a renewed bit-exact comparison. Describe why the independent recursive C++ model and the Python iterative model add confidence, and how both could still share a mistaken specification.

**What fixed the measured timing failure?** Baseline paths ran from a twiddle address register through ROM decoding, a DSP, carries for complex rotation and scaling, and a distributed-RAM write pin. The optional stage registers the rounded rotation before final sum, difference, and saturation. That stage adds a cycle per butterfly. A later 128-point change replaced the butterfly address sums with logic using disjoint address fields. This second change improved routed setup slack from +0.096 to +0.524 ns at 100 MHz with identical burst throughput. Explain why the stage adds a cycle while the address change does not.

**What protects the cross-domain payload?** Binary pointers address the memory. Registered Gray pointers cross through two synchronizer registers. The read side fetches a word after the synchronized write pointer makes it visible. The writer reuses space after the synchronized read pointer releases it. One-bit Gray transitions at the source still need physical skew control. The old distributed RAM drove an asynchronous payload into core logic. In the new FIFO, the payload crosses inside a dual-clock hard RAM with a synchronous, core-clocked output. Explain why prefetch does not release the RAM address before the handshake and why BRAM capacity plus a prefetched word is still exactly the advertised depth.

**What happens when firmware writes configuration while frames are in flight?** The frame in processing retains its latched configuration. Ingress FIFO entries contain only IQ and TLAST, so queued frames pick up configuration when the core starts consuming them. The directed test accepts the first beat of a second frame while the first is active, changes the modulation over APB, and checks different expected TUSER decisions for the two frames. A product requiring per-ingress-frame configuration could carry frame metadata or define a software drain/commit handshake.

**How do you distinguish coverage from correctness?** State which output fields the scoreboard compares. Explain the sample event and bins for the configured covergroup. Its 100% result covers five selected CP lengths and the declared crosses. A separate sweep exercises all 33 CP lengths with QPSK, and explicit CP-by-modulation counters expose the remaining 16-QAM holes. Reset during output backpressure has a procedural test with an explicit empty/recovery check. Coverage does not establish that every untested sequence is safe.

**What can you say about power?** The matched XSim runs count operand register captures directly and save SAIF. Vivado estimates dynamic and static watts from the routed netlist and annotated activity. Both power comparisons matched about one-quarter of routed nets, with Medium report confidence. A capture-count reduction is strong workload evidence for the enable mechanism. A watt delta remains a tool estimate subject to routing, annotation and operating assumptions. Board measurements require an identified board and a repeatable current and voltage measurement method.

**How would you improve the next bottleneck?** The 64-point pipeline's worst path moves to the pilot/error logic and its sample memory read. Read the exact path report before proposing a fix. Consider registering the output of the pilot read and account explicitly for one more control state, output latency, and the unchanged burst-rate target. For sustained throughput, estimate frame service time and FIFO depth before considering double-buffering or a second butterfly. Show a proposed regression and comparison plan with a frozen baseline.

## Resume (after personal hands-on verification)
Adaptive Low-Switching Multi-Clock OFDM Baseband Accelerator | GitHub
- Implemented a frame-aligned 64/128-point fixed-point receiver with AXI4-Stream/APB4, parity-banked FFT, asynchronous FIFO, pilot correction and QPSK/16-QAM demapping.
- Verified 256 unique frames (24,064 complex bins) against Python and independent C++ references; validated 10 MS/s continuous RTL stimulus and randomized backpressure/clock ratios.
- Reduced selected FFT RTL signal transitions 22.3% through operand holding; documented partial synthesis storage optimization, SVA checks and diagnostic self-test.

The local XSim UVM runs passed both FFT sizes with 128 golden frames and a 33-length CP sweep per size, zero UVM errors or fatals, and 100% of the defined frame covergroup bins. Explain that group's CP, modulation, pilot, low-power and gap scope before quoting coverage. Use `LOCAL_AUDIT.md` for current timing and power evidence. Acknowledge assisted changes and identify which experiments you reproduced personally.

Resume wording you can adapt after reproducing the measurements: “Validated a 64/128-point fixed-point OFDM accelerator against independent reference models and XSim UVM. Implemented a dual-clock block-RAM ingress FIFO with Gray-pointer CDC and verified the optional FFT pipeline at 100 MHz internal timing on XC7A35T.” Describe your own contribution accurately.

## Contribution log template
| Date | Change I personally made | Bug or requirement | Test evidence / report | Git commit |
|---|---|---|---|---|
| | | | | |

Recommended next personally-owned steps: run XSim and UVM, add a coverage hole test, manually inspect critical path and CDC, close board pin constraints and program a board. Then compare the new design against this frozen baseline.
