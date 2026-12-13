#!/usr/bin/env bash
# Apply a network profile to the router.
# Usage: sudo ./set_profile.sh RATE_MBIT RTT_MS LOSS_PCT BUFFER_PKTS
#   RATE_MBIT   bottleneck bandwidth, e.g. 10
#   RTT_MS      base round-trip time, split half each way, e.g. 60
#   LOSS_PCT    random loss on the data direction, e.g. 0.5
#   BUFFER_PKTS bottleneck queue length in packets (1500 B each), e.g. 100
# Example: sudo ./set_profile.sh 10 60 0.5 100
# Set NO_NETEM=1 to skip delay/loss (debugging on kernels without netem).
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

if [ $# -ne 4 ]; then
  sed -n '2,10p' "$0"; exit 1
fi
RATE=$1; RTT=$2; LOSS=$3; BUF=$4
HALF=$(awk "BEGIN{print $RTT/2}")
LIMIT_BYTES=$((BUF * 1500))
# tbf burst must cover at least one timer tick of traffic at this rate
BURST=$(awk "BEGIN{b=$RATE*1e6/8/500; print (b<15000)?15000:int(b)}")

for dev in $RTR_TO_RCV $RTR_TO_SND; do
  ip netns exec $NS_RTR tc qdisc del dev $dev root 2>/dev/null || true
done

if [ "${NO_NETEM:-0}" = "1" ]; then
  ip netns exec $NS_RTR tc qdisc add dev $RTR_TO_RCV root handle 10: \
    tbf rate ${RATE}mbit burst $BURST limit $LIMIT_BYTES
else
  # Data direction: delay + loss (netem), then the bottleneck rate and queue (tbf)
  ip netns exec $NS_RTR tc qdisc add dev $RTR_TO_RCV root handle 1: \
    netem delay ${HALF}ms loss ${LOSS}% limit 100000
  ip netns exec $NS_RTR tc qdisc add dev $RTR_TO_RCV parent 1:1 handle 10: \
    tbf rate ${RATE}mbit burst $BURST limit $LIMIT_BYTES
  # ACK direction: delay only
  ip netns exec $NS_RTR tc qdisc add dev $RTR_TO_SND root netem delay ${HALF}ms limit 100000
fi

echo "Profile: ${RATE} Mbit/s, RTT ${RTT} ms, loss ${LOSS}%, buffer ${BUF} packets"
