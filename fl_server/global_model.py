import torch
import torch.nn as nn

class QoS_1D_CNN(nn.Module):
    """Mô hình 1D-CNN phân loại QoS (Tham khảo paper FedETC)"""
    def __init__(self, num_features=11, num_classes=3):
        super(QoS_1D_CNN, self).__init__()
        
        self.conv_block1 = nn.Sequential(
            nn.Conv1d(in_channels=1, out_channels=32, kernel_size=3, padding=1),
            nn.BatchNorm1d(32),
            nn.ReLU(),
            nn.MaxPool1d(kernel_size=2)
        )
        
        self.conv_block2 = nn.Sequential(
            nn.Conv1d(in_channels=32, out_channels=64, kernel_size=3, padding=1),
            nn.BatchNorm1d(64),
            nn.ReLU(),
            nn.MaxPool1d(kernel_size=2)
        )
        
        flatten_size = 64 * (num_features // 4)
        
        self.fc_block = nn.Sequential(
            nn.Flatten(),
            nn.Linear(flatten_size, 128),
            nn.ReLU(),
            nn.Dropout(0.5),
            nn.Linear(128, num_classes)
        )

    def forward(self, x):
        x = x.unsqueeze(1) 
        x = self.conv_block1(x)
        x = self.conv_block2(x)
        return self.fc_block(x)