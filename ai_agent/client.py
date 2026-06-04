import os
import flwr as fl
import torch
import torch.nn as nn
from collections import OrderedDict

# Import các thành phần từ code Local Train hôm trước
import sys
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from ai_agent.local_train import load_and_preprocess_data, QoS1DCNN, LEARNING_RATE

# 1. Load Data và khởi tạo Model
X_train, y_train, X_test, y_test = load_and_preprocess_data()
model = QoS1DCNN(num_features=X_train.shape[1], num_classes=3)
criterion = nn.CrossEntropyLoss()
optimizer = torch.optim.Adam(model.parameters(), lr=LEARNING_RATE)

# 2. Định nghĩa FL Client kế thừa từ Flower
class EdgeRouterClient(fl.client.NumPyClient):
    def get_parameters(self, config):
        """Lấy trọng số (weights) hiện tại của model để gửi lên Server"""
        return [val.cpu().numpy() for _, val in model.state_dict().items()]

    def set_parameters(self, parameters):
        """Nhận trọng số mới từ Server gán vào model cục bộ"""
        params_dict = zip(model.state_dict().keys(), parameters)
        state_dict = OrderedDict({k: torch.tensor(v) for k, v in params_dict})
        model.load_state_dict(state_dict, strict=True)

    def fit(self, parameters, config):
        """Huấn luyện model với data cục bộ của Edge Router"""
        self.set_parameters(parameters)
        model.train()

        for _ in range(5):
            optimizer.zero_grad()
            outputs = model(X_train)
            loss = criterion(outputs, y_train)
            loss.backward()
            optimizer.step()
            
        return self.get_parameters(config={}), len(X_train), {}

    def evaluate(self, parameters, config):
        """Kiểm tra độ chính xác sau khi gộp trọng số"""
        self.set_parameters(parameters)
        model.eval()
        with torch.no_grad():
            outputs = model(X_test)
            loss = criterion(outputs, y_test).item()
            _, predicted = torch.max(outputs.data, 1)
            accuracy = (predicted == y_test).sum().item() / len(y_test)
        return float(loss), len(X_test), {"accuracy": float(accuracy)}

if __name__ == "__main__":
    print("[*] Khởi động Edge Router FL Client... Đang kết nối tới Server...")

    fl.client.start_client(server_address="127.0.0.1:8080", client=EdgeRouterClient().to_client())