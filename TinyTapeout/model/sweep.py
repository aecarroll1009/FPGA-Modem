"""Measures bit error rate against bit width, to choose the widths for the chip.

Every version gets the same noisy signals, so they can be compared fairly.

Usage:  python sweep.py [final | widths] [-n BITS] [-e EBN0] [-j PROCESSES]
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
from dataclasses import replace

import numpy as np

from modem_model import FPGA, Config, bit_errors, quantize, receive, transmit

CONDITIONS = {
    "loud": {"level_db": -6},
    "normal": {"level_db": -20},
    "quiet": {"level_db": -36},
    "offset": {"level_db": -20, "offset_hz": 100},
    "drift": {"level_db": -20, "drift_ppm": 200, "delay": 12},
}
BLOCK = 25000               # Bits sent in one run
WIDE = replace(FPGA, in_bits=8, timing="loudest")


def chip(width, steps=8):
    """A version of the chip with the same width everywhere after the input."""
    return Config(in_bits=8, cordic=width, steps=steps, angle=12, mix=width, out=width,
                  timing="loudest", loud_bits=width + 1)


def final_table():
    """Versions of the whole chip."""
    table = {"FPGA, 16-bit input": FPGA, "wide, loudest timing": WIDE}
    for n in (13, 12, 11, 10):
        table[f"chip {n}-bit"] = chip(n)
    table["chip 12-bit, 6 steps"] = chip(12, steps=6)
    return table


def widths_table():
    """Changes one thing at a time."""
    table = {
        "FPGA, 16-bit input": FPGA,
        "FPGA, 8-bit input": replace(FPGA, in_bits=8),
        "+ |I|+|Q| timing": replace(FPGA, in_bits=8, timing="magnitude"),
        "+ loudest timing": WIDE,
    }
    for n in (14, 12, 11, 10):
        table[f"  cordic {n}"] = replace(WIDE, cordic=n, mix=n)
    for n in (8, 6, 5, 4):
        table[f"  steps {n}"] = replace(WIDE, steps=n)
    for n in (12, 10, 9, 8):
        table[f"  angle {n}"] = replace(WIDE, angle=n)
    for n in (12, 11, 10, 9):
        table[f"  filter out {n}"] = replace(WIDE, out=n)
    for n in (12, 10, 9, 8):
        table[f"  loudness {n}"] = replace(WIDE, loud_bits=n)
    return table


def run_block(job):
    """Sends one block of random bits to every version, and returns (errors, bits compared) for each."""
    condition, seed, ebn0, versions = job
    channel = CONDITIONS[condition]
    preamble = np.ones(256, dtype=int)
    data = np.random.default_rng(seed).integers(0, 2, BLOCK)
    bits = np.concatenate([preamble, data])
    audio = transmit(bits, ebn0_db=ebn0, seed=seed + 100, **channel)

    results = []
    for c in versions:
        rx = receive(quantize(audio, c.in_bits), c)
        results.append(bit_errors(rx, bits, channel.get("drift_ppm", 0), channel.get("delay", 0)))
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("table", nargs="?", default="final", choices=["final", "widths"])
    parser.add_argument("-n", type=int, default=100000, help="bits per condition")
    parser.add_argument("-e", type=float, default=8, help="Eb/N0 in dB")
    parser.add_argument("-j", type=int, default=4, help="processes to run at once")
    args = parser.parse_args()

    table = widths_table() if args.table == "widths" else final_table()
    versions = list(table.values())
    blocks = max(1, args.n // BLOCK)

    rates = {}              # Bit error rate in %, one list for each condition
    with ProcessPoolExecutor(args.j) as pool:
        for condition in CONDITIONS:
            jobs = [(condition, seed, args.e, versions) for seed in range(blocks)]
            totals = np.sum(list(pool.map(run_block, jobs)), axis=0)
            rates[condition] = 100 * totals[:, 0] / totals[:, 1]

    perfect = 50 * np.exp(-10 ** (args.e / 10))
    print(f"Bit error rate in %, Eb/N0 {args.e:g} dB, {blocks * BLOCK} bits each. Perfect DBPSK: {perfect:.3f}")
    header = " " * 22
    for condition in CONDITIONS:
        header += f"{condition:>9}"
    print(header)
    for row, name in enumerate(table):
        line = f"{name:22}"
        for condition in CONDITIONS:
            line += f"{rates[condition][row]:9.3f}"
        print(line)


if __name__ == "__main__":
    main()
