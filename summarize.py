#!/usr/bin/env python3
"""Summarise test results.

Usage: python3 summarize.py RESULTS_FOLDER

Writes two files into the folder:
  runs.csv     one row per run
  summary.csv  one row per (profile, buffer, algorithm): mean, std, n
Uses only the Python standard library, so it also runs under sudo.
"""
import csv
import json
import re
import statistics
import sys
from collections import defaultdict
from pathlib import Path

RTT_RE = re.compile(r"time=([\d.]+) ms")


def rtts(path):
    if not path.exists():
        return []
    return [float(m.group(1)) for m in RTT_RE.finditer(path.read_text())]


def http_times(path):
    """Response times in ms, and the number of failed requests."""
    if not path.exists():
        return [], 0
    ok, fail = [], 0
    for line in path.read_text().split():
        if line == "fail":
            fail += 1
        else:
            try:
                ok.append(float(line) * 1000)
            except ValueError:
                pass
    return ok, fail


def pct(values, p):
    values = sorted(values)
    k = (len(values) - 1) * p / 100
    lo, hi = int(k), min(int(k) + 1, len(values) - 1)
    return values[lo] + (values[hi] - values[lo]) * (k - lo)


def r1(x):
    return round(x, 1) if x is not None else ""


def load_manifest(folder):
    path = folder / "manifest.csv"
    if not path.exists():
        return {}
    with path.open() as fh:
        return {row["run_id"]: row for row in csv.DictReader(fh)}


def main(folder):
    folder = Path(folder)
    meta = load_manifest(folder)
    runs = []
    for f in sorted(folder.glob("*_iperf.json")):
        prefix = str(f)[: -len("_iperf.json")]
        run_id = Path(prefix).name
        data = json.loads(f.read_text())
        if "error" in data:
            print(f"SKIP {run_id}: {data['error']}")
            continue
        end = data["end"]
        idle = rtts(Path(prefix + "_ping_idle.txt"))
        load = rtts(Path(prefix + "_ping_load.txt"))
        http_idle, _ = http_times(Path(prefix + "_http_idle.txt"))
        http_load, http_fail = http_times(Path(prefix + "_http_load.txt"))
        m = meta.get(run_id, {})
        runs.append({
            "run_id": run_id,
            "profile": m.get("profile", ""),
            "buffer_bdp": m.get("buffer_bdp", ""),
            "cc": end.get("sender_tcp_congestion", m.get("cc", "?")),
            "rep": m.get("rep", ""),
            "throughput_mbps": round(end["sum_received"]["bits_per_second"] / 1e6, 2),
            "retransmits": end["sum_sent"].get("retransmits", ""),
            "rtt_idle_median_ms": r1(statistics.median(idle)) if idle else "",
            "rtt_load_median_ms": r1(statistics.median(load)) if load else "",
            "rtt_load_p95_ms": r1(pct(load, 95)) if load else "",
            "http_idle_median_ms": r1(statistics.median(http_idle)) if http_idle else "",
            "http_load_median_ms": r1(statistics.median(http_load)) if http_load else "",
            "http_load_p95_ms": r1(pct(http_load, 95)) if http_load else "",
            "http_load_failed": http_fail,
        })

    if not runs:
        print("No results found.")
        return

    write_csv(folder / "runs.csv", runs)

    # Aggregate over repetitions
    groups = defaultdict(list)
    for r in runs:
        groups[(r["profile"], r["buffer_bdp"], r["cc"])].append(r)
    metrics = ["throughput_mbps", "rtt_load_median_ms", "rtt_load_p95_ms",
               "http_load_median_ms", "retransmits"]
    summary = []
    for (profile, buf, cc), rs in sorted(groups.items()):
        row = {"profile": profile, "buffer_bdp": buf, "cc": cc, "n": len(rs)}
        for k in metrics:
            vals = [float(r[k]) for r in rs if r[k] != ""]
            row[f"{k}_mean"] = r1(statistics.mean(vals)) if vals else ""
            row[f"{k}_std"] = r1(statistics.stdev(vals)) if len(vals) > 1 else ""
        summary.append(row)
    write_csv(folder / "summary.csv", summary)

    show = ["profile", "buffer_bdp", "cc", "n", "throughput_mbps_mean",
            "rtt_load_median_ms_mean", "http_load_median_ms_mean"]
    widths = {c: max(len(c), *(len(str(r[c])) for r in summary)) for c in show}
    print("  ".join(c.ljust(widths[c]) for c in show))
    for r in summary:
        print("  ".join(str(r[c]).ljust(widths[c]) for c in show))
    print(f"\nSaved {folder / 'runs.csv'} and {folder / 'summary.csv'}")


def write_csv(path, rows):
    with path.open("w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "results/pilot")
