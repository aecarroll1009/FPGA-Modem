"""Measures bit error rate against bit width, to choose the widths for the chip.

Every Config gets the same noisy signals, so small differences between rows are real.

Usage:  python sweep.py [widths | final] [-n BITS] [-e EBN0]
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
from dataclasses import replace
from itertools import groupby

import numpy as np

from modem_model import FPGA, Config, bit_errors, quantize, receive, transmit

CONDITIONS = {
    "loud": dict(level_db=-6),
    "normal": dict(level_db=-20),
    "quiet": dict(level_db=-36),
    "offset": dict(level_db=-20, offset_hz=100),
    "drift": dict(level_db=-20, drift_ppm=200, delay=12),
}
WIDE = replace(FPGA, in_bits=8, timing="loudest")

WIDTHS = {"FPGA, 16-bit input": FPGA, "FPGA, 8-bit input": replace(FPGA, in_bits=8),
          "+ |I|+|Q| timing": replace(FPGA, in_bits=8, timing="magnitude"), "+ loudest timing": WIDE}
WIDTHS |= {f"  cordic {n}": replace(WIDE, cordic=n, mix=n) for n in (14, 12, 11, 10)}
WIDTHS |= {f"  steps {n}": replace(WIDE, steps=n) for n in (8, 6, 5, 4)}
WIDTHS |= {f"  angle {n}": replace(WIDE, angle=n) for n in (12, 10, 9, 8)}
WIDTHS |= {f"  filter out {n}": replace(WIDE, out=n) for n in (12, 11, 10, 9)}
WIDTHS |= {f"  loudness {n}": replace(WIDE, loud_bits=n) for n in (12, 10, 9, 8)}


def chip(width, steps=8, loud=None):
    return Config(in_bits=8, cordic=width, steps=steps, angle=12, mix=width, out=width, timing="loudest",
                  loud_bits=loud or width + 1)


FINAL = {"FPGA, 16-bit input": FPGA, "wide, loudest timing": WIDE}
FINAL |= {f"chip {n}-bit": chip(n) for n in (13, 12, 11, 10)}
FINAL |= {"chip 12-bit, 6 steps": chip(12, steps=6), "chip 12-bit, loud 12": chip(12, loud=12),
          "chip 12-bit, loud 11": chip(12, loud=11)}


def run(job):
    condition, seed, bits_each, ebn0, configs = job
    channel = CONDITIONS[condition]
    bits = np.concatenate([np.ones(256, int), np.random.default_rng(seed).integers(0, 2, bits_each)])
    audio = transmit(bits, ebn0_db=ebn0, seed=seed + 100, **channel)
    timing = {k: channel[k] for k in ("drift_ppm", "delay") if k in channel}
    return condition, [bit_errors(receive(quantize(audio, c.in_bits), c), bits, **timing) for c in configs]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("which", nargs="?", default="final", choices=["widths", "final"])
    ap.add_argument("-n", type=int, default=100000, help="bits per condition")
    ap.add_argument("-e", type=float, default=8, help="Eb/N0 in dB")
    ap.add_argument("-j", type=int, default=4, help="processes")
    args = ap.parse_args()

    table = WIDTHS if args.which == "widths" else FINAL
    block = 25000
    jobs = [(c, s, block, args.e, list(table.values())) for c in CONDITIONS for s in range(max(1, args.n // block))]
    with ProcessPoolExecutor(args.j) as pool:
        done = list(pool.map(run, jobs))
    totals = {c: np.sum([r for _, r in group], axis=0) for c, group in groupby(done, key=lambda d: d[0])}

    print(f"Bit error rate in %, Eb/N0 {args.e:g} dB, {args.n} bits each. Perfect DBPSK: {50 * np.exp(-10 ** (args.e / 10)):.3f}")
    print(f"{'':22}" + "".join(f"{c:>9}" for c in CONDITIONS))
    for k, name in enumerate(table):
        print(f"{name:22}" + "".join(f"{100 * totals[c][k][0] / totals[c][k][1]:9.3f}" for c in CONDITIONS))


if __name__ == "__main__":
    main()
