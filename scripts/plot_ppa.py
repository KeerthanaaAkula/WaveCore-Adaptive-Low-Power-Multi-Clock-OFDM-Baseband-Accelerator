#!/usr/bin/env python3
"""Plot audited Vivado implementation and SAIF power comparison tables."""
import argparse
import csv
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def read_table(path):
    with path.open(newline="", encoding="utf-8") as source:
        return list(csv.DictReader(source))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    reports = Path(__file__).resolve().parents[1] / "reports"
    timing = read_table(reports / "vivado_timing_comparison.csv")
    power = read_table(reports / "vivado_power_comparison.csv")
    fig, (sta, estimate) = plt.subplots(1, 2, figsize=(9.4, 3.9), layout="constrained")
    fig.suptitle("WaveCore on XC7A35T | Vivado 2025.2 out-of-context", fontweight="bold")
    for arch, color, shift in [("baseline", "#946039", -0.18), ("pipelined", "#186983", 0.18)]:
        slacks = [float(row["wns_ns"]) for row in timing if row["architecture"] == arch]
        bars = sta.bar([shift, 1 + shift], slacks, width=0.33, color=color, label=arch.title())
        sta.bar_label(bars, fmt="%.3f", padding=3, fontsize=8)
        watts = [float(row["dynamic_mw"]) for row in power if row["architecture"] == arch]
        bars = estimate.bar([shift, 1 + shift], watts, width=0.33, color=color)
        estimate.bar_label(bars, fmt="%.0f", padding=3, fontsize=8)
    sta.axhline(0, color="#32363a", linewidth=0.9)
    sta.set(xticks=[0, 1], xticklabels=["64 points", "128 points"], ylim=(-6, 2),
            ylabel="Worst setup slack (ns)", title="100 MHz processing target")
    sta.legend(loc="lower center", frameon=False, ncol=2, fontsize=8)
    estimate.set(xticks=[0, 1], xticklabels=["Continuous capture", "Operand hold"], ylim=(0, 32),
                 ylabel="Estimated dynamic power (mW)", title="64 points · 2 ms workload")
    estimate.text(0.5, 0.93, "25% SAIF net match · medium confidence", transform=estimate.transAxes,
                  ha="center", fontsize=8, color="#51575b")
    for axis in (sta, estimate):
        axis.spines[["top", "right"]].set_visible(False)
        axis.grid(axis="y", color="#dce2e6", alpha=0.55)
        axis.set_axisbelow(True)
    fig.savefig(args.output, dpi=160)


if __name__ == "__main__":
    main()
