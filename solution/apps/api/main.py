# Service "api": service nội bộ, KHÔNG lộ ra ngoài.
# Có endpoint /work cố tình ngốn CPU để sau này kích hoạt tự-động-scale (HPA).
import socket
import time

from fastapi import FastAPI

app = FastAPI()


@app.get("/")
def root():
    # socket.gethostname() trả về tên host của container = tên Pod trong K8s.
    return {"service": "api", "pod": socket.gethostname()}


@app.get("/work")
def work():
    # Vòng lặp tính toán vô nghĩa để đẩy CPU lên cao trong ~chốc lát.
    start = time.time()
    total = 0
    for i in range(5_000_000):
        total += i
    return {
        "service": "api",
        "pod": socket.gethostname(),
        "result": total,
        "took_sec": round(time.time() - start, 3),
    }
