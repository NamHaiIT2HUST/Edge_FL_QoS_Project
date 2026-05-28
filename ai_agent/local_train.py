import os
import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import DataLoader, TensorDataset
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

# Cấu hình đường dẫn
INPUT_CSV = "data/processed/flow_features.csv"
MODEL_PATH = "data/local_model.pth"

# Hyperparameters
EPOCHS = 50
BATCH_SIZE = 16
LEARNING_RATE = 0.001

class QoS1DCNN(nn.Module):
    """Kiến trúc mạng 1D-CNN tối ưu hóa cho Edge Device."""
    def __init__(self, num_features, num_classes):
        super(QoS1DCNN, self).__init__()
        # Input shape cho Conv1d: (Batch, Channels, Length)
        self.conv_layer = nn.Sequential(
            nn.Conv1d(in_channels=1, out_channels=16, kernel_size=2, padding=1),
            nn.BatchNorm1d(16),
            nn.ReLU(),
            nn.MaxPool1d(kernel_size=2)
        )
        
        # Flatten size: out_channels * (Length sau MaxPool)
        # Với L=6, kernel=2, pad=1 -> L_out = 7. MaxPool(2) -> 3
        # Flatten = 16 * 3 = 48
        self.fc_layer = nn.Sequential(
            nn.Linear(16 * 3, 32),
            nn.ReLU(),
            nn.Dropout(0.2),
            nn.Linear(32, num_classes)
        )

    def forward(self, x):
        x = self.conv_layer(x)
        x = x.view(x.size(0), -1)  # Flatten
        out = self.fc_layer(x)
        return out

def load_and_preprocess_data():
    """Đọc dữ liệu, chuẩn hóa (StandardScaler) và chuyển thành Tensors."""
    if not os.path.exists(INPUT_CSV):
        raise FileNotFoundError(f"Không tìm thấy file {INPUT_CSV}. Chạy feature_extractor.py trước.")
    
    df = pd.read_csv(INPUT_CSV)
    
    # Tách Features (X) và Label (y)
    X = df.drop('label', axis=1).values
    y = df['label'].values
    
    # Chia tập Train / Test (80/20)
    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42, stratify=y)
    
    # Chuẩn hóa dữ liệu (Rất quan trọng cho CNN)
    scaler = StandardScaler()
    X_train = scaler.fit_transform(X_train)
    X_test = scaler.transform(X_test)
    
    # Reshape cho Conv1d: (Batch_size, Channels=1, Num_features)
    X_train = X_train.reshape(-1, 1, X.shape[1])
    X_test = X_test.reshape(-1, 1, X.shape[1])
    
    # Convert sang PyTorch Tensors
    X_train_t = torch.tensor(X_train, dtype=torch.float32)
    y_train_t = torch.tensor(y_train, dtype=torch.long)
    X_test_t = torch.tensor(X_test, dtype=torch.float32)
    y_test_t = torch.tensor(y_test, dtype=torch.long)
    
    return X_train_t, y_train_t, X_test_t, y_test_t

def main():
    print("[*] Đang khởi tạo Pipeline Huấn luyện AI...")
    
    # 1. Chuẩn bị dữ liệu
    X_train, y_train, X_test, y_test = load_and_preprocess_data()
    train_dataset = TensorDataset(X_train, y_train)
    train_loader = DataLoader(train_dataset, batch_size=BATCH_SIZE, shuffle=True)
    
    num_features = X_train.shape[2]
    num_classes = len(torch.unique(y_train))
    print(f"[+] Dữ liệu: {len(X_train)} mẫu train, {len(X_test)} mẫu test. Features: {num_features}.")
    
    # 2. Khởi tạo Mô hình, Loss function và Optimizer
    model = QoS1DCNN(num_features=num_features, num_classes=num_classes)
    criterion = nn.CrossEntropyLoss()
    optimizer = optim.Adam(model.parameters(), lr=LEARNING_RATE)
    
    # 3. Vòng lặp huấn luyện (Training Loop)
    print("\n[*] Bắt đầu huấn luyện mô hình 1D-CNN (Local Train)...")
    for epoch in range(1, EPOCHS + 1):
        model.train()
        epoch_loss = 0.0
        
        for batch_X, batch_y in train_loader:
            optimizer.zero_grad()
            outputs = model(batch_X)
            loss = criterion(outputs, batch_y)
            loss.backward()
            optimizer.step()
            
            epoch_loss += loss.item()
            
        if epoch % 10 == 0 or epoch == 1:
            avg_loss = epoch_loss / len(train_loader)
            print(f"    Epoch [{epoch:02d}/{EPOCHS}] - Loss: {avg_loss:.4f}")
            
    # 4. Đánh giá mô hình trên tập Test (Evaluation)
    model.eval()
    with torch.no_grad():
        test_outputs = model(X_test)
        _, predicted = torch.max(test_outputs.data, 1)
        correct = (predicted == y_test).sum().item()
        accuracy = 100 * correct / len(y_test)
        
    print(f"\n[+] Đánh giá mô hình trên tập Test. Độ chính xác (Accuracy): {accuracy:.2f}%")
    
    # 5. Lưu trọng số (Weights)
    os.makedirs(os.path.dirname(MODEL_PATH), exist_ok=True)
    torch.save(model.state_dict(), MODEL_PATH)
    print(f"[+] Đã lưu trọng số mô hình thành công tại: {MODEL_PATH}")

if __name__ == "__main__":
    main()