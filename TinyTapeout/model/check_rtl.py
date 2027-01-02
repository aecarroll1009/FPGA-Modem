"""Checks that the model and the RTL give exactly the same numbers at every stage.

Sends a short frame through both, under a few different conditions. Needs Icarus Verilog.

Usage:  python check_rtl.py
"""
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from modem_model import get_payload, make_frame, quantize, receive, transmit

FOLDER = Path(__file__).resolve().parent
SOURCES = sorted(FOLDER.parent.glob("src/*.sv")) + [FOLDER / "rtl_dump_tb.sv"]
PAYLOAD = bytes(range(0, 240, 4))

CASES = {
    "clean": {"level_db": -6},
    "loud, noisy, clipping": {"level_db": -3, "ebn0_db": 10},
    "quiet, noisy": {"level_db": -24, "ebn0_db": 12},
    "half a symbol late": {"level_db": -20, "ebn0_db": 40, "delay": 8},
    "offset, drift, late start": {"level_db": -12, "ebn0_db": 14, "offset_hz": 100, "drift_ppm": 3000, "delay": 17},
}
MUST_DECODE = ["clean", "half a symbol late"]   # The others have enough noise that bit errors are possible


def run_rtl(sim, samples, name):
    """Runs the samples through the RTL. Returns a list of number pairs for each stage."""
    Path(f"{name}.in").write_text("\n".join(str(s) for s in samples))
    subprocess.run(["vvp", "-n", sim, f"+in={name}.in", f"+out={name}.out"], check=True, stdout=subprocess.DEVNULL)
    stages = {"avg": [], "bit": [], "byte": []}
    for line in Path(f"{name}.out").read_text().splitlines():
        stage, a, b = line.split()
        stages[stage].append((int(a), int(b)))
    return stages


def check(sim, folder, name):
    """Compares the model and the RTL for one case. Returns True if they match."""
    samples = quantize(transmit(make_frame(PAYLOAD), **CASES[name]))
    rtl = run_rtl(sim, samples, f"{folder}/{name}")
    rx = receive(samples)
    model = {
        "avg": list(zip(rx["avg_i"], rx["avg_q"])),
        "bit": [(bit, 0) for bit in rx["bits"]],
        "byte": [(byte, 0) for byte in rx["data"]],
    }

    problems = [stage for stage in model if model[stage] != rtl[stage]]
    decoded = get_payload(rx["data"]) == PAYLOAD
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
