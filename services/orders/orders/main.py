"""Точка входа сервиса заказов.

Запуск вручную:
    uvicorn orders.main:app --reload --port 8002
"""

from importlib.metadata import PackageNotFoundError, version

from fastapi import FastAPI
from pydantic import BaseModel

from orders.api import router
from orders.config import settings


def get_package_version() -> str:
    try:
        return version("orders")
    except PackageNotFoundError:
        return "0.2.0"


app = FastAPI(
    title="Сервис заказов",
    description="Реализация лабораторной работы.",
    version=get_package_version(),
)

app.include_router(router)


class HealthRead(BaseModel):
    status: str
    service: str
    version: str


@app.get("/health", response_model=HealthRead, tags=["Служебное"], summary="Жив ли сервис")
def health() -> HealthRead:
    return HealthRead(
        status="ok",
        service=settings.service_name,
        version=get_package_version(),
    )
