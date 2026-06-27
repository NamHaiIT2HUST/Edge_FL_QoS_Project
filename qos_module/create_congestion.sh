#!/usr/bin/env bash
# ============================================================================
# create_congestion.sh
# Múc tiêu: ép Packet Loss cho VoIP ngay trươc khi bát QoS.
# ============================================================================
set -euo pipefail
INTERFACE="${1:-r2-eth2}"

log() { echo "[create_congestion] $*"; }

if ! ip link show dev "$INTERFACE" >/dev/null 2>&1; then
  log "ERROR: Cannot find device '$INTERFACE' in current namespace."
  exit 1
fi

log "Resetting existing qdisc on $INTERFACE"
tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

log "Attaching tbf qdisc to cause congestion on $INTERFACE"
tc qdisc add dev "$INTERFACE" root handle 1: tbf rate 10mbit burst 10kbit limit 20kbit

log "Congestion scenario applied."
