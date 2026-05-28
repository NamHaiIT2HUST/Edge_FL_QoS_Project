import os
import time
import numpy as np
import pandas as pd
from collections import defaultdict
from scapy.all import sniff, IP, TCP, UDP

# Cấu hình tham số môi trường Edge
INTERFACE = "r1-eth1"  # Giao diện nhận traffic từ Host
DURATION = 60          # Cửa sổ thời gian thu thập (giây)
OUTPUT_CSV = "data/processed/flow_features.csv"

class FlowFeatureExtractor:
    def __init__(self):
        # Cấu trúc lưu trữ: keys là 5-tuple, values là dictionary lưu thông số
        self.flows = defaultdict(lambda: {
            'timestamps': [],
            'packet_sizes': [],
            'proto': None,
            'dst_ip': None
        })

    def process_packet(self, pkt):
        """Hàm callback xử lý từng gói tin ở mức Header."""
        if IP in pkt:
            src_ip = pkt[IP].src
            dst_ip = pkt[IP].dst
            pkt_len = len(pkt)
            timestamp = float(pkt.time)

            if TCP in pkt:
                proto_id = 6
                src_port = pkt[TCP].sport
                dst_port = pkt[TCP].dport
            elif UDP in pkt:
                proto_id = 17
                src_port = pkt[UDP].sport
                dst_port = pkt[UDP].dport
            else:
                return  # Bỏ qua các giao thức không liên quan (ICMP, ARP...)

            # Định danh luồng (5-tuple)
            flow_key = (src_ip, dst_ip, src_port, dst_port, proto_id)
            
            self.flows[flow_key]['timestamps'].append(timestamp)
            self.flows[flow_key]['packet_sizes'].append(pkt_len)
            self.flows[flow_key]['proto'] = proto_id
            self.flows[flow_key]['dst_ip'] = dst_ip

    def assign_label(self, dst_ip, proto_id):
        """
        Giả lập gán nhãn dựa trên kịch bản Topology của Sprint 1.
        Thực tế, bước này chỉ dùng để tạo Data Offline ban đầu.
        0: VoIP, 1: Video, 2: Best Effort.
        """
        if dst_ip == '10.0.3.1' and proto_id == 17:
            return 0  # VoIP (UDP)
        elif dst_ip == '10.0.4.1' and proto_id == 17:
            return 1  # Video (UDP)
        elif dst_ip == '10.0.4.1' and proto_id == 6:
            return 2  # Best Effort (TCP Bulk)
        return -1

    def compute_features(self):
        """Tính toán các đặc trưng thống kê và xuất ra DataFrame."""
        features_list = []
        
        for flow_key, data in self.flows.items():
            sizes = data['packet_sizes']
            timestamps = data['timestamps']
            proto_id = data['proto']
            dst_ip = data['dst_ip']
            
            # Chỉ tính toán các luồng có đủ số lượng gói tin để có ý nghĩa thống kê
            if len(sizes) < 5:
                continue

            # 1. Packet Size Features
            pkt_mean = np.mean(sizes)
            pkt_var = np.var(sizes)

            # 2. Inter-arrival Time (IAT) Features
            iats = np.diff(timestamps)
            iat_mean = np.mean(iats) if len(iats) > 0 else 0.0
            iat_var = np.var(iats) if len(iats) > 0 else 0.0

            # 3. Throughput Feature (Bytes/sec)
            duration = timestamps[-1] - timestamps[0]
            byte_rate = sum(sizes) / duration if duration > 0 else 0.0

            # 4. Gán nhãn
            label = self.assign_label(dst_ip, proto_id)
            if label == -1:
                continue

            features_list.append({
                'pkt_size_mean': round(pkt_mean, 4),
                'pkt_size_var': round(pkt_var, 4),
                'iat_mean': round(iat_mean, 6),
                'iat_var': round(iat_var, 6),
                'byte_rate': round(byte_rate, 4),
                'protocol_id': proto_id,
                'label': label
            })

        return pd.DataFrame(features_list)

def main():
    os.makedirs(os.path.dirname(OUTPUT_CSV), exist_ok=True)
    extractor = FlowFeatureExtractor()
    
    print(f"[*] Đang lắng nghe trên interface {INTERFACE}...")
    print(f"[*] Thu thập dữ liệu trong {DURATION} giây (Zero Payload Inspection)...")
    
    # store=False cực kỳ quan trọng để không làm treo RAM của Edge Router
    sniff(iface=INTERFACE, prn=extractor.process_packet, store=False, timeout=DURATION)
    
    print("\n[*] Quá trình thu thập kết thúc. Đang tính toán đặc trưng...")
    df = extractor.compute_features()
    
    if not df.empty:
        df.to_csv(OUTPUT_CSV, index=False)
        print(f"[+] Trích xuất thành công {len(df)} luồng giao thông.")
        print(f"[+] Dữ liệu đã được lưu tại: {OUTPUT_CSV}")
        print("-" * 40)
        print(df.head())
    else:
        print("[-] Không bắt được luồng dữ liệu hợp lệ nào. Vui lòng kiểm tra lại quá trình sinh traffic.")

if __name__ == "__main__":
    main()