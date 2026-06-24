#!/bin/bash
# ============================================================================
# tc_qdisc_setup.sh
# Cấu hình QoS DiffServ (prio 3 bands) trên R2 để ưu tiên VoIP khi nghẽn.
# - Link bottleneck: R2 <-> R3 via interface r2-eth2
# - Band 0: VoIP (ưu tiên cao nhất)  -> flowid 1:1
# - Band 2: Best Effort             -> flowid 1:3
# - Band 1: Video/AF (nếu cần)     -> flowid 1:2
# ============================================================================

set -euo pipefail

INTERFACE="r2-eth2"

# Destination ports phải KHỚP với traffic_gen.sh (sau khi bạn sửa VoIP/Bulk/Video port)
PORT_VOIP=5001
PORT_VIDEO=5002
PORT_BULK=5003

log() { echo "[tc_qdisc_setup] $*"; }

# Kiểm tra interface tồn tại trong namespace hiện tại
if ! ip link show dev "$INTERFACE" >/dev/null 2>&1; then
  log "ERROR: Cannot find device $INTERFACE (run inside r2 namespace và đảm bảo topology đã build)."
  exit 1
fi

log "Reset qdisc/filter trên $INTERFACE (idempotent)..."
# Xóa qdisc root (không còn phải lo 'File exists')
tc qdisc del dev "$INTERFACE" root 2>/dev/null || true

# Tắt/khởi tạo HTB không dùng ở đây. Dùng prio qdisc theo yêu cầu.
# prio: strict priority. bands=3.
log "Add prio qdisc (3 bands) on $INTERFACE"
# priomap: map các lớp (1..n) -> band. Giữ giống script cũ nhưng viết rõ ràng.
tc qdisc add dev "$INTERFACE" root handle 1: prio bands 3 \
  priomap 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2

# --- Limit queue nhỏ để quan sát drop khi nghẽn ---
# Với prio, việc 'drop' xảy ra theo queue limits của từng band.
# iproute2 prio qdisc hỗ trợ giới hạn bằng 'limit' ở từng band (tùy version).
# Cách portable hơn: gắn limit bằng 'tc qdisc add ... handle 1:X: prio ...' là không đơn giản.
# Do đó ở đây ta cấu hình limit cho từng class con bằng 'sfq' + limit.
# Tuy nhiên yêu cầu của đề bài: prio qdisc (3 bands). Ta vẫn giữ prio làm scheduler chính,
# và dùng 'bands priomap' để phân flow. Sau đó attach qdisc nhỏ cho từng band qua 'tc qdisc add ... parent 1:1'.

# Band 0 (VoIP) queue nhỏ
log "Attach SFQ qdisc with small limit for VoIP band (1:1)"
tc qdisc add dev "$INTERFACE" parent 1:1 handle 10: sfq perturb 10 limit 32

# Band 1 (Video) queue nhỏ hơn BE nhưng vẫn giới hạn
log "Attach SFQ qdisc with small limit for Video band (1:2)"
tc qdisc add dev "$INTERFACE" parent 1:2 handle 11: sfq perturb 10 limit 32

# Band 2 (Best Effort) queue rất nhỏ để gây drop khi quá tải
log "Attach SFQ qdisc with small limit for BE band (1:3)"
tc qdisc add dev "$INTERFACE" parent 1:3 handle 12: sfq perturb 10 limit 16

# --- Classify by dport ---
# Dùng u32 match theo destination port để đảm bảo VoIP thực sự đi vào band 0.
# (Tương ứng lựa chọn A: sửa traffic_gen.sh để iperf3 dùng đúng port.)
log "Add tc u32 filters (dport -> flowid)"

# VoIP UDP -> band 0
# parent 1: nghĩa là filter đặt trên prio root
# flowid 1:1 sẽ đưa vào band 1:1

tc filter add dev "$INTERFACE" protocol ip parent 1: prio 1 u32 \
  match ip protocol 17 0xff \
  match ip dport "$PORT_VOIP" 0xffff \
  flowid 1:1

# Video UDP -> band 1

tc filter add dev "$INTERFACE" protocol ip parent 1: prio 2 u32 \
  match ip protocol 17 0xff \
  match ip dport "$PORT_VIDEO" 0xffff \
  flowid 1:2

# Bulk TCP -> band 2

tc filter add dev "$INTERFACE" protocol ip parent 1: prio 3 u32 \
  match ip protocol 6 0xff \
  match ip dport "$PORT_BULK" 0xffff \
  flowid 1:3

log "QoS setup done on $INTERFACE"

# In trạng thái để bạn debug ngay trong Mininet CLI
log "--- tc qdisc show ---"
tc -s qdisc show dev "$INTERFACE"
log "--- tc filter show ---"
tc filter show dev "$INTERFACE" || true

