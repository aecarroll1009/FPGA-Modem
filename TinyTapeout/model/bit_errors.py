"""Measures how well the chip receives, using the model: bit errors, and how many frames are lost.

Usage:  python bit_errors.py
"""
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from modem_model import SPS, get_payload, make_frame, quantize, receive, transmit

BLOCKS = 4
BITS = 25000                # Bits in each block
EBN0 = 8                    # Noise for the bit error test, in dB

CONDITIONS = {
    "-6 dB level": {"level_db": -6},
    "-12 dB level": {"level_db": -12},
    "-18 dB level": {"level_db": -18},
    "-24 dB level": {"level_db": -24},
    "100 Hz offset": {"offset_hz": 100},
    "200 ppm drift": {"drift_ppm": 200, "delay": 12},
}


def count_errors(job):
    """Sends one block of random bits. Returns (errors, bits compared)."""
    condition, seed = job
    channel = CONDITIONS[condition]
    preamble = np.ones(256, dtype=int)
    bits = np.concatenate([preamble, np.random.default_rng(seed).integers(0, 2, BITS)])
    rx = receive(quantize(transmit(bits, ebn0_db=EBN0, seed=seed + 100, **channel)))

    # Work out which sent symbol each kept result is from, using the middle of its 32-sample average
    speed = 1 + channel.get("drift_ppm", 0) * 1e-6
    middle = (rx["picks"] * 8 + 7 - 15.5) * speed - channel.get("delay", 0)
    symbol = (middle // SPS).astype(int)
    use = (symbol >= 256) & (symbol < len(bits))
    errors = rx["bits"][use] != bits[symbol[use]]
    return errors.sum(), use.sum()


def count_lost_frames(job):
    """Sends 20 short frames, each after some noise, like on a real line. Returns how many were lost."""
    ebn0, delay = job
    rng = np.random.default_rng(1000 * ebn0 + delay)
    lost = 0
    for n in range(20):
        payload = rng.integers(0, 256, 8, dtype=np.uint8).tobytes()
        level = [-6, -12, -18][n % 3]
        audio = transmit(make_frame(payload), level, ebn0, seed=int(rng.integers(1e9)))
        noise_level = 10 ** (level / 20) * np.sqrt(SPS / 4 / 10 ** (ebn0 / 10))
        before = noise_level * rng.standard_normal(2000 + delay)
        rx = receive(quantize(np.concatenate([before, audio])))
        if get_payload(rx["data"]) != payload:
            lost += 1
    return lost


def main():
    with ProcessPoolExecutor() as pool:
        perfect = 50 * np.exp(-10 ** (EBN0 / 10))
        print(f"Bit errors at Eb/N0 {EBN0} dB, {BLOCKS * BITS} bits each. Perfect DBPSK is {perfect:.3f}%")
        for condition in CONDITIONS:
            jobs = [(condition, seed) for seed in range(BLOCKS)]
            errors, total = np.sum(list(pool.map(count_errors, jobs)), axis=0)
            print(f"  {condition:15} {100 * errors / total:.3f}%")

        print("Frames lost, with every possible arrival time")
        for ebn0 in (12, 14, 40):
            jobs = [(ebn0, delay) for delay in range(SPS)]
            print(f"  Eb/N0 {ebn0} dB     {sum(pool.map(count_lost_frames, jobs))} of {20 * SPS}")


if __name__ == "__main__":
    main()
