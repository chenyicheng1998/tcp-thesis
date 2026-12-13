# Shared settings for all scripts. Sourced, not run directly.

# Network namespaces: sender (server side) -> router (bottleneck) -> receiver (the "phone")
NS_SND=snd
NS_RTR=rtr
NS_RCV=rcv

SND_IP=10.0.1.1
RTR_SND_IP=10.0.1.2
RTR_RCV_IP=10.0.2.1
RCV_IP=10.0.2.2

# Router interfaces that carry each direction
RTR_TO_RCV=r-rcv   # data direction (sender -> receiver): bottleneck queue lives here
RTR_TO_SND=r-snd   # ACK direction (receiver -> sender)

RESULTS_DIR="${RESULTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/results}"

need_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "Run with sudo: sudo $0 $*" >&2
    exit 1
  fi
}
