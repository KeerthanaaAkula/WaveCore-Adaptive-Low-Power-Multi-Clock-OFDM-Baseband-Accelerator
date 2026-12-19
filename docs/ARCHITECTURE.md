# Architecture and interface specification

## Clock and stream
50 MHz sample and 100 MHz core/APB/output are example targets. TBs use several ratios. Input TDATA[15:0] is signed I, [31:16] signed Q. TLAST marks final accepted sample, frame length CP+N, CP 0..32, N build-time 64/128. Source holds data/last while valid and stalled. Full FIFO backpressures. Early TLAST discards frame; missing TLAST drains until next TLAST; global reset needed if source permanently abandons a frame. Global reset asserted to both domains, independently synchronized release. No unilateral-domain reset. Memories not cleared; every valid frame overwrites all FFT storage. Output natural-order bins 2..N-1; DC 0 and pilot 1 suppressed. TUSER[11:4] bin number, [3:0] demapped bits; TLAST on bin N−1. Rejected frame emits no output.

## Ingress FIFO

The ingress FIFO uses a dual-clock block RAM with a synchronous read output in the core domain. A prefetched beat stays allocated until the consumer handshakes, so the advertised FIFO depth includes that beat. See the [FIFO CDC follow-up](FIFO_CDC.md) for the pointer protocol, constraints, and verification.

## FFT
Q1.15 16-bit signed complex integers; coefficients rounded/saturated Q1.15 exponential table of 128 points, 64-point FFT uses even entries. In-place DIT, input bit reversed. For butterfly a,b and twiddle w, t=b*w right-shift 15 with nearest rounding (ties toward positive infinity). u=(a+t)/2, v=(a−t)/2, rounded and saturated to signed 16 bits. Each stage divides by 2, so output normalized FFT/N. READ captures operands; WRITE performs multiply/round/store. N log2(N)/2 butterflies; 64-point 192/384 state cycles, plus surrounding overhead; 128-point 448/896. Single time-multiplexed butterfly. No 128-point streaming throughput claim.

Parity bank optimization: butterfly address pair differs in exactly one bit (power-of-two stride); XOR parity of address chooses bank, lower L-1 bits choose word. Dropped top bit recoverable from parity and low bits. One write per bank with read port reused in idle for output bins; enables distributed RAM inference. Baseline required multiple writes to same array.

## Modulation and correction
Pilot bin 1 known real 1024 after normalized FFT. Multiply each output by conjugate of received pilot /1024, correcting common phase but not independently normalizing magnitude. Reject pilot if both I and Q magnitudes <128. No frequency-selective equalization or CFO estimator. QPSK ±768 sign bits (I bit1, Q bit0), high bits zero. 16-QAM ±256/±768; bit3 I sign, bit2 I outer (abs≥512); bit1 Q sign, bit0 Q outer. Educational bit mapping. Python transmitter builds spectrum, inverse FFT × N, applies a phase rotation and AWGN, quantizes to signed samples, adds CP.

## Low switching and control
CTRL.enable=0 stops starting frames, allows active frame to finish; queued samples remain until restart/reset. CTRL.low_power=1 holds FFT operands outside READ and isolates phase correction when not needed. Baseline captures operands continuously. Frame-boundary config snapshot prevents mid-frame mode changes. Counter measures enabled register capture cycles only; not watts. No arbitrary FPGA clock gating, no voltage scaling.

FSM: IDLE → FILL → START → WAIT_FFT → PILOT → OUTPUT → IDLE. Error DROP drains until TLAST. BIST while disabled/not busy injects impulse 16384+j0 then zeros, checks every normalized bin 16384/N+j0. Does not cover FIFO or demap; ROM demo separately exercises the end-to-end baseband path.

## APB4 register map

Active PSEL && PENABLE with PREADY after reset; zero wait. PSTRB byte writes. Invalid address, CP >32, reserved CONFIG bits, RO writes, illegal BIST request return PSLVERR. CTRL reserved bits masked. W1C event set wins simultaneous clear. Counters wrap modulo 2^32.

| Addr (hex) | Name | Access | Details |
|---|---|---|---|
| 00 | CTRL | RW | bit0 enable, bit1 low power, bit2 write pulse BIST (self-clearing), bit3 IRQ enable, reset 2 |
| 04 | STATUS | RO | bit0 busy, bits4:1 sticky flags, bit5 last BIST fail |
| 08 | CONFIG | RW | CP[7:0], bit8 pilot correction, bit9 16-QAM, reserved zero; reset 0x110 |
| 0C | FRAME_COUNT | RO | completed valid frames |
| 10 | CYCLE_COUNT | RO | accumulated busy core cycles (incl BIST) |
| 14 | IRQ_STATUS | W1C | bit0 done, bit1 frame error, bit2 BIST done, bit3 BIST fail |
| 18 | ERROR_COUNT | RO | malformed weak-pilot or BIST fail |
| 1C | BUTTERFLIES | RO | latest FFT progress |
| 20 | ACTIVITY | RO | FFT operand-capture-enable cycles |
| 24 | FFT_SIZE | RO | build-time N |

Firmware callback interface is host-mock tested. Actual CPU MMIO mapping/barriers remain board/OS-specific. Scan demo shifts 8 cells; scratch-memory test is write-0, ascending read-0/write-1, descending read-1/write-0, ascending read-0. It detects XOR fault at address 7; this is standalone pedagogical testability, not ATPG/production DFT.
