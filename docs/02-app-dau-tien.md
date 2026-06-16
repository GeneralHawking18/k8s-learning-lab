# Stage 2 — Ứng dụng đầu tiên: build image và nạp vào cluster

> **Mục tiêu của Stage này**
>
> Bạn sẽ tự tay viết hai microservice Python (`api` và `web`), đóng gói chúng thành Docker image,
> rồi nạp những image đó vào cluster kind đã tạo ở Stage 1.
> Cuối stage, cluster sẽ có sẵn `api:v1` và `web:v1` — chuẩn bị cho Stage 3 (deploy bằng YAML).

---

## 1. Tổng quan hai service

| Service | Vai trò | Lộ ra ngoài? |
|---------|---------|-------------|
| `api`   | Service **nội bộ**: trả về tên Pod và có endpoint `/work` cố tình ngốn CPU (dùng ở Stage HPA) | Không |
| `web`   | Service **công khai**: trả về tên Pod của chính nó, đồng thời gọi sang `api` qua DNS nội bộ K8s | Có (LoadBalancer / NodePort) |

Thiết kế tách đôi như vậy để bạn thấy rõ **Service-to-Service communication** bên trong cluster và **load-balancing** khi scale.

---

## 2. Cấu trúc thư mục cần tạo

Tạo các file này ngay ở **gốc repo** (không phải bên trong `solution/`):

```
apps/
  api/
    main.py
    requirements.txt
    Dockerfile
  web/
    main.py
    requirements.txt
    Dockerfile
scripts/
  load-images.sh
```

> **Gợi ý:** Bạn tự gõ để học. Nếu bí, mở `solution/apps/` và `solution/scripts/load-images.sh` để tham khảo.

---

## 3. Service `api`

### 3.1 `apps/api/requirements.txt`

```
fastapi==0.115.0
uvicorn[standard]==0.30.6
```

Chỉ hai thư viện:
- `fastapi` — framework web tối giản, nhanh.
- `uvicorn[standard]` — ASGI server chạy FastAPI; `[standard]` kéo thêm `httptools` và `uvloop` để tốc độ tốt hơn.

### 3.2 `apps/api/main.py`

```python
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
```

**Giải thích:**
- `GET /` — trả về tên service và tên Pod. Khi bạn scale lên nhiều replica, mỗi lần gọi sẽ thấy `pod` khác nhau → chứng minh load balancing hoạt động.
- `GET /work` — chạy vòng lặp 5 triệu lần cộng số. Không có ý nghĩa tính toán thực, chỉ để đẩy CPU lên cao. Stage HPA sau sẽ dùng endpoint này.

### 3.3 `apps/api/Dockerfile`

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY main.py .
EXPOSE 80
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "80"]
```

**Giải thích từng dòng:**

| Dòng | Ý nghĩa |
|------|---------|
| `FROM python:3.12-slim` | Base image Python 3.12, bản `slim` để nhẹ hơn bản full (~50 MB thay vì ~350 MB). |
| `WORKDIR /app` | Đặt thư mục làm việc bên trong container. Các lệnh sau đều chạy từ `/app`. |
| `COPY requirements.txt .` | Copy file dependencies vào trước — tận dụng Docker layer cache: nếu `requirements.txt` không đổi, bước `pip install` sẽ được cache lại. |
| `RUN pip install --no-cache-dir -r requirements.txt` | Cài dependencies. `--no-cache-dir` tránh lưu cache pip vào image (tiết kiệm dung lượng). |
| `COPY main.py .` | Copy code ứng dụng vào sau — thay đổi code không làm mất cache của bước cài pip. |
| `EXPOSE 80` | Khai báo port 80 (tài liệu hóa cho người dùng; K8s không dùng giá trị này để mở port tự động). |
| `CMD [...]` | Lệnh mặc định khi container khởi động: chạy uvicorn lắng nghe `0.0.0.0:80`. |

---

## 4. Service `web`

### 4.1 `apps/web/requirements.txt`

```
fastapi==0.115.0
uvicorn[standard]==0.30.6
httpx==0.27.2
```

So với `api`, `web` có thêm `httpx` — HTTP client async để gọi sang service `api`.

### 4.2 `apps/web/main.py`

```python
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
```

**Giải thích:**
- `API_URL` mặc định là `"http://api"` — đây là tên DNS nội bộ của Kubernetes Service (bạn sẽ tạo ở Stage 4). Kubernetes tự phân giải tên `api` thành ClusterIP của Service tên đó.
- `httpx.AsyncClient` gọi HTTP sang service `api` bất đồng bộ. Timeout 2 giây tránh request treo lâu.
- Nếu `api` chưa sẵn sàng (ví dụ: chưa deploy), `except` bắt lỗi và trả về `{"error": "..."}` thay vì crash — hữu ích khi test từng service riêng lẻ.

### 4.3 `apps/web/Dockerfile`

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY main.py .
EXPOSE 80
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "80"]
```

Dockerfile giống hệt `api` — cùng pattern, chỉ khác `requirements.txt` (thêm `httpx`). Điều này có chủ ý: bạn sẽ thấy Kubernetes không quan tâm đến nội dung image, miễn là image tồn tại và lắng nghe đúng port.

