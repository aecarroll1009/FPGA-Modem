"""Bit-accurate model of the receive chain, with adjustable bit widths.

Every step uses integers, and drops the same bits as the SystemVerilog, so the numbers match exactly.
CHIP is the RTL in src/, and check_rtl.py compares the two. FPGA is the DE1-SoC version.
sweep.py tries other widths and measures their bit error rates.
"""
from dataclasses import dataclass

import numpy as np

FS = 48000                  # Samples per second
BAUD = 1500                 # Symbols per second
SPS = FS // BAUD            # Samples per symbol, 32
PHASE_INC = 0x391111        # 10.7 kHz carrier, round(f / FS * 2^24)
SYNC_WORD = 0x1ACFFC1D


@dataclass(frozen=True)
class Config:
    """Bit widths and methods for one version of the receiver."""
    in_bits: int = 16       # Input sample
    cordic: int = 18        # CORDIC x and y
    steps: int = 16         # CORDIC steps
    angle: int = 17         # CORDIC angle, 2^angle is a full circle
    mix: int = 17           # Mixer output, the top bits of the CORDIC output
    out: int = 17           # Filter output, the top bits of the 32-sample sum
    timing: str = "power"   # Symbol timing method: power, magnitude, or loudest
    loud_bits: int = 18     # Size of |I| + |Q| in the loudest method
    round: bool = False     # Round when dropping bits after the CORDIC and filter, instead of truncating


FPGA = Config()
CHIP = Config(in_bits=8, cordic=12, steps=8, angle=12, mix=12, out=12, timing="loudest", loud_bits=13)


def drop_bits(x, n, rounding=False):
    """Drops the bottom n bits. A negative n adds zeros instead."""
    if n <= 0:
        return x << -n
    if rounding:
        x = x + (1 << (n - 1))
    return x >> n


def quantize(x, bits):
    """Turns float samples in -1 to 1 into signed integers, stopping at the max and min."""
    full_scale = 1 << (bits - 1)
    return np.clip(np.round(x * full_scale), -full_scale, full_scale - 1).astype(np.int32)


def mixer(samples, c):
    """mixer_core and cordic_core: rotates each sample back by the carrier phase."""
    # The phase steps forward once per sample, 2^24 is a full circle
    theta = np.arange(len(samples), dtype=np.int64) * PHASE_INC % 2 ** 24
    theta = theta.astype(np.int32)

    # Rotate back by 0, 90, 180, or 270 degrees, which only swaps and negates
    s = drop_bits(samples, c.in_bits + 1 - c.cordic)
    quadrant = theta >> 22
    x = np.zeros_like(s)
    y = np.zeros_like(s)
    x[quadrant == 0] = s[quadrant == 0]
    y[quadrant == 1] = -s[quadrant == 1]
    x[quadrant == 2] = -s[quadrant == 2]
    y[quadrant == 3] = s[quadrant == 3]

    # Rotate back by the rest with the CORDIC
    residual = (theta % 2 ** 22) >> 10
    z = -drop_bits(residual, 14 - c.angle)
    for step in range(c.steps):
        atan = round(np.arctan(2.0 ** -step) / (2 * np.pi) * 2 ** c.angle)
        direction = np.where(z >= 0, 1, -1).astype(np.int32)
        x_next = x - direction * (y >> step)
        y_next = y + direction * (x >> step)
        x, y = x_next, y_next
        z = z - direction * atan

    biggest = max(np.abs(x).max(), np.abs(y).max())
    if biggest >= 2 ** (c.cordic - 1):
        raise OverflowError(f"CORDIC needs more than {c.cordic} bits")
    return drop_bits(x, c.cordic - c.mix, c.round), drop_bits(y, c.cordic - c.mix, c.round)


def average(x, c):
    """cic_decimate: average of the last 32 samples, once every 8 samples."""
    # Add up each group of 8 samples
    groups = len(x) // 8
    sums = x[:groups * 8].reshape(groups, 8).sum(axis=1, dtype=np.int32)

    # Add each group to the 3 before it, which makes 32 samples
    total = sums.copy()
    total[1:] += sums[:-1]
    total[2:] += sums[:-2]
    total[3:] += sums[:-3]
    return drop_bits(total, c.mix + 5 - c.out, c.round)


