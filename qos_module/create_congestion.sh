#!/bin/bash
# ============================================================================
# create_congestion.sh
# Mục tiêu: ép Packet Loss cho VoIP ngay trước khi bật QoS.
# - Thiết lập tc qdisc trên interface r2-eth2 với queue cực nhỏ.
# - Kết quả mong muốn: khi link bottleneck bị vượt quá băng thông, UDP VoIP
#   sẽ drop (Lost/Total > 0%).
# ============================================================================

set -euo pipefail

INTERFACE="r2-eth2"

# Queue size cực nhỏ (đơn vị: số lượng packet trong qdisc FIFO cho netem/tbf tuỳ loại qdisc)
LIMIT_PKTS=1   # thử 1 trước; nếu vẫn không loss thì giảm/hoặc thay đổi sang 2, xem tcpdump

log() { echo "[create_congestion] $*"; }

log "Reset existing qdisc on $INTERFACE"
# Xóa qdisc root để tránh 'File exists'
# Chú ý: script phải chạy trong namespace của r2
ip link show dev "$INTERFACE" >/dev/null 2>&1 || {
  log "ERROR: Cannot find device $INTERFACE in current namespace";
  exit 1
}

tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

# Cách tạo loss nhạy nhất (portable): dùng netem limit queue cực nhỏ.
# netem limit=... sẽ drop khi hàng đợi đầy.
# Thêm thêm delay 0 để chỉ dùng cơ chế drop theo limit.
log "Attach netem qdisc with tiny limit=$LIMIT_PKTS on $INTERFACE"
# Netem: handle 1: root tùng qdisc
# delay 0ms để không ảnh hưởng jitter quá nhiều (tuỳ bạn có thể thêm 10ms)
# limit: số packet tối đa trong hàng đợi của netem
# Lưu ý: nếu hệ thống kernel không hỗ trợ 'limit' với netem thì chuyển sang tbf (bên dưới)

tc qdisc add dev "$INTERFACE" root handle 1: netem limit "$LIMIT_PKTS" delay 0ms

log "Show qdisc"
tc -s qdisc show dev "$INTERFACE" || true

log "(Debug) Nếu chưa thấy packet drop, hãy kiểm tra kernel support netem limit. Có thể thử LIMIT_PKTS=2 hoặc chuyển sang tbf." 

