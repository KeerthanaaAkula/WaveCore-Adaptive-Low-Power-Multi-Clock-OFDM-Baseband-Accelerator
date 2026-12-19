# WaveCore design diagrams

```mermaid
flowchart LR
  subgraph Sample clock domain
    AXI[AXI4-Stream input] --> W[Write port and Gray pointer]
  end
  W --> RAM[Dual-clock block RAM]
  subgraph Core clock domain
    R[Synchronous RAM read and held output] --> CP[Frame checks and CP removal]
    CP --> FFT[Banked fixed-point FFT]
    FFT --> PILOT[Pilot correction and hard demapping]
    PILOT --> OUT[AXI4-Stream output]
    APB[APB4 registers] --> CP
    PILOT --> IRQ[Counters and IRQ]
    APB --> FFT
  end
  RAM --> R
  W -.->|write Gray pointer through two core-clock FFs| R
  R -.->|read Gray pointer through two sample-clock FFs| W
  AR[Global asynchronous reset] --> SR[Sample reset release synchronizer]
  AR --> CR[Core reset release synchronizer]
  SR --> W
  CR --> R
```

```mermaid
flowchart LR
  IN[Signed 16-bit I and Q] --> B[Bit reversal and bank select]
  B --> E[Even address parity RAM]
  B --> O[Odd address parity RAM]
  E --> REG[READ operand registers]
  O --> REG
  T[Q1.15 twiddle ROM] --> D[Complex multiply and rounding]
  REG --> D
  D --> WB[Sum/difference, half-scale and saturate]
  WB --> E
  WB --> O
  E --> NR[Natural-order read]
  O --> NR
```

```mermaid
flowchart LR
  MODEL[Python vectors and C++ cross-check] --> SEQ[UVM frame sequence]
  MODEL --> SB[Exact input/output scoreboard]
  SEQ --> DR[AXI4-Stream ingress driver]
  APB[APB sequence and driver] --> DUT[WaveCore DUT]
  DR --> DUT
  DUT --> INMON[Ingress monitor]
  DUT --> OUTMON[Egress monitor]
  INMON --> SB
  OUTMON --> SB
  SEQ --> COVER[Completed-frame configuration coverage]
  DUT --> SVA[AXI4-Stream and APB assertions]
```
