#!/usr/bin/env bash
# ============================================================================
# tc_qdisc_setup.sh
# Cấu hình QoS DiffServ (prio 3 bands) trên Router của Mininet (r2).
# Mục tiêu: ưu tiên VoIP dựa trên DSCP 0x2e (46) và/hoặc dport.
#
# Idempotent:
#   - Xóa qdisc root và các filter cũ để tránh lỗi "File exists".
#
# Cổng cần khớp với scripts/traffic_gen.sh (nếu bạn dùng traffic_gen hiện tại):
#   VoIP  UDP dport = 5001
#   Video UDP dport = 5002
#   Bulk  TCP dport = 5003
# ============================================================================

set -euo pipefail
IFS=$'\n\t'

INTERFACE="${1:-r2-eth2}" # cho phép truyền interface nếu cần

# Ports mapping (có thể chỉnh nếu traffic generator của bạn dùng port khác)
PORT_VOIP=5001
PORT_VIDEO=5002
PORT_BULK=5003

# DSCP 0x2e = 46 decimal.
# DSCP nằm trong 6 bit cao của trường TOS/Traffic Class.
DSCP_VOIP=0x2e

log() { echo "[tc_qdisc_setup] $*"; }

ensure_iface() {
  if ! ip link show dev "$INTERFACE" >/dev/null 2>&1; then
    log "ERROR: Cannot find device '$INTERFACE'. Run this script inside the correct router namespace (e.g., r2) after net.build()/net.start()."
    exit 1
  fi
}

# --- Clean old configuration (idempotent) ---
clean_qdisc() {
  # Xóa qdisc root (nếu có)
  tc qdisc del dev "$INTERFACE" root 2>/dev/null || true
}

clean_filters() {
  # Trong một số trường hợp, filter có thể còn tồn tại ngay cả khi qdisc bị reset.
  # Cách an toàn nhất là xóa theo parent/prio kiểu u32 match.
  # Nếu hệ thống/phiên bản tc không cho xóa đúng, lệnh sẽ fail -> bỏ qua.
  for prio in 1 2 3; do
    tc filter del dev "$INTERFACE" protocol ip parent 1 prio "$prio" u32 2>/dev/null || true
  done
}

main() {
  ensure_iface

  log "Reset tc on $INTERFACE (idempotent)..."
  clean_filters
  clean_qdisc

  log "Add prio qdisc (3 bands) on $INTERFACE"

  # prio bands=3 -> 3 band tương ứng flowid 1:1, 1:2, 1:3
  # priomap map các class index tới band.
  # 3 bands => priomap có 16 phần tử (mặc định cho skb priority 0..15).
  tc qdisc add dev "$INTERFACE" root handle 1: prio bands 3 \
    priomap 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2

  # Attach small SFQ per band (giúp quan sát drop khi nghẽn)
  tc qdisc add dev "$INTERFACE" parent 1:1 handle 10: sfq perturb 10 limit 32
  tc qdisc add dev "$INTERFACE" parent 1:2 handle 11: sfq perturb 10 limit 32
  tc qdisc add dev "$INTERFACE" parent 1:3 handle 12: sfq perturb 10 limit 16

  log "Add tc u32 filters (DSCP + dport -> flowid)"

  # VoIP ưu tiên:
  # - Match DSCP: DSCP nằm trong bits cao của TOS.
  #   ip tos byte: (DSCP << 2)
  #   DSCP 0x2e => tos = 0x2e<<2 = 0xb8
  # - Match ip protocol UDP
  # - Fallback: match dport VoIP
  #
  # Parent 1: , prio filter 1 (cao nhất)

  # DSCP match -> band 0
  tc filter add dev "$INTERFACE" protocol ip parent 1: prio 1 u32 \
    match ip protocol 17 0xff \
    match ip tos 0xb8 0xfc \
    flowid 1:1

  # Fallback dport VoIP -> band 0
  tc filter add dev "$INTERFACE" protocol ip parent 1: prio 1 u32 \
    match ip protocol 17 0xff \
    match ip dport "$PORT_VOIP" 0xffff \
    flowid 1:1

  # Video -> band 1
  tc filter add dev "$INTERFACE" protocol ip parent 1: prio 2 u32 \
    match ip protocol 17 0xff \
    match ip dport "$PORT_VIDEO" 0xffff \
    flowid 1:2

  # Bulk -> band 2
  tc filter add dev "$INTERFACE" protocol ip parent 1: prio 3 u32 \
    match ip protocol 6 0xff \
    match ip dport "$PORT_BULK" 0xffff \
    flowid 1:3

  log "QoS setup done on $INTERFACE"

  log "--- tc qdisc show ---"
  tc -s qdisc show dev "$INTERFACE" || true

  log "--- tc filter show ---"
  tc filter show dev "$INTERFACE" || true
}

main "$@"

