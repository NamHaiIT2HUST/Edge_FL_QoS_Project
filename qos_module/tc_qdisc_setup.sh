#!/usr/bin/env bash
# ============================================================================
# tc_qdisc_setup.sh
# Cáu hình QoS DiffServ (prio 3 bands) trên Router cúa Mininet (r2).
# ============================================================================
set -euo pipefail
IFS=$'\n\t'

INTERFACE="${1:-r2-eth2}"

PORT_VOIP=5001
PORT_VIDEO=5002
PORT_BULK=5003

DSCP_VOIP=0x2e
TOS_VOIP=0xb8

log() { echo "[tc_qdisc_setup] $*"; }

if ! ip link show dev "$INTERFACE" >/dev/null 2>&1; then
  log "ERROR: Cannot find device '$INTERFACE' in current namespace."
  exit 1
fi

log "Resetting tc on $INTERFACE (idempotent)..."
tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

log "Adding prio qdisc (3 bands) on $INTERFACE"
tc qdisc add dev "$INTERFACE" root handle 1: prio bands 3 priomap 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2

tc qdisc add dev "$INTERFACE" parent 1:1 handle 10: sfq perturb 10 limit 32
tc qdisc add dev "$INTERFACE" parent 1:2 handle 11: sfq perturb 10 limit 32
tc qdisc add dev "$INTERFACE" parent 1:3 handle 12: sfq perturb 10 limit 16

log "Adding tc u32 filters..."
# VoIP
tc filter add dev "$INTERFACE" protocol ip parent 1: prio 1 u32 match ip protocol 17 0xff match ip tos "$TOS_VOIP" 0xfc flowid 1:1
tc filter add dev "$INTERFACE" protocol ip parent 1: prio 1 u32 match ip protocol 17 0xff match ip dport "$PORT_VOIP" 0xffff flowid 1:1
# Video
tc filter add dev "$INTERFACE" protocol ip parent 1: prio 2 u32 match ip protocol 17 0xff match ip dport "$PORT_VIDEO" 0xffff flowid 1:2
# Bulk
tc filter add dev "$INTERFACE" protocol ip parent 1: prio 3 u32 match ip protocol 6 0xff match ip dport "$PORT_BULK" 0xffff flowid 1:3

log "QoS setup done on $INTERFACE"
