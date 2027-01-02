"""Bit-accurate model of the chip.

Every step uses integers, and drops the same bits as the SystemVerilog in src/, so the numbers match
exactly. check_rtl.py compares the two, and bit_errors.py measures how well it receives.
"""
import numpy as np

FS = 48000                  # Samples per second
SPS = 32                    # Samples per symbol, 1500 baud
PHASE_INC = 913             # 10.7 kHz carrier, round(f / FS * 2^12)
SYNC_WORD = 0x1ACFFC1D

# The mixer's rough cosine and sine for each eighth of a circle, where 2 stands for 1 and 1 stands for 1/2
WAVE_I = np.array([2, 1, -1, -2, -2, -1, 1, 2])
WAVE_Q = np.array([-1, -2, -2, -1, 1, 2, 2, 1])


def quantize(x):
    """Turns float samples in -1 to 1 into 8-bit integers, stopping at the max and min."""
    return np.clip(np.round(x * 128), -128, 127).astype(int)


def mixer(samples):
    """mixer_core: multiplies each sample by the rough cosine and sine."""
    theta = np.arange(len(samples)) * PHASE_INC % 4096
    octant = theta // 512
    return samples * WAVE_I[octant], samples * WAVE_Q[octant]


def average(x):
    """average_filter: average of the last 32 samples, once every 8 samples."""
    # Add up each group of 8 samples, and drop the lowest 4 bits
    groups = len(x) // 8
    sums = x[:groups * 8].reshape(groups, 8).sum(axis=1) >> 4

    # Add each group to the 3 before it, which makes 32 samples
    total = sums.copy()
    total[1:] += sums[:-1]
    total[2:] += sums[:-2]
    total[3:] += sums[:-3]
    return total >> 2


def symbol_timing(i, q):
    """symbol_timing: returns which filter results are kept, one per symbol."""
    loud = ((np.abs(i) >> 1) + (np.abs(q) >> 1)).tolist()
    averages = [0, 0, 0, 0]     # Average loudness of each position, times 16
    picks = []
    next_pick = 3
    for n in range(len(loud)):
        position = n % 4
        averages[position] += loud[n]
        averages[position] -= averages[position] >> 4
        if n == next_pick:
            picks.append(n)
            here = averages[position]
            if averages[(position + 2) % 4] > here:
                next_pick += 6
            elif averages[(position + 1) % 4] > here:
                next_pick += 5
            elif averages[(position + 3) % 4] > here:
                next_pick += 3
            else:
                next_pick += 4
    return np.array(picks)


def detect(i, q):
    """diff_detector: 1 when the phase flipped since the last symbol."""
    bits = np.zeros(len(i), dtype=int)      # The first symbol has nothing before it, so its bit is 0
    dot = i[1:] * i[:-1] + q[1:] * q[:-1]
    bits[1:] = dot < 0
    return bits


def deframe(bits):
    """deframer: returns every whole byte after the first sync word."""
    last_32 = 0
    for n, bit in enumerate(bits):
        last_32 = (last_32 * 2 + int(bit)) % 2 ** 32
        if last_32 == SYNC_WORD:
            rest = np.array(bits[n + 1:], dtype=np.uint8)
            whole_bytes = len(rest) // 8
            return np.packbits(rest[:whole_bytes * 8]).tobytes()
    return b""


def get_payload(data):
    """Done off the chip: reads the length from the first 2 bytes, and returns that many bytes after it."""
    length = int.from_bytes(data[:2], "big")
    return data[2:2 + length]


def receive(samples):
    """Runs the whole chip on integer samples and returns the numbers from every stage."""
    mix_i, mix_q = mixer(samples)
    avg_i = average(mix_i)
    avg_q = average(mix_q)
    picks = symbol_timing(avg_i, avg_q)
    bits = detect(avg_i[picks], avg_q[picks])
    return {"avg_i": avg_i, "avg_q": avg_q, "picks": picks, "bits": bits, "data": deframe(bits)}


def make_frame(payload):
    """Returns the bits of a frame, the same as PC/make_frame.py."""
    frame = b"\xFF" * 32 + b"\x1A\xCF\xFC\x1D" + len(payload).to_bytes(2, "big") + payload + bytes(4)
    return np.unpackbits(np.frombuffer(frame, np.uint8))


def transmit(bits, level_db=-9, ebn0_db=None, offset_hz=0, drift_ppm=0, delay=0, seed=1):
    """Makes DBPSK audio as floats, with 1.0 as full scale.

    level_db   peak level of the carrier
    ebn0_db    signal to noise ratio per bit, None for no noise
    offset_hz  carrier frequency error
    drift_ppm  how much faster the sender's clock runs, in parts per million
    delay      how many samples late the first symbol starts
    """
    bits = np.array(bits, dtype=int)
    flips = np.cumsum(bits) % 2         # A 1 flips the phase
    speed = 1 + drift_ppm * 1e-6
    samples = int(len(bits) * SPS / speed) + delay
    t = np.arange(samples) * speed
    symbol = np.clip((t - delay) // SPS, 0, len(bits) - 1).astype(int)

    amplitude = 10 ** (level_db / 20)
    carrier = 10700 + offset_hz
    signal = amplitude * (1 - 2 * flips[symbol]) * np.cos(2 * np.pi * (carrier / FS * t % 1) + 0.4)
    if ebn0_db is not None:
        noise_level = amplitude * np.sqrt(SPS / 4 / 10 ** (ebn0_db / 10))
        signal = signal + noise_level * np.random.default_rng(seed).standard_normal(samples)
    return signal
