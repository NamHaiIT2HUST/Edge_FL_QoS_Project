echo "Bật IP Forwarding cho các node định tuyến..."
sysctl -w net.ipv4.ip_forward=1

echo "Cấu hình bảng định tuyến (Routing Tables)..."

# --- ROUTER R1 (Ingress Edge) ---
# Next-hop của R1 đi ra mạng ngoài là cổng r2-eth1 (10.0.12.2)
ip route add 10.0.23.0/24 via 10.0.12.2
ip route add 10.0.3.0/24 via 10.0.12.2
ip route add 10.0.4.0/24 via 10.0.12.2

# --- ROUTER R2 (Core) ---
# Phân nhánh định tuyến: Mạng 1 & 2 đẩy về R1, Mạng 3 & 4 đẩy xuống R3
ip route add 10.0.1.0/24 via 10.0.12.1
ip route add 10.0.2.0/24 via 10.0.12.1
ip route add 10.0.3.0/24 via 10.0.23.2
ip route add 10.0.4.0/24 via 10.0.23.2

# --- ROUTER R3 (Egress Edge) ---
# Next-hop của R3 ngược về nguồn là cổng r2-eth2 (10.0.23.1)
ip route add 10.0.12.0/24 via 10.0.23.1
ip route add 10.0.1.0/24 via 10.0.23.1
ip route add 10.0.2.0/24 via 10.0.23.1

echo "Cấu hình định tuyến hoàn tất!"