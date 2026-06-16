# Service "web": service công khai. Trả về tên Pod của chính nó (để thấy
# load balancing) và gọi sang service "api" qua DNS nội bộ của Kubernetes.
import os
import socket

import httpx
from fastapi import FastAPI

app = FastAPI()

# Trong cluster, "http://api" là tên DNS của Service tên "api" (xem Stage 4).
# Khi chạy ngoài cluster, có thể override bằng biến môi trường API_URL.
API_URL = os.environ.get("API_URL", "http://api")


@app.get("/")
async def root():
    hostname = socket.gethostname()
    try:
        async with httpx.AsyncClient(timeout=2.0) as client:
            resp = await client.get(f"{API_URL}/")
            api_response = resp.json()
    except Exception as exc:  # noqa: BLE001 - học, không cần xử lý cầu kỳ
        api_response = {"error": str(exc)}
    return {"service": "web", "pod": hostname, "api": api_response}
