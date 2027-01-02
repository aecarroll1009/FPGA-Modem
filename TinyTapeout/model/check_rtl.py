"""Checks that the model and the RTL give exactly the same numbers at every stage.

Sends a short frame through both, under a few different conditions. Needs Icarus Verilog.

Usage:  python check_rtl.py
"""
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

from modem_model import CHIP, deframe, quantize, receive, transmit

FOLDER = Path(__file__).resolve().parent
SOURCES = sorted(FOLDER.parent.glob("src/*.sv")) + [FOLDER / "rtl_dump_tb.sv"]

CASES = {
    "clean": {"level_db": -6},
    "loud, noisy, clipping": {"level_db": -3, "ebn0_db": 10},
    "quiet, noisy": {"level_db": -40, "ebn0_db": 12},
    "half a symbol late": {"level_db": -20, "ebn0_db": 40, "delay": 8},
    "offset, drift, late start": {"level_db": -12, "ebn0_db": 14, "offset_hz": 100, "drift_ppm": 3000, "delay": 17},
}
MUST_DECODE = ["clean", "half a symbol late"]   # The others have enough noise that bit errors are possible

PAYLOAD = bytes(range(0, 240, 4))
FRAME = b"\xFF" * 32 + b"\x1A\xCF\xFC\x1D" + len(PAYLOAD).to_bytes(2, "big") + PAYLOAD + bytes(4)


def run_rtl(sim, samples, name):
    """Runs the samples through the RTL. Returns a list of number pairs for each stage."""
    np.savetxt(f"{name}.in", samples, fmt="%d")
    subprocess.run(["vvp", "-n", sim, f"+in={name}.in", f"+out={name}.out"], check=True, stdout=subprocess.DEVNULL)
    stages = {"mix": [], "iq": [], "sym": [], "bit": [], "byte": []}
    for line in Path(f"{name}.out").read_text().splitlines():
        stage, a, b = line.split()
        stages[stage].append((int(a), int(b)))
    return stages


def run_model(samples):
    """Runs the samples through the model. Returns the same thing as run_rtl, and the payload."""
    rx = receive(samples, CHIP)
    payload = deframe(rx["bits"])
    stages = {
        "mix": list(zip(rx["mix_i"], rx["mix_q"])),
        "iq": list(zip(rx["iq_i"], rx["iq_q"])),
        "sym": list(zip(rx["sym_i"], rx["sym_q"])),
        "bit": [(bit, 0) for bit in rx["bits"]],
        "byte": [(byte, 0) for byte in payload or b""],
    }
    return stages, payload


def check(sim, folder, name):
    """Compares the model and the RTL for one case. Returns True if they match."""
    bits = np.unpackbits(np.frombuffer(FRAME, np.uint8))
    samples = quantize(transmit(bits, **CASES[name]), CHIP.in_bits)
    model, payload = run_model(samples)
    rtl = run_rtl(sim, samples, f"{folder}/{name}")

    problems = [stage for stage in model if model[stage] != rtl[stage]]
    decoded = payload == PAYLOAD
    if name in MUST_DECODE and not decoded:
        problems.append("payload")

    result = "FAIL at " + ", ".join(problems) if problems else "PASS"
    print(f"{result}: {name} ({len(model['bit'])} bits, payload {'ok' if decoded else 'has errors'})")
    return not problems


def main():
    with tempfile.TemporaryDirectory() as folder:
        sim = f"{folder}/sim"
        subprocess.run(["iverilog", "-g2012", "-s", "rtl_dump_tb", "-o", sim, *SOURCES], check=True)
        # Run the cases at the same time, since each one takes a few seconds
        with ThreadPoolExecutor() as pool:
            results = list(pool.map(lambda name: check(sim, folder, name), CASES))
    if not all(results):
        sys.exit(1)


if __name__ == "__main__":
    main()
