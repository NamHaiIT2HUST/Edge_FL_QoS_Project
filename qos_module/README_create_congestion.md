# create_congestion.sh (tc cưỡng bức Packet Loss cho VoIP)

## Mục tiêu
Thiết lập `tc` trên interface `r2-eth2` để hàng đợi cực nhỏ, nhằm tạo Packet Loss tức thì.

## Cách chạy
Trong namespace của router R2 (quan trọng):
- Cách 1 (khuyến nghị): từ Python/Mininet gọi `r2.cmd(...)`.
- Cách 2: `nsenter`/`ip netns exec` tuỳ môi trường.

Ví dụ (Mininet CLI/prompt đang ở r2):
```bash
bash -lc "qos_module/create_congestion.sh"
```

## Verify Packet Drop
1) Xem cấu hình qdisc:
```bash
tc -s qdisc show dev r2-eth2
```
Bạn cần nhìn thấy qdisc `netem` và counter tăng ở mục `dropped` (hoặc ít nhất `overlimits`).

2) Xem thống kê theo thời gian khi chạy iperf3:
- Chạy song song:
```bash
watch -n 0.5 'tc -s qdisc show dev r2-eth2'
```
(trên Windows có thể không có watch; bạn có thể chạy lệnh lặp tay)

## Nếu vẫn chưa có Loss
- Kernel/driver có thể không drop đủ với `netem limit=1`. Thử:
  - `LIMIT_PKTS=2` hoặc `LIMIT_PKTS=0.5` (nếu hỗ trợ)
  - Chuyển sang `tbf` kết hợp với `drop` (phức tạp hơn)
- Kiểm tra đúng interface và đúng hướng nghẽn (R2->R3).
- Kiểm tra VoIP iperf3 có đúng dst port và có đi qua bottleneck.


