#!/usr/bin/env bash
# Full experiment: every profile x buffer size x algorithm, repeated REPS times,
# in a shuffled order (fixed seed, so the order can be reproduced).
# Usage: sudo ./run_all.sh [REPS] [DURATION_S] [SEED]
#   defaults: 10 repetitions, 30 s per transfer, seed 2026
# Results: results/full/<run_id>_* plus results/full/manifest.csv
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

REPS=${1:-10}
DUR=${2:-30}
SEED=${3:-2026}
ALGOS="reno cubic bbr"
BUFFERS_BDP="1 10"          # shallow = 1 BDP, deep = 10 BDP
OUT_DIR="$RESULTS_DIR/full"
mkdir -p "$OUT_DIR"
MANIFEST="$OUT_DIR/manifest.csv"

# Build the full list of runs: profile,buffer_bdp,cc,rep
PLAN=$(mktemp)
tail -n +2 profiles.csv | while IFS=, read -r name rate rtt loss; do
  for buf in $BUFFERS_BDP; do
    for cc in $ALGOS; do
      for rep in $(seq 1 "$REPS"); do
        echo "$name,$rate,$rtt,$loss,$buf,$cc,$rep"
      done
    done
  done
done | shuf --random-source=<(openssl enc -aes-256-ctr -pass pass:"$SEED" -nosalt </dev/zero 2>/dev/null) > "$PLAN"

TOTAL=$(wc -l < "$PLAN")
echo "Planned runs: $TOTAL (about $((TOTAL * (DUR + 12) / 60)) minutes)"

if [ ! -f "$MANIFEST" ]; then
  echo "run_id,profile,rate_mbit,rtt_ms,loss_pct,buffer_bdp,buffer_pkts,cc,rep,started" > "$MANIFEST"
fi

./net_up.sh > /dev/null
trap './net_down.sh > /dev/null' EXIT

i=0
while IFS=, read -r name rate rtt loss buf cc rep; do
  i=$((i + 1))
  run_id="${name}_buf${buf}_${cc}_r${rep}"
  if [ -f "$OUT_DIR/${run_id}_iperf.json" ]; then
    echo "[$i/$TOTAL] $run_id already done, skipping"
    continue
  fi
  # Buffer in packets = multiple of the bandwidth-delay product (min 10 packets)
  pkts=$(awk "BEGIN{p=$buf*$rate*1e6*$rtt/1000/8/1500; p=(p<10)?10:p; printf \"%d\", p+0.5}")
  ./set_profile.sh "$rate" "$rtt" "$loss" "$pkts" > /dev/null
  printf "[%d/%d] %-32s " "$i" "$TOTAL" "$run_id"
  ./run_test.sh "$cc" "$DUR" "$OUT_DIR/$run_id"
  echo "$run_id,$name,$rate,$rtt,$loss,$buf,$pkts,$cc,$rep,$(date -Iseconds)" >> "$MANIFEST"
  sleep 2
done < "$PLAN"

rm -f "$PLAN"
echo "All runs done."
python3 summarize.py "$OUT_DIR"
