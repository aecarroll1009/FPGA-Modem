"""Bit-accurate model of the receive chain, with adjustable bit widths.

Every step uses integers, and the same shifts and truncations as the SystemVerilog. CHIP is the
RTL in src/, and check_rtl.py compares the two. FPGA is the DE1-SoC version. Other Configs are
candidates for the chip, and sweep.py measures their bit error rates.
"""
from dataclasses import dataclass, replace

import numpy as np

FS = 48000                  # Sample rate
BAUD = 1500
SPS = FS // BAUD            # 32 samples per symbol
PHASE_INC = 0x391111        # 10.7 kHz carrier, round(f / FS * 2^24)
SYNC_WORD = 0x1ACFFC1D


@dataclass(frozen=True)
class Config:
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
CHIP = replace(FPGA, timing="loudest")


def drop_bits(x, n, rnd):
    """Drops the bottom n bits."""
    if n <= 0:
        return x << -n
    return (x + (1 << (n - 1)) if rnd else x) >> n


def quantize(x, bits):
    """Float samples in -1 to 1 to signed integers, stopping at the max and min."""
    top = 1 << (bits - 1)
    return np.clip(np.round(x * top), -top, top - 1).astype(np.int32)


def mixer(samples, c, phase_inc=PHASE_INC):
    """mixer_core and cordic_core: rotates each sample back by the carrier phase."""
    theta = (np.arange(len(samples), dtype=np.int64) * phase_inc & 0xFFFFFF).astype(np.int32)
    quadrant = theta >> 22
    s = drop_bits(samples, c.in_bits + 1 - c.cordic, False)
    x = np.choose(quadrant, [s, 0, -s, 0]).astype(np.int32)
    y = np.choose(quadrant, [0, -s, 0, s]).astype(np.int32)
    z = -drop_bits((theta & 0x3FFFFF) >> 10, 14 - c.angle, False)
    for k in range(c.steps):
        atan = int(round(np.arctan(2.0 ** -k) / (2 * np.pi) * 2 ** c.angle))
        d = np.where(z >= 0, 1, -1).astype(np.int32)
        x, y = x - d * (y >> k), y + d * (x >> k)
        z = z - d * atan
    peak = max(np.abs(x).max(), np.abs(y).max())
    if peak >= 1 << (c.cordic - 1):
        raise OverflowError(f"CORDIC needs more than {c.cordic} bits")
    return drop_bits(x, c.cordic - c.mix, c.round), drop_bits(y, c.cordic - c.mix, c.round)


def average(x, c):
    """FIR_filter and decimate: 32-sample average, keeping every 8th. A CIC gives the same numbers."""
    sums = x[:len(x) // 8 * 8].reshape(-1, 8).sum(axis=1, dtype=np.int32)
    total = sums.copy()
    for k in range(1, 4):
        total[k:] += sums[:-k]
    return drop_bits(total, c.mix + 5 - c.out, c.round)


def early_late(i, q, c, votes=16):
    """symbol_timing: votes on whether the sample before or after the kept one is louder."""
    power = np.abs(i) + np.abs(q) if c.timing == "magnitude" else i * i + q * q
    power = np.concatenate([[0, 0], power])
    winner = np.sign(power[2:] - power[:-2]).tolist()   # 1 if the late sample is louder, -1 if the early one is
    picks, vote, late = [], 0, 3
    while late < len(winner):
        picks.append(late - 1)
        vote += winner[late]
        gap = 4
        if abs(vote) == votes:
            gap += 1 if vote > 0 else -1
            vote = 0
        late += gap
    return np.array(picks)


def loudest(i, q, c, shift=5):
    """Averages |I| + |Q| separately for each of the 4 sample positions in a symbol, and keeps the loudest one.

    A tie stays on the same position.
    """
    loud = drop_bits(np.abs(i) + np.abs(q), c.out + 1 - c.loud_bits, False).tolist()
    average = [0, 0, 0, 0]
    picks, pick = [], 3
    for n, v in enumerate(loud):
        position = n % 4
        average[position] += v - (average[position] >> shift)
        if n == pick:
            picks.append(n)
            ahead = average[position:] + average[:position]     # Starting from this position
            move = ahead.index(max(ahead))
            pick += 4 + (move if move < 3 else -1)
    return np.array(picks)


def symbol_timing(i, q, c):
    """Returns which filter outputs are kept, one per symbol."""
    method = loudest if c.timing == "loudest" else early_late
    return method(i.astype(np.int64), q.astype(np.int64), c)


def detect(i, q):
    """diff_detector: 1 when the phase flipped since the last symbol."""
    i, q = i.astype(np.int64), q.astype(np.int64)
    dot = i * np.concatenate([[0], i[:-1]]) + q * np.concatenate([[0], q[:-1]])
    return (dot < 0).astype(int)


def deframe(bits):
    """deframer: the payload after the first sync word, or None if there is no sync word."""
    sr = 0
    for n, b in enumerate(bits):
        sr = (sr << 1 | int(b)) & 0xFFFFFFFF
        if sr == SYNC_WORD:
            data = np.packbits(np.asarray(bits[n + 1:], dtype=np.uint8)[:(len(bits) - n - 1) // 8 * 8]).tobytes()
            length = int.from_bytes(data[:2], "big") & 0x3FFF
            return data[2:2 + length]
    return None


def receive(samples, c=FPGA):
    """Runs the whole chain on integer samples and returns every stage."""
    mix_i, mix_q = mixer(samples, c)
    iq_i, iq_q = average(mix_i, c), average(mix_q, c)
    picks = symbol_timing(iq_i, iq_q, c)
    sym_i, sym_q = iq_i[picks], iq_q[picks]
    return dict(mix_i=mix_i, mix_q=mix_q, iq_i=iq_i, iq_q=iq_q, picks=picks,
                sym_i=sym_i, sym_q=sym_q, bits=detect(sym_i, sym_q))


def transmit(bits, level_db=-6, ebn0_db=None, offset_hz=0, drift_ppm=0, delay=0, seed=1):
    """DBPSK audio as floats, with 1.0 as full scale.

    level_db is the carrier's peak level, drift_ppm is how fast the sender's clock runs, and delay
    is how many samples late the first symbol starts.
    """
    bits = np.asarray(bits, dtype=int)
    phase = np.cumsum(bits) % 2
    t = np.arange(int(len(bits) * SPS / (1 + drift_ppm * 1e-6)) + delay) * (1 + drift_ppm * 1e-6)
    symbol = np.clip((t - delay) // SPS, 0, len(bits) - 1).astype(int)
    amp = 10 ** (level_db / 20)
    fc = PHASE_INC / 2 ** 24 * FS + offset_hz
    x = amp * (1 - 2 * phase[symbol]) * np.cos(2 * np.pi * (fc / FS * t % 1) + 0.4)
    if ebn0_db is not None:
        sigma = amp * np.sqrt(SPS / 4 / 10 ** (ebn0_db / 10))
        x = x + sigma * np.random.default_rng(seed).standard_normal(len(x))
    return x


def bit_errors(rx, bits, drift_ppm=0, delay=0, skip=256):
    """Returns (errors, bits compared). skip leaves out the preamble, while the timing settles."""
    middle = (rx["picks"] * 8 + 7 - 15.5) * (1 + drift_ppm * 1e-6) - delay
    symbol = (middle // SPS).astype(int)
    ok = (symbol >= skip) & (symbol < len(bits))
    return int(np.sum(rx["bits"][ok] != np.asarray(bits)[symbol[ok]])), int(ok.sum())
