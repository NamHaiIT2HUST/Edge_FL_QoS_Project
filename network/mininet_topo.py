from mininet.net import Mininet
from mininet.node import Node
from mininet.link import TCLink
from mininet.cli import CLI
from mininet.log import setLogLevel, info


class LinuxRouter(Node):
    """
    Kế thừa class Node của Mininet, cấu hình node này hoạt động như một
    Router thực thụ bằng cách bật tính năng chuyển tiếp IP (IP Forwarding)
    trên Linux kernel.
    """

    def config(self, **params):
        super(LinuxRouter, self).config(**params)
        # Bật IP Forwarding để Router có thể chuyển gói tin giữa các interface
        self.cmd('sysctl -w net.ipv4.ip_forward=1')

    def terminate(self):
        # Tắt IP Forwarding khi đóng mạng để dọn dẹp không gian Kernel
        self.cmd('sysctl -w net.ipv4.ip_forward=0')
        super(LinuxRouter, self).terminate()


def run_topology():
    # Sử dụng TCLink để có thể can thiệp vào băng thông (bw)
    net = Mininet(topo=None, build=False, link=TCLink)

    info('*** [1] Thêm các Edge và Core Routers\n')
    # SỬA LỖI Ở ĐÂY: Dùng addHost thay vì addNode
    r1 = net.addHost('r1', cls=LinuxRouter, ip='10.0.1.254/24')
    r2 = net.addHost('r2', cls=LinuxRouter, ip='10.0.12.2/24')
    r3 = net.addHost('r3', cls=LinuxRouter, ip='10.0.23.2/24')

    info('*** [2] Thêm các Hosts\n')
    # Cấp IP tĩnh và trỏ Default Gateway về Router kết nối trực tiếp
    h1 = net.addHost('h1', ip='10.0.1.1/24', defaultRoute='via 10.0.1.254')
    h2 = net.addHost('h2', ip='10.0.2.1/24', defaultRoute='via 10.0.2.254')
    h3 = net.addHost('h3', ip='10.0.3.1/24', defaultRoute='via 10.0.3.254')
    h4 = net.addHost('h4', ip='10.0.4.1/24', defaultRoute='via 10.0.4.254')

    info('*** [3] Tạo liên kết (Links) & Cấu hình QoS Bottleneck\n')
    # Liên kết Ingress (100Mbps)
    net.addLink(h1, r1, intfName2='r1-eth1', params2={'ip': '10.0.1.254/24'}, bw=100)
    net.addLink(h2, r1, intfName2='r1-eth2', params2={'ip': '10.0.2.254/24'}, bw=100)
    net.addLink(r1, r2, intfName1='r1-eth3', intfName2='r2-eth1', params1={'ip': '10.0.12.1/24'}, bw=100)

    # Nút thắt cổ chai (Bottleneck) giữa Core R2 và Egress R3: Cố định 10Mbps
    info('    -> Thiết lập Bottleneck 10Mbps tại R2 - R3\n')
    net.addLink(r2, r3, intfName1='r2-eth2', intfName2='r3-eth1', params1={'ip': '10.0.23.1/24'}, bw=10)

    # Liên kết Egress (100Mbps)
    net.addLink(r3, h3, intfName1='r3-eth2', params1={'ip': '10.0.3.254/24'}, bw=100)
    net.addLink(r3, h4, intfName1='r3-eth3', params1={'ip': '10.0.4.254/24'}, bw=100)

    info('*** [4] Khởi động hạ tầng mạng\n')
    net.build()
    net.start()

    info('*** [4.1] Thiết lập các kịch bản mạng trên R2 (r2-eth2)\n')
    # Thực thi script tạo nghẽn mạng
    r2.cmd('bash qos_module/create_congestion.sh r2-eth2')
    # Thực thi script QoS (Kịch bản 2) - Comment lại để test nghẽn mạng (Kịch bản 1) trước
    # r2.cmd('bash qos_module/tc_qdisc_setup.sh r2-eth2')
    r2.cmd('tc -s qdisc show dev r2-eth2')

    info('*** [5] Cấu hình Định tuyến Tĩnh (Static Routing)\n')
    # R1: Cần biết đường đến mạng 10.0.23.0/24 (R2-R3) và mạng đích 10.0.3.0/24, 10.0.4.0/24 qua R2
    r1.cmd('ip route add 10.0.23.0/24 via 10.0.12.2')
    r1.cmd('ip route add 10.0.3.0/24 via 10.0.12.2')
    r1.cmd('ip route add 10.0.4.0/24 via 10.0.12.2')

    # R2: Đứng ở giữa, cần biết đường về H1, H2 (qua R1) và H3, H4 (qua R3)
    r2.cmd('ip route add 10.0.1.0/24 via 10.0.12.1')
    r2.cmd('ip route add 10.0.2.0/24 via 10.0.12.1')
    r2.cmd('ip route add 10.0.3.0/24 via 10.0.23.2')
    r2.cmd('ip route add 10.0.4.0/24 via 10.0.23.2')

    # R3: Cần biết đường lùi về mạng 10.0.12.0/24 (R1-R2) và H1, H2 qua R2
    r3.cmd('ip route add 10.0.12.0/24 via 10.0.23.1')
    r3.cmd('ip route add 10.0.1.0/24 via 10.0.23.1')
    r3.cmd('ip route add 10.0.2.0/24 via 10.0.23.1')

    info('*** [6] Mạng sẵn sàng. Khởi động CLI Mininet\n')
    CLI(net)

    info('*** [7] Đóng mạng\n')
    net.stop()


if __name__ == '__main__':
    setLogLevel('info')
    run_topology()

