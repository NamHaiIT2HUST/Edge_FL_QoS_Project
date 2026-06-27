#!/usr/bin/env bash
# ============================================================================
# create_congestion.sh
# Kich ban 1: Khong co QoS
# ============================================================================
set -euo pipefail
INTERFACE="${1:-r2-eth2}"

log() { echo "[create_congestion] $*"; }

tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

log "1. Tao HTB root gioi han 10Mbps"
# FIX QUAN TRONG: default 1 (tat ca traffic di vao class 1:1)
tc qdisc add dev "$INTERFACE" root handle 1: htb default 1
tc class add dev "$INTERFACE" parent 1: classid 1:1 htb rate 10mbit burst 15k

log "2. Tao hang doi FIFO kich thuoc nho (10 packets) de de gay Loss"
# Queue 10 packets de dam bao TCP lap tuc gay rot goi cho UDP
tc qdisc add dev "$INTERFACE" parent 1:1 handle 10: pfifo limit 10

log "Congestion scenario applied. Network is bottlenecked with small queue."
