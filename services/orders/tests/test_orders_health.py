from fastapi.testclient import TestClient

from orders.main import app, get_package_version

client = TestClient(app)


def test_health_returns_ok() -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "orders",
        "version": get_package_version(),
    }
