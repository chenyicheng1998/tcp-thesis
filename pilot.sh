#!/usr/bin/env bash
# Pilot: one profile, each algorithm once, to check the whole pipeline works.
# The profile values here are placeholders, not the final thesis parameters.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

OUT_DIR="$RESULTS_DIR/pilot"
mkdir -p "$OUT_DIR"

./net_up.sh
./set_profile.sh 10 60 0.5 100   # 10 Mbit/s, 60 ms RTT, 0.5% loss, 100-packet buffer

for cc in reno cubic bbr; do
  ./run_test.sh "$cc" 20 "$OUT_DIR/$cc"
  sleep 2
done

./net_down.sh
python3 summarize.py "$OUT_DIR"
