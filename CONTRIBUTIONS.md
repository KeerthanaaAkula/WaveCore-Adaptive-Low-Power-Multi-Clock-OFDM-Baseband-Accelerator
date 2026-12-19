# Contribution log

Record the design decision, its rationale, the exact command used to verify it, and the resulting artifact. Attribute AI-assisted changes and reviewer feedback.

| Date | Contributor | Change or experiment | Evidence |
| --- | --- | --- | --- |
| 2026-12-19 | Codex-assisted local audit | Windows tool invocation, simulator configurations, CDC constraint lookup, and assignment of verified versus pending results | `docs/LOCAL_AUDIT.md` and local regression logs |
| 2026-12-19 | Codex-assisted CDC follow-up | Dual-clock block-RAM FIFO with a core-clocked read output, pointer-only datapath constraints, capacity check, netlist and routed audit | `docs/FIFO_CDC.md` and current Vivado/XSim evidence |
| 2026-12-19 | Codex-assisted timing follow-up | Carry-free address selection for the 128-point pipeline, address identity check, and matched before/after burst regression | `docs/TIMING_128.md` and Vivado/XSim evidence |
