"""Finds the frame in the GNU Radio demodulator's bit stream and turns it back into audio.

Searches the bits for the sync word, reads the 16-bit length, packs the payload bits into
bytes, and decodes the mu-law bytes into a 4 kHz WAV file. If the original frame from
make_frame.py is given, compares the received payload against it byte by byte.

Usage:  python read_frame.py rx_bits.bin [-o rx_audio.wav] [--expect frame.bin]

rx_bits.bin holds one bit per byte (0 or 1), as written by the demodulator's File Sink.
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile

from make_frame import PREAMBLE, SAMPLE_RATE, SYNC_WORD


def mulaw_decode(codes):
    """G.711 mu-law: one byte each to 16-bit samples."""
    u = ~codes.astype(np.int32) & 0xFF
    exponent = (u >> 4) & 0x07
    mantissa = u & 0x0F
    mag = (((mantissa << 3) + 0x84) << exponent) - 0x84
    return np.where(u & 0x80, -mag, mag).astype(np.int16)


def to_bits(data):
    return np.unpackbits(np.frombuffer(data, dtype=np.uint8))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("bits", help="demodulator output, one bit per byte")
    ap.add_argument("-o", "--out", help="output WAV (default: same name, .wav)")
    ap.add_argument("--expect", help="original frame from make_frame.py, to compare against")
    args = ap.parse_args()

    bits = np.fromfile(args.bits, dtype=np.uint8) & 1
    sync = to_bits(SYNC_WORD)

    # Find the first place the sync word appears exactly
    windows = np.lib.stride_tricks.sliding_window_view(bits, len(sync))
    hits = np.nonzero((windows == sync).all(axis=1))[0]
    if len(hits) == 0:
        sys.exit("sync word not found")
    start = hits[0] + len(sync)

    high, low = np.packbits(bits[start:start + 16])
    length = int(high) << 8 | int(low)
    payload_bits = bits[start + 16:start + 16 + 8 * length]
    if len(payload_bits) < 8 * length:
        sys.exit(f"length says {length} bytes but only {len(payload_bits) // 8} arrived")
    payload = np.packbits(payload_bits)

    print(f"sync word at bit {hits[0]} (preamble is {8 * len(PREAMBLE)} bits), length {length} bytes "
          f"({length / SAMPLE_RATE:.2f} s)")

    if args.expect:
        sent = np.frombuffer(Path(args.expect).read_bytes(), dtype=np.uint8)
        sent = sent[len(PREAMBLE) + len(SYNC_WORD) + 2:][:length]
        if len(sent) != length:
            print(f"  compare: expected {len(sent)} payload bytes, received {length}")
        else:
            wrong = np.nonzero(sent != payload)[0]
            bit_errors = int(np.unpackbits(sent ^ payload).sum())
            print(f"  compare: {len(wrong)} of {length} bytes wrong, {bit_errors} bit errors"
                  + (f", first at byte {wrong[0]}" if len(wrong) else ""))

    out = Path(args.out) if args.out else Path(args.bits).with_suffix(".wav")
    wavfile.write(out, SAMPLE_RATE, mulaw_decode(payload))
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
