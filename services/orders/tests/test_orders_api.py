"""Тесты API сервиса заказов.

Карточки 1.2–1.4 — поведение заказов, 1.5 — проверка клиента перед созданием,
2.3–2.4 — отказоустойчивость, когда сервис клиентов недоступен.

Проверка клиента (ensure_account_exists) вызывается в api.py напрямую,
по умолчанию она подменена заглушкой в conftest. Тесты, которым важен ее
результат, подменяют ее сами: unittest.mock.patch на
orders.api.ensure_account_exists.
"""

from unittest.mock import patch

from fastapi import HTTPException, status

# --- Карточка 1.2: создание заказа ---


def test_create_order_returns_201(client):
    """Тест успешного создания заказа (Код 201)"""
    payload = {"client_id": 1, "item_name": "Тестовый товар", "quantity": 5}
    response = client.post("/orders", json=payload)

    assert response.status_code == 201
    data = response.json()
    assert data["item_name"] == "Тестовый товар"
    assert data["client_id"] == 1
    assert data["quantity"] == 5
    assert "id" in data


def test_invalid_payload_returns_422(client):
    """Тест ошибки валидации, если количество меньше 1 (Код 422)"""
    payload = {
        "client_id": 1,
        "item_name": "Тестовый товар",
        "quantity": 0,  # Невалидное количество
    }
    response = client.post("/orders", json=payload)

    assert response.status_code == 422


def test_invalid_payload_missing_field_returns_422(client):
    """Тест ошибки валидации, если обязательного поля нет (Код 422)"""
    payload = {"client_id": 1, "quantity": 2}  # нет item_name
    response = client.post("/orders", json=payload)

    assert response.status_code == 422


# --- Карточка 1.3: заказ по номеру ---


def test_get_order_success(client):
    """Тест успешного получения существующего заказа (Код 200)"""
    # Сначала создаем заказ
    payload = {"client_id": 1, "item_name": "Книга", "quantity": 1}
    create_resp = client.post("/orders", json=payload)
    order_id = create_resp.json()["id"]

    # Теперь запрашиваем его по ID
    response = client.get(f"/orders/{order_id}")

    assert response.status_code == 200
    assert response.json()["item_name"] == "Книга"


def test_get_order_not_found(client):
    """Тест получения несуществующего заказа (Код 404)"""
    response = client.get("/orders/9999")

    assert response.status_code == 404
    assert "9999" in response.json()["detail"]


# --- Карточка 1.4: список заказов клиента ---


def test_get_client_orders_success(client):
    """Тест списка заказов клиента: только его заказы, limit работает (Код 200)"""
    # Два заказа для клиента 5 и один для клиента 6
    client.post("/orders", json={"client_id": 5, "item_name": "Ручка", "quantity": 2})
    client.post("/orders", json={"client_id": 5, "item_name": "Карандаш", "quantity": 3})
    client.post("/orders", json={"client_id": 6, "item_name": "Тетрадь", "quantity": 1})

    response = client.get("/orders", params={"client_id": 5, "limit": 1})

    assert response.status_code == 200
    data = response.json()
    assert len(data) == 1
    assert data[0]["client_id"] == 5


def test_get_client_orders_empty(client):
    """Тест: у клиента без заказов список пуст, но код 200"""
    response = client.get("/orders", params={"client_id": 99})

    assert response.status_code == 200
    assert response.json() == []


# --- Карточки 1.5, 2.3, 2.4: проверка клиента и отказоустойчивость ---


def test_create_order_client_not_found(client):
    """Тест: заказ не создается, если сервис клиентов вернул 404"""

    with patch(
        "orders.api.ensure_account_exists",
        side_effect=HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="account 999 not found",
        ),
    ):
        payload = {"client_id": 999, "item_name": "Телефон", "quantity": 1}
        response = client.post("/orders", json=payload)

    assert response.status_code == 404

    # Заказ не должен был сохраниться в базу
    assert client.get("/orders", params={"client_id": 999}).json() == []


def test_create_order_client_service_unavailable(client):
    """Тест: если сервис клиентов не отвечает, возвращается код 503"""

    # Имитируем недоступность соседа: проверка клиента поднимает 503
    with patch(
        "orders.api.ensure_account_exists",
        side_effect=HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Сервис клиентов не отвечает",
        ),
    ):
        payload = {"client_id": 1, "item_name": "Телевизор", "quantity": 1}
        response = client.post("/orders", json=payload)

    assert response.status_code == 503
    assert "Сервис клиентов не отвечает" in response.json()["detail"]

    # Заказ не должен был сохраниться в базу
    assert client.get("/orders", params={"client_id": 1}).json() == []
