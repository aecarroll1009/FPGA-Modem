"""Checks that the model and the RTL give exactly the same numbers at every stage.

Sends a short frame through both, under a few different conditions. Needs Icarus Verilog.

Usage:  python check_rtl.py
"""
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

from modem_model import FPGA, deframe, quantize, receive, transmit

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ["rx_top.sv", "CORDIC/mixer_core.sv", "CORDIC/cordic_core.sv", "FIR/FIR_filter.sv", "FIR/accumulator.sv",
           "FIR/decimate.sv", "RX/symbol_timing.sv", "RX/diff_detector.sv", "RX/deframer.sv", "Model/rtl_dump_tb.sv"]
CASES = {
    "clean": dict(level_db=-6),
    "loud, noisy, clipping": dict(level_db=-3, ebn0_db=10),
    "quiet, noisy": dict(level_db=-40, ebn0_db=12),
    "half a symbol late": dict(level_db=-20, ebn0_db=40, delay=8),   # early and late tie here, so the timing may not settle
    "offset, drift, late start": dict(level_db=-12, ebn0_db=14, offset_hz=100, drift_ppm=3000, delay=17),
}


def frame_bits(payload):
    data = b"\xFF" * 32 + b"\x1A\xCF\xFC\x1D" + len(payload).to_bytes(2, "big") + payload + bytes(4)
    return np.unpackbits(np.frombuffer(data, np.uint8))


def run_rtl(sim, samples, name):
    np.savetxt(f"{name}.in", samples, fmt="%d")
    subprocess.run(["vvp", "-n", sim, f"+in={name}.in", f"+out={name}.out"], check=True, stdout=subprocess.DEVNULL)
    out = {}
    for line in open(f"{name}.out"):
        stage, a, b = line.split()
        out.setdefault(stage, []).append((int(a), int(b)))
    return out


def main():
    payload = np.random.default_rng(5).integers(0, 256, 60, dtype=np.uint8).tobytes()
    failed = False
    with tempfile.TemporaryDirectory() as tmp:
        files = []
        for s in SOURCES:
            # Icarus does not allow "ns = a ? b : c" when ns is an enum, the same workaround as run_tb.sh
            text = re.sub(r"\} ps, ns;", "} states; logic [2:0] ps, ns;", (ROOT / s).read_text())
            files.append(f"{tmp}/{Path(s).name}")
            Path(files[-1]).write_text(text)
        build = subprocess.run(["iverilog", "-g2012", "-s", "rtl_dump_tb", "-o", f"{tmp}/sim", *files],
                               capture_output=True, text=True)
        if build.returncode:
            sys.exit(build.stderr)

        def check(item):
            n, (name, channel) = item
            samples = quantize(transmit(frame_bits(payload), seed=n, **channel), FPGA.in_bits)
            return name, receive(samples), run_rtl(f"{tmp}/sim", samples, f"{tmp}/{n}")

        with ThreadPoolExecutor(4) as pool:
            for name, m, rtl in pool.map(check, enumerate(CASES.items())):
                zero = np.zeros_like(m["bits"])
                want = dict(mix=(m["mix_i"], m["mix_q"]), iq=(m["iq_i"], m["iq_q"]), sym=(m["sym_i"], m["sym_q"]),
                            bit=(m["bits"], zero))
                got = deframe(m["bits"])
                data = list(got or b"")
                want["byte"] = (data, [0] * len(data))
                bad = [s for s, w in want.items() if not np.array_equal(np.array(rtl.get(s, [])).reshape(-1, 2), np.column_stack(w))]
                if name == "clean" and got != payload:
                    bad.append("payload")
                failed |= bool(bad)
                sizes = ", ".join(f"{len(w[0])} {s}" for s, w in want.items())
                print(f"{'FAIL at ' + ', '.join(bad) if bad else 'PASS'}: {name} ({sizes}, payload {'ok' if got == payload else 'has errors'})")
    sys.exit(failed)


if __name__ == "__main__":
    main()