---

## 5. Script `scripts/load-images.sh`

### 5.1 Tại sao cần script này?

> **⚠️ Landmine 1 — Image cục bộ KHÔNG tự thấy trong kind**
>
> **Khi bạn chạy `docker build`, image chỉ tồn tại trong Docker daemon trên máy bạn.
> Các node bên trong cluster kind là các container riêng biệt — chúng KHÔNG tự thấy image đó.**
>
> **Nếu bạn deploy mà quên nạp image vào cluster trước, Pod sẽ kẹt mãi ở trạng thái `ImagePullBackOff`.**
> Kind node sẽ cố kéo image từ Docker Hub, không tìm thấy (vì image chỉ là local), và báo lỗi.
>
> **Giải pháp:** Dùng lệnh `kind load docker-image <tên-image> --name <tên-cluster>` để "nạp" image
> từ Docker daemon vào bên trong các node kind. Script `load-images.sh` làm đúng việc đó.

### 5.2 Tạo `scripts/load-images.sh`

```bash
#!/usr/bin/env bash
# Build 2 image rồi NẠP vào cluster kind.
# ⚠️ Bắt buộc: image build trên máy bạn KHÔNG tự xuất hiện trong các node kind.
# Phải "kind load" thì node mới thấy, nếu không deploy sẽ lỗi ImagePullBackOff.
set -euo pipefail

CLUSTER="${CLUSTER:-lab}"

echo "==> Build api:v1"
docker build -t api:v1 apps/api

echo "==> Build web:v1"
docker build -t web:v1 apps/web

echo "==> Nạp image vào cluster kind '$CLUSTER'"
kind load docker-image api:v1 --name "$CLUSTER"
kind load docker-image web:v1 --name "$CLUSTER"

echo "==> Xong. Hai image api:v1 và web:v1 đã có trong cluster."
```

**Giải thích từng phần:**

| Dòng | Ý nghĩa |
|------|---------|
| `#!/usr/bin/env bash` | Shebang — tìm `bash` trong `PATH` thay vì hardcode `/bin/bash`. Tốt hơn khi chạy trên macOS (Homebrew bash). |
| `set -euo pipefail` | `-e`: dừng ngay nếu bất kỳ lệnh nào thất bại. `-u`: lỗi nếu dùng biến chưa khai báo. `-o pipefail`: bắt lỗi trong pipe. Ba flag này giúp script không âm thầm tiếp tục khi có lỗi. |
| `CLUSTER="${CLUSTER:-lab}"` | Tên cluster mặc định là `lab` (đã tạo ở Stage 1). Bạn có thể override: `CLUSTER=my-cluster ./scripts/load-images.sh`. |
| `docker build -t api:v1 apps/api` | Build image từ `apps/api/Dockerfile`, gắn tag `api:v1`. Chạy từ gốc repo nên context là `apps/api/`. |
| `docker build -t web:v1 apps/web` | Tương tự cho service `web`. |
| `kind load docker-image ... --name "$CLUSTER"` | Nạp image vào các node của cluster kind. **Đây là bước quan trọng nhất.** |

### 5.3 Cấp quyền thực thi

Sau khi tạo file, bạn **bắt buộc** phải chạy:

```bash
chmod +x scripts/load-images.sh
```

---

## 6. Chạy script

Đảm bảo bạn đang đứng ở **gốc repo**, cluster kind đã chạy, rồi:

```bash
./scripts/load-images.sh
```

Script sẽ tự động:
1. Build image `api:v1` từ `apps/api/`
2. Build image `web:v1` từ `apps/web/`
3. Nạp cả hai image vào cluster `lab`

---

## 7. Kết quả mong đợi

Khi script chạy xong **không có lỗi**, bạn sẽ thấy dòng cuối:

```
==> Xong. Hai image api:v1 và web:v1 đã có trong cluster.
```

Để xác nhận image đã thực sự có trong node, bạn có thể kiểm tra thêm (tùy chọn):

```bash
# Xem danh sách image bên trong node control-plane của cluster lab
docker exec lab-control-plane crictl images | grep -E 'api|web'
```

Kết quả sẽ liệt kê `api` và `web` với tag `v1`.

---

## 8. Tóm tắt thứ tự thực hiện

```
1. Tạo apps/api/requirements.txt
2. Tạo apps/api/main.py
3. Tạo apps/api/Dockerfile
4. Tạo apps/web/requirements.txt
5. Tạo apps/web/main.py
6. Tạo apps/web/Dockerfile
7. Tạo scripts/load-images.sh
8. chmod +x scripts/load-images.sh
9. ./scripts/load-images.sh
```

---

## 9. Bí thì xem gì?

- Code 6 file ứng dụng: `solution/apps/api/` và `solution/apps/web/`
- Script nạp image: `solution/scripts/load-images.sh`

---

**Tiếp theo:** Stage 3 — Pod & Deployment: viết Deployment YAML để deploy `api` và `web` lên cluster.
