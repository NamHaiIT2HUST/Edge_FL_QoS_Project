echo "=========================================================="
echo "[*] Khởi động máy chủ nhận dữ liệu (iperf3 server) chạy ngầm"
echo "=========================================================="
# H3 nhận luồng VoIP
h3 iperf3 -s -D
# H4 nhận luồng Video và Bulk Data (Best Effort)
h4 iperf3 -s -D

# Đợi 2 giây để đảm bảo server đã khởi động xong
sleep 2

echo "=========================================================="
echo "[*] Bắt đầu phát luồng lưu lượng cạnh tranh (Competing Flows)"
echo "=========================================================="

# 1. Luồng VoIP (H1 -> H3)
# -u: UDP | -b 100K: 100Kbps | -l 160: Kích thước gói tin 160 bytes chuẩn VoIP | -t 60: 60 giây
echo "-> Bơm luồng VoIP (100Kbps UDP) từ H1 sang H3..."
h1 iperf3 -c 10.0.3.1 -u -b 100K -l 160 -t 60 > data/pcap/h1_voip.log &

# 2. Luồng Video Streaming (H2 -> H4)
# -u: UDP | -b 8M: 8Mbps để chiếm phần lớn băng thông của link 10Mbps
echo "-> Bơm luồng Video (8Mbps UDP) từ H2 sang H4..."
h2 iperf3 -c 10.0.4.1 -u -b 8M -t 60 > data/pcap/h2_video.log &

# 3. Luồng Best Effort (H2 -> H4)
# Giao thức TCP mặc định của iperf3, sẽ cố gắng vắt kiệt toàn bộ băng thông trống (Bulk transfer)
echo "-> Bơm luồng Best Effort (TCP Bulk) từ H2 sang H4..."
h2 iperf3 -c 10.0.4.1 -t 60 > data/pcap/h2_best_effort.log &

echo "=========================================================="
echo "[!] Đang chạy giả lập trong 60 giây. Mạng R2-R3 sẽ bị nghẽn!"
echo "[!] Kết quả Throughput/Jitter được ghi vào thư mục data/pcap/"
echo "=========================================================="

# 3. Luồng TCP Bulk Data (Best Effort - BE)
# Không dùng -u (tức là chạy TCP mặc định), truyền tải dồn dập để gây nghẽn link 10Mbps
echo "-> Bơm luồng TCP Bulk (Best Effort) từ H2 sang H4..."
h2 iperf3 -c 10.0.4.1 -t 60 > data/pcap/h2_tcp_bulk.log &