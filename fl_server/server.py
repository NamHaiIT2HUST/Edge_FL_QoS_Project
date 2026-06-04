import flwr as fl
import logging

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)

strategy = fl.server.strategy.FedAvg(
    fraction_fit=1.0,  
    fraction_evaluate=1.0, 
    min_fit_clients=2, 
    min_evaluate_clients=2,
    min_available_clients=2,
)

if __name__ == "__main__":
    logger.info("[*] Khởi động Global Federated Learning Server tại cổng 8080...")

    fl.server.start_server(
        server_address="0.0.0.0:8080",
        config=fl.server.ServerConfig(num_rounds=3),
        strategy=strategy,
    )