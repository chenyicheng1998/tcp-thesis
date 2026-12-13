#!/usr/bin/env bash
# Run ONE test: a bulk TCP transfer with the given algorithm, while measuring
# (a) ping RTT through the same bottleneck and (b) the response time of small
# HTTP requests, like an app calling an API while a download is running.
# Usage: sudo ./run_test.sh CC DURATION_S OUT_PREFIX
#   CC          reno | cubic | bbr
#   DURATION_S  transfer length in seconds, e.g. 30
#   OUT_PREFIX  path prefix for result files, e.g. results/pilot/cubic
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

CC=$1; DUR=$2; OUT=$3
mkdir -p "$(dirname "$OUT")"
HTTP_PORT=8080
API_URL="http://$SND_IP:$HTTP_PORT/api.bin"

# The sender's namespace default decides the algorithm for the HTTP server;
# iperf3 also requests it per socket (-C).
ip netns exec $NS_SND sysctl -qw net.ipv4.tcp_congestion_control="$CC" 2>/dev/null || true
NS_CC=$(ip netns exec $NS_SND cat /proc/sys/net/ipv4/tcp_congestion_control)
if [ "$NS_CC" != "$CC" ]; then
  echo "WARN: sender namespace uses $NS_CC, not $CC (HTTP probes affected)" >&2
fi

# A small "API response" (10 KB) served from the sender side
WWW=$(mktemp -d)
head -c 10240 /dev/urandom > "$WWW/api.bin"
ip netns exec $NS_SND python3 -m http.server $HTTP_PORT --bind $SND_IP --directory "$WWW" \
  > /dev/null 2>&1 &
HTTPD=$!
trap 'kill $HTTPD 2>/dev/null || true; rm -rf "$WWW"' EXIT

probe() {  # one HTTP request from the receiver; prints seconds or "fail"
  ip netns exec $NS_RCV curl -s -o /dev/null --max-time 10 -w '%{time_total}\n' "$API_URL" \
    || echo fail
}
sleep 1

# Idle baseline: ping RTT and HTTP response time with no load
ip netns exec $NS_SND ping -i 0.2 -c 25 -D $RCV_IP > "${OUT}_ping_idle.txt"
for _ in 1 2 3 4 5; do probe; sleep 0.5; done > "${OUT}_http_idle.txt"

# Receiver: one-off iperf3 server
ip netns exec $NS_RCV iperf3 -s -1 -B $RCV_IP > /dev/null 2>&1 &
SRV=$!
sleep 1

# Under load: ping and HTTP probes run during the whole transfer
ip netns exec $NS_SND ping -i 0.2 -D $RCV_IP > "${OUT}_ping_load.txt" &
PING=$!
( sleep 2; while true; do probe; sleep 1; done ) > "${OUT}_http_load.txt" &
PROBES=$!

ip netns exec $NS_SND iperf3 -c $RCV_IP -t "$DUR" -C "$CC" -i 1 -J > "${OUT}_iperf.json.tmp"

kill $PING 2>/dev/null || true
kill $PROBES 2>/dev/null || true
pkill -P $PROBES 2>/dev/null || true
wait $SRV 2>/dev/null || true
# Only a finished run gets the final name (so an interrupted run is redone)
mv "${OUT}_iperf.json.tmp" "${OUT}_iperf.json"

USED=$(jq -r '.end.sender_tcp_congestion // "unknown"' "${OUT}_iperf.json")
MBPS=$(jq -r '.end.sum_received.bits_per_second/1e6' "${OUT}_iperf.json")
RETR=$(jq -r '.end.sum_sent.retransmits' "${OUT}_iperf.json")
printf "%-6s used=%-6s throughput=%.2f Mbit/s retransmits=%s\n" "$CC" "$USED" "$MBPS" "$RETR"
