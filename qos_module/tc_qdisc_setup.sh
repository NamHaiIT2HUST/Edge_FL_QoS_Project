#!/bin/bash
# ==============================================================================
# Script: Cấu hình Linux Traffic Control (tc) áp dụng chính sách QoS DiffServ
# Vị trí chạy: Core Router (R2)
# Chức năng: Áp dụng Hàng đợi ưu tiên (PRIO) trên interface r2-eth2 (link 10Mbps)
# ==============================================================================

INTERFACE="r2-eth2"

echo "[*] Xóa các cấu hình QoS cũ trên $INTERFACE..."
tc qdisc del dev $INTERFACE root 2>/dev/null

echo "[*] Đang khởi tạo Hàng đợi ưu tiên (Strict Priority Queuing)..."
# Tạo 3 dải băng (bands):
# Band 0 (1:1) -> Ưu tiên cao nhất (EF - VoIP)
# Band 1 (1:2) -> Ưu tiên trung bình (AF - Video)
# Band 2 (1:3) -> Ưu tiên thấp nhất (BE - TCP Bulk)
tc qdisc add dev $INTERFACE root handle 1: prio bands 3 priomap 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2

echo "[*] Áp dụng luật phân loại luồng (Mô phỏng hành động từ AI Agent)..."

# 1. Luồng VoIP (UDP Port 5001) -> Đẩy vào Band 0 (flowid 1:1)
tc filter add dev $INTERFACE protocol ip parent 1: prio 1 u32 match ip dport 5001 0xffff flowid 1:1

# 2. Luồng Video (UDP Port 5002) -> Đẩy vào Band 1 (flowid 1:2)
tc filter add dev $INTERFACE protocol ip parent 1: prio 2 u32 match ip dport 5002 0xffff flowid 1:2

# 3. Luồng Best Effort (TCP Bulk Port 5003) -> Đẩy vào Band 2 (flowid 1:3)
tc filter add dev $INTERFACE protocol ip parent 1: prio 3 u32 match ip dport 5003 0xffff flowid 1:3

echo "[+] Cấu hình QoS DiffServ thành công! VoIP sẽ không bị rớt gói khi mạng nghẽn."