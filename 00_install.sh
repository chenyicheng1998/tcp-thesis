#!/usr/bin/env bash
# Install everything the experiments need, then check the kernel supports it.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
need_root

apt-get update
apt-get install -y iproute2 iperf3 ethtool iputils-ping jq python3 curl openssl
# netem lives in the "extra" kernel modules package on Ubuntu
# netem is usually built in; the extra modules package is only needed on some kernels
apt-get install -y "linux-modules-extra-$(uname -r)" 2>/dev/null || true

echo
echo "== Loading kernel modules =="
modprobe tcp_bbr && echo "tcp_bbr OK"
modprobe sch_netem && echo "sch_netem OK"
modprobe sch_tbf && echo "sch_tbf OK"

echo
echo "== Available congestion control algorithms =="
cat /proc/sys/net/ipv4/tcp_available_congestion_control

echo
echo "== Versions (copy these into the thesis method chapter) =="
lsb_release -ds 2>/dev/null || grep PRETTY_NAME /etc/os-release
echo "Kernel: $(uname -r)"
iperf3 --version | head -1
tc -V
