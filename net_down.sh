#!/usr/bin/env bash
# Remove the test network.
cd "$(dirname "$0")"
source ./config.sh
need_root
for ns in $NS_SND $NS_RTR $NS_RCV; do ip netns del "$ns" 2>/dev/null || true; done
echo "Network removed."
