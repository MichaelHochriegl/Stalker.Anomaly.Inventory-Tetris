"""Time first and subsequent opens in independent LuaJIT processes from the project root."""
import argparse
import csv
import random
import statistics
import subprocess
import sys
from collections import defaultdict

REOPENS = 40


def samples(args, host, height, layout):
    cmd = ["luajit", "tests/profile.lua", args.gamma, "standalone", "optimized", "opening",
           host, str(layout), str(height), str(args.items), str(REOPENS)]
    output = subprocess.check_output(cmd, text=True)
    records = [line.split()[1:] for line in output.splitlines() if line.startswith("OPEN ")]
    expected = REOPENS + 1
    if len(records) != expected:
        raise RuntimeError(output)
    for index, (i, ms, pitch, passes) in enumerate(records):
        assert int(i) == index and passes == "1"
        if index == 0:
            phase = "first"
        elif index == 1:
            phase = "second"
        elif index <= 20:
            phase = "warming"
        else:
            phase = "warm"
        yield phase, index, float(ms), float(pitch)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("gamma")
    parser.add_argument("--trials", type=int, default=60)
    parser.add_argument("--items", type=int, default=60)
    parser.add_argument("--hosts", nargs="+", choices=["stock", "hud", "enhanced", "sota"],
                        default=["stock", "hud"], help="hud = Enhanced GUI with simulated health panel")
    args = parser.parse_args()
    rng = random.Random(1010)
    cases = [(host, h) for host in args.hosts for h in (720, 1080)]
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["host", "height", "items", "trial", "layout", "phase", "open", "cpu_ms", "pitch_px"])
    times = defaultdict(list)
    for trial in range(1, args.trials + 1):
        rng.shuffle(cases)
        for host, h in cases:
            for layout in ([1, 2] if trial % 2 else [2, 1]):
                label = "Standard" if layout == 1 else "Adaptive"
                for phase, index, ms, pitch in samples(args, host, h, layout):
                    writer.writerow([host, h, args.items, trial, label, phase, index+1, ms, pitch])
                    times[host, h, phase, label].append(ms)
        sys.stdout.flush()
        if trial % 10 == 0:
            print(f"{trial}/{args.trials} trials", file=sys.stderr, flush=True)
    print("host height phase Standard_ms Adaptive_ms delta_ms (medians)", file=sys.stderr)
    for host, h in sorted(cases):
        for phase in ("first", "second", "warm"):
            a, b = [statistics.median(times[host, h, phase, label]) for label in ("Standard", "Adaptive")]
            print(host, h, phase, f"{a:.4f} {b:.4f} {b-a:+.4f}", file=sys.stderr)


if __name__ == "__main__":
    main()
