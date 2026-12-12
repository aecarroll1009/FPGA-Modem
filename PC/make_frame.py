"""Turns a voice recording into the byte frame the DE1-SoC receiver expects.

Compresses the recording to 4 kHz, 8-bit mu-law samples and puts a header in front:

    preamble | sync word | length | payload            | tail
    32 bytes | 4 bytes   | 2 bytes| up to 16383 bytes  | 4 bytes

Bytes go out most significant bit first. The output .bin file is what GNU Radio
modulates into the DBPSK audio file.

Usage:  python make_frame.py recording.wav [-o frame.bin]
"""
import argparse
import sys
from math import gcd
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly

SAMPLE_RATE = 4000          # Payload sample rate, audio_player plays each sample 12 times at 48 kHz
MAX_PAYLOAD = 16383         # audio_ram holds 16384 bytes, deframer length is 14 bits
PREAMBLE = bytes([0xFF] * 32)   # With DBPSK a 1 is a phase flip, so this flips every symbol for symbol_timing to lock on
SYNC_WORD = bytes([0x1A, 0xCF, 0xFC, 0x1D])  # Marks the end of the preamble, the deframer searches for it
TAIL = bytes(4)             # Padding after the payload so the last bits make it through the receiver's filters
BAUD = 1500


def load_mono(path):
    """Reads a WAV file and returns (rate, samples as float in -1 to 1, mono)."""
    rate, data = wavfile.read(path)
    if np.issubdtype(data.dtype, np.integer):
        data = data / float(np.iinfo(data.dtype).max)
    data = data.astype(np.float64)
    if data.ndim == 2:
        data = data.mean(axis=1)
    return rate, data


def to_4khz(rate, samples):
    """Resamples to 4 kHz, resample_poly low-pass filters first so nothing above 2 kHz aliases."""
    g = gcd(SAMPLE_RATE, rate)
    return resample_poly(samples, SAMPLE_RATE // g, rate // g)


def mulaw_encode(samples):
    """G.711 mu-law: float samples in -1 to 1 to one byte each."""
    BIAS, CLIP = 0x84, 32635
    s = np.clip(np.round(samples * 32767), -32768, 32767).astype(np.int32)
    sign = np.where(s < 0, 0x80, 0)
    mag = np.minimum(np.abs(s), CLIP) + BIAS
    exponent = np.clip(np.floor(np.log2(mag)).astype(np.int32) - 7, 0, 7)
    mantissa = (mag >> (exponent + 3)) & 0x0F
    return (~(sign | (exponent << 4) | mantissa) & 0xFF).astype(np.uint8)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("wav", help="voice recording, any sample rate, mono or stereo")
    ap.add_argument("-o", "--out", help="output frame file (default: same name, .bin)")
    args = ap.parse_args()

    rate, samples = load_mono(args.wav)
    audio = to_4khz(rate, samples)

    # Scale so the loudest sample is at 90% of full scale
    peak = np.max(np.abs(audio))
    if peak > 0:
        audio = audio * (0.9 / peak)

    if len(audio) > MAX_PAYLOAD:
        print(f"warning: recording is {len(audio) / SAMPLE_RATE:.2f} s, keeping the first "
              f"{MAX_PAYLOAD / SAMPLE_RATE:.2f} s", file=sys.stderr)
        audio = audio[:MAX_PAYLOAD]

    payload = mulaw_encode(audio).tobytes()
    header = PREAMBLE + SYNC_WORD + len(payload).to_bytes(2, "big")
    frame = header + payload + TAIL

    out = Path(args.out) if args.out else Path(args.wav).with_suffix(".bin")
    out.write_bytes(frame)

    print(f"wrote {out}")
    print(f"  audio:   {len(payload) / SAMPLE_RATE:.2f} s at {SAMPLE_RATE} Hz, {len(payload)} bytes")
    print(f"  frame:   {len(frame)} bytes ({len(header)} header + {len(payload)} payload + {len(TAIL)} tail)")
    print(f"  airtime: {len(frame) * 8 / BAUD:.1f} s at {BAUD} baud")


if __name__ == "__main__":
    main()
