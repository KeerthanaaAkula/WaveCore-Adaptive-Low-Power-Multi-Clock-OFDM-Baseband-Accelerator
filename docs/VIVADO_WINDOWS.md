# Windows/Vivado 2025.2 handoff

## First run
1. Extract the folder into D:\WaveCore (or any short path). In Windows CMD, cd /d D:\WaveCore.
2. Check Python with python --version. Set VIVADO_BIN to actual install bin. Your earlier Vivado path was D:\2025.2\Vivado\bin; adjust if different.
3. run_vivado.bat --mode sim --fft-size 64
4. run_vivado.bat --mode uvm --fft-size 64
5. run_vivado.bat --mode impl --part xc7a35tcpg236-1 --fft-size 64
6. run_vivado.bat --mode power --part xc7a35tcpg236-1 --fft-size 64

The runner creates unique output folders and verifies testbench PASS markers. Use a short checkout path on Windows to reproduce the UVM build and use `--waves` for a WDB and the first 50 microseconds of nominal VCD. Use `--pipelined` to reproduce the timing-closing architecture and `--observe-ns 2000000` for the matched N=64 SAIF comparison. The [FIFO CDC follow-up](FIFO_CDC.md) records the current commands, XSim results, and routed timing. The [initial local audit](LOCAL_AUDIT.md) preserves the earlier distributed-RAM results.

## Vivado GUI Tcl console alternative
For hardware-only OOC flow you can use:
    cd {D:/WaveCore}
    set argv [list xc7a35tcpg236-1 64 [file normalize build_vivado/manual_impl]]
    set argc [llength $argv]
    source scripts/vivado_impl.tcl

Use an empty output path and open the generated checkpoint from GUI.

## Report checklist
- Confirm part and clock periods (sample 20ns / core 10ns); verify all clocks exist.
- Inspect post_route_timing.rpt WNS/TNS/WHS/THS (including asynchronous-path classification), post_route_check_timing, route status, timing exceptions, CDC, bus skew, DRC and methodology.
- No unconstrained INTERNAL endpoints, no unexplained CDC warnings, zero route errors, and nonnegative setup/hold for applicable timed paths are targets. Do not suppress violations just to get green.
- CDC constraints intentionally avoid blanket asynchronous clock groups that override max-delay constraints; pointer matching must succeed. If pointer hierarchy changes inspect get_cells -hier and adjust patterns; don't remove checks.
- The dual-clock FIFO data path relies on synchronized pointer protocol and bounded physical datapath delay. Simulation cannot emulate analog metastability. Review synchronizer topology, ASYNC_REG placement, Gray bus skew and reset handling with experienced engineer.
- Missing I/O delays/pin settings are expected in OOC. Actual board deployment needs board constraints. Never claim full chip/board closure based on an OOC report.
- Power: matched PROFILE=1 vs PROFILE=2 XSim SAIF files, same routed DCP and workload. Check read_saif net matching, report confidence, operating conditions and dynamic power. A poorly matched SAIF is not trustworthy. If valid, estimated energy per frame = estimated dynamic watts × matched simulation time / frames. These are estimated, not measured.

## Physical demonstration
The demo feeds a known ROM vector through AXI/FIFO/FFT into an internal expected-result check. LED0 PASS, LED1 FAIL, LED2 running, LED3 heartbeat. It uses a single board clock. A real board may need inverted LED or reset polarity. Use official board master XDC (clock/pins/I/O standard/config voltage). Copy and complete constraints/board_template.xdc; do not use dummy pins. Then:

    run_vivado.bat --mode board --part YOUR_EXACT_PART --board-xdc D:\path\your_board.xdc

The flow attempts bitstream only with actual board constraints. Program selected board in Vivado Hardware Manager, test reset and LED result. Capture photos/video and if available ILA evidence. Zynq PYNQ-Z2 requires xc7z020clg400-1 device support and verified board clock/pin constraints; no claim of physical Zynq test.

## What to upload on GitHub
RTL, reference, verification, firmware and scripts, README, logs and concise result tables. Keep generated xsim.dir, binary checkpoints, raw large VCD/SAIF and backup journals out of Git by default. Link selected reports or release artifact. Review logs for local username/host paths.
