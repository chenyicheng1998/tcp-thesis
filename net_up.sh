#!/usr/bin/env bash
# Build the test network:  [snd] --veth-- [rtr] --veth-- [rcv]
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

./net_down.sh >/dev/null 2>&1 || true

for ns in $NS_SND $NS_RTR $NS_RCV; do
  ip netns add "$ns"
  ip -n "$ns" link set lo up
done

ip link add s-rtr netns $NS_SND type veth peer name $RTR_TO_SND netns $NS_RTR
ip link add $RTR_TO_RCV netns $NS_RTR type veth peer name c-rtr netns $NS_RCV

ip -n $NS_SND addr add $SND_IP/24 dev s-rtr
ip -n $NS_RTR addr add $RTR_SND_IP/24 dev $RTR_TO_SND
ip -n $NS_RTR addr add $RTR_RCV_IP/24 dev $RTR_TO_RCV
ip -n $NS_RCV addr add $RCV_IP/24 dev c-rtr

for pair in "$NS_SND s-rtr" "$NS_RTR $RTR_TO_SND" "$NS_RTR $RTR_TO_RCV" "$NS_RCV c-rtr"; do
  set -- $pair
  ip -n "$1" link set "$2" up
  # Turn off segmentation offloads so shaping works on real packet sizes
  ip netns exec "$1" ethtool -K "$2" tso off gso off gro off >/dev/null 2>&1 || true
done

ip -n $NS_SND route add default via $RTR_SND_IP
ip -n $NS_RCV route add default via $RTR_RCV_IP
ip netns exec $NS_RTR sysctl -qw net.ipv4.ip_forward=1

echo "Network up. Test: sudo ip netns exec $NS_SND ping -c 3 $RCV_IP"
