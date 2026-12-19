#!/usr/bin/env python3
"""Annotate two views of the XSim handshake trace from --waves."""
import argparse
from bisect import bisect_left, bisect_right
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def read_trace(path):
    ids = {}
    trace = {}
    time = 0
    with path.open(encoding="ascii") as source:
        for row in source:
            row = row.strip()
            if row.startswith("$var "):
                _, _, width, code, name, *_ = row.split()
                if width == "1":
                    ids[code] = name
                    trace[name] = []
            elif row.startswith("#"):
                time = int(row[1:]) / 1000  # XSim trace resolution is 1 ps.
            elif row[:1] in ("0", "1", "x", "z") and row[1:] in ids:
                trace[ids[row[1:]]].append((time, int(row[0]) if row[0] in "01" else None))
    return trace


def at(signal, time, before=False):
    search = bisect_left if before else bisect_right
    index = search(signal, time, key=lambda event: event[0])
    return signal[index - 1][1] if index else None


def plot(trace, signals, axis, lo, hi):
    for row, name in enumerate(reversed(signals)):
        signal = trace[name]
        changes = [(lo, at(signal, lo)), *[(t, v) for t, v in signal if lo < t < hi], (hi, at(signal, hi))]
        axis.step([t for t, _ in changes], [row + 0.7 * v if v is not None else float("nan") for _, v in changes],
                  where="post", linewidth=1.3, color="#155a78")
    axis.set_yticks([row + 0.35 for row in range(len(signals))], list(reversed(signals)))
    axis.set_xlim(lo, hi)
    axis.set_ylim(-0.25, len(signals) + 0.3)
    axis.grid(axis="x", alpha=0.25)
    axis.set_xlabel("Simulation time (ns)")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("vcd", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--fft-size", type=int, choices=(64, 128), required=True)
    args = parser.parse_args()
    trace = read_trace(args.vcd)
    sample_edges = [t for t, value in trace["sample_clk"] if value == 1]
    core_edges = [t for t, value in trace["core_clk"] if value == 1]
    first_input_last = next(t for t in sample_edges if all(at(trace[name], t, True) == 1 for name in
                            ("s_axis_tvalid", "s_axis_tready", "s_axis_tlast")))
    first_output = next(t for t in core_edges if all(at(trace[name], t, True) == 1 for name in
                        ("m_axis_tvalid", "m_axis_tready")))
    first_stall = next(t for t in core_edges if at(trace["m_axis_tvalid"], t, True) == 1
                       and at(trace["m_axis_tready"], t, True) == 0)
    completes = next(t for t, value in trace["frame_done"] if value == 1)
    fig, (frame, stall) = plt.subplots(2, 1, figsize=(10, 6.3), layout="constrained")
    fig.suptitle(f"WaveCore {args.fft_size}-point receiver | XSim 2025.2", weight="bold")
    plot(trace, ["s_axis_tlast", "busy", "m_axis_tvalid", "frame_done"], frame,
         first_input_last - 170, completes + 260)
    for time, label, align in [(first_input_last, "Input TLAST accepted", "left"),
                               (first_output, "First output accepted", "right"),
                               (completes, "Frame complete", "right")]:
        frame.axvline(time, color="#a34f19", linewidth=1, linestyle="--")
        frame.text(time, 3.86, label, ha=align, fontsize=8, color="#7b3616")
    plot(trace, ["core_clk", "m_axis_tvalid", "m_axis_tready", "m_axis_tlast"], stall,
         first_stall - 20, first_stall + 120)
    stall.axvline(first_stall, color="#a34f19", linewidth=1, linestyle="--")
    stall.text(first_stall + 2, 3.86, "Backpressure at rising clock edge", fontsize=8, color="#7b3616")
    fig.savefig(args.output, dpi=160)


if __name__ == "__main__":
    main()