def early_late(i, q, c, votes=16):
    """The FPGA's symbol_timing: votes on whether the sample before or after the kept one is louder."""
    if c.timing == "magnitude":
        power = np.abs(i) + np.abs(q)
    else:
        power = i * i + q * q
    power = power.tolist()

    picks = []
    vote = 0
    late = 3                # The sample after the kept one
    while late < len(power):
        picks.append(late - 1)
        early_power = power[late - 2]
        late_power = power[late]
        if late_power > early_power:
            vote += 1
        elif late_power < early_power:
            vote -= 1

        # Move one sample once a side has won enough votes
        gap = 4
        if vote == votes:
            gap = 5
            vote = 0
        elif vote == -votes:
            gap = 3
            vote = 0
        late += gap
    return np.array(picks)


def loudest(i, q, c):
    """The chip's symbol_timing: keeps the loudest of the 4 sample positions, on average."""
    loud = drop_bits(np.abs(i) + np.abs(q), c.out + 1 - c.loud_bits).tolist()
    averages = [0, 0, 0, 0]     # Average loudness of each position, times 32
    picks = []
    next_pick = 3
    for n in range(len(loud)):
        position = n % 4
        averages[position] += loud[n] - (averages[position] >> 5)
        if n == next_pick:
            picks.append(n)
            # Find the loudest position, starting from this one so that a tie stays here
            best = 0
            for ahead in (1, 2, 3):
                if averages[(position + ahead) % 4] > averages[(position + best) % 4]:
                    best = ahead
            if best == 3:
                next_pick += 3          # 3 ahead is the same as 1 back
            else:
                next_pick += 4 + best
    return np.array(picks)


def symbol_timing(i, q, c):
    """Returns which filter outputs are kept, one per symbol."""
    i = i.astype(np.int64)
    q = q.astype(np.int64)
    if c.timing == "loudest":
        return loudest(i, q, c)
    return early_late(i, q, c)


def detect(i, q):
    """diff_detector: 1 when the phase flipped since the last symbol."""
    i = i.astype(np.int64)
    q = q.astype(np.int64)
    bits = np.zeros(len(i), dtype=int)      # The first symbol has nothing before it, so its bit is 0
    dot = i[1:] * i[:-1] + q[1:] * q[:-1]
    bits[1:] = dot < 0
    return bits


def deframe(bits):
    """deframer: returns the payload after the first sync word, or None if there is no sync word."""
    last_32 = 0
    for n, bit in enumerate(bits):
        last_32 = (last_32 * 2 + int(bit)) % 2 ** 32
        if last_32 == SYNC_WORD:
            rest = np.array(bits[n + 1:], dtype=np.uint8)
            whole_bytes = len(rest) // 8
            data = np.packbits(rest[:whole_bytes * 8]).tobytes()
            length = int.from_bytes(data[:2], "big") % 2 ** 14
            return data[2:2 + length]
    return None


def receive(samples, c):
    """Runs the whole chain on integer samples and returns the numbers from every stage."""
    mix_i, mix_q = mixer(samples, c)
    iq_i = average(mix_i, c)
    iq_q = average(mix_q, c)
    picks = symbol_timing(iq_i, iq_q, c)
    sym_i = iq_i[picks]
    sym_q = iq_q[picks]
    return {
        "mix_i": mix_i, "mix_q": mix_q,
        "iq_i": iq_i, "iq_q": iq_q,
        "picks": picks,
        "sym_i": sym_i, "sym_q": sym_q,
        "bits": detect(sym_i, sym_q),
    }


def transmit(bits, level_db=-6, ebn0_db=None, offset_hz=0, drift_ppm=0, delay=0, seed=1):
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
    carrier = PHASE_INC / 2 ** 24 * FS + offset_hz
    signal = amplitude * (1 - 2 * flips[symbol]) * np.cos(2 * np.pi * (carrier / FS * t % 1) + 0.4)
    if ebn0_db is not None:
        noise_level = amplitude * np.sqrt(SPS / 4 / 10 ** (ebn0_db / 10))
        signal = signal + noise_level * np.random.default_rng(seed).standard_normal(samples)
    return signal


def bit_errors(rx, bits, drift_ppm=0, delay=0, skip=256):
    """Returns (errors, bits compared). skip leaves out the preamble, while the timing settles."""
    # Work out which sent symbol each kept sample is from, using the middle of its 32-sample average
    middle = (rx["picks"] * 8 + 7 - 15.5) * (1 + drift_ppm * 1e-6) - delay
    symbol = (middle // SPS).astype(int)
    use = (symbol >= skip) & (symbol < len(bits))
    errors = rx["bits"][use] != np.array(bits)[symbol[use]]
    return int(errors.sum()), int(use.sum())
