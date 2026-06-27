#!/usr/bin/env bash
# ============================================================================
# tc_qdisc_setup.sh
# Kich ban 2: Co QoS
# ============================================================================
set -euo pipefail
IFS=$'\n\t'

INTERFACE="${1:-r2-eth2}"

PORT_VOIP=5001
PORT_VIDEO=5002
PORT_BULK=5003

TOS_VOIP=0xb8

log() { echo "[tc_qdisc_setup] $*"; }

tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

log "1. Tao HTB root de giu nguyen nut that co chai 10Mbps"
# FIX QUAN TRONG: default 1 de tat ca traffic bi ep vao class 1:1 (gioi han 10Mbps)
tc qdisc add dev "$INTERFACE" root handle 1: htb default 1
tc class add dev "$INTERFACE" parent 1: classid 1:1 htb rate 10mbit burst 15k

log "2. Tao PRIO (3 Bands) nam duoi HTB"
tc qdisc add dev "$INTERFACE" parent 1:1 handle 10: prio bands 3

log "3. Gan SFQ cho cac Bands"
tc qdisc add dev "$INTERFACE" parent 10:1 handle 20: sfq perturb 10 limit 32
tc qdisc add dev "$INTERFACE" parent 10:2 handle 30: sfq perturb 10 limit 32
tc qdisc add dev "$INTERFACE" parent 10:3 handle 40: sfq perturb 10 limit 32

log "4. Phan loai luong bang TC Filter"
# VoIP -> Band 1 (10:1)
tc filter add dev "$INTERFACE" protocol ip parent 10: prio 1 u32 match ip protocol 17 0xff match ip tos "$TOS_VOIP" 0xfc flowid 10:1
tc filter add dev "$INTERFACE" protocol ip parent 10: prio 1 u32 match ip protocol 17 0xff match ip dport "$PORT_VOIP" 0xffff flowid 10:1
# Video -> Band 2 (10:2)
tc filter add dev "$INTERFACE" protocol ip parent 10: prio 2 u32 match ip protocol 17 0xff match ip dport "$PORT_VIDEO" 0xffff flowid 10:2
# Bulk (TCP) -> Band 3 (10:3)
tc filter add dev "$INTERFACE" protocol ip parent 10: prio 3 u32 match ip protocol 6 0xff match ip dport "$PORT_BULK" 0xffff flowid 10:3

log "QoS setup done! VoIP is prioritized."
