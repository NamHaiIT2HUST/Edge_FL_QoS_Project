- [ ] Kiểm tra traffic_gen.sh: VoIP/Video/BE đã gán đúng destination ports (5001/5002/5003)
- [ ] Xác nhận tc_qdisc_setup.sh chạy được trong namespace r2 và interface r2-eth2 tồn tại
- [ ] Tích hợp tc_qdisc_setup.sh vào workflow Mininet (sau net.start(), trước chạy traffic)
- [ ] Chạy mô phỏng: so sánh tc -s qdisc show và iperf3 kết quả (loss/jitter) trước vs sau QoS
- [ ] Nếu VoIP vẫn không rớt: giảm limit hơn nữa, tăng lưu lượng Bulk/Video hoặc giảm rate VoIP/size để nhạy drop

