# Stage 7 — HPA: Kubernetes tự động scale theo CPU

> **Mục tiêu của Stage này**
>
> Bạn sẽ hiểu HPA (Horizontal Pod Autoscaler) là gì, tại sao cần khai báo
> `resources.requests.cpu`, cách cài đặt `metrics-server` đúng cho cluster kind,
> và tận mắt thấy Kubernetes **tự động tăng số replica** khi tải CPU tăng — rồi
> **tự giảm về** khi tải dừng.

---

## 1. HPA là gì?

**HPA (HorizontalPodAutoscaler)** là tính năng Kubernetes tự động tăng hoặc giảm số
replica của một Deployment (hoặc StatefulSet) dựa trên **chỉ số thực tế** như CPU,
memory, hoặc custom metrics.

| | Scale thủ công | HPA (tự động) |
|---|---|---|
| **Cách thực hiện** | `kubectl scale deployment api --replicas=3` | Kubernetes tự quyết định |
| **Thời gian phản ứng** | Phụ thuộc người vận hành | Vài chục giây sau khi metrics thay đổi |
| **Hoạt động 24/7** | Không (cần người theo dõi) | Có |
| **Scale-down khi hết tải** | Cần nhớ giảm lại tay | Tự giảm về `minReplicas` |

HPA liên tục (mặc định mỗi 15 giây) hỏi metrics-server về CPU thực tế của các Pod,
so sánh với **target**, rồi tính số replica cần thiết:

```
replica_mới = replica_hiện_tại × (CPU_thực_tế / CPU_target)
```

Ví dụ: 1 replica đang dùng 90% CPU, target là 50% → HPA tính cần
`1 × (90/50) ≈ 2` replica → scale lên 2.

---

## 2. Tạo `k8s/07-hpa.yaml`

Tạo file `k8s/07-hpa.yaml` với nội dung sau. File này **cập nhật** Deployment `api`
từ Stage 3 (thêm `resources`) và tạo HPA mới:

```yaml
# Cập nhật Deployment api: KHAI BÁO resources.requests cho CPU.
# ⚠️ HPA tính % CPU dựa trên request này — THIẾU request thì HPA KHÔNG hoạt động.
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
        - name: api
          image: api:v1
          imagePullPolicy: IfNotPresent
          ports:
            - containerPort: 80
          resources:
            requests:
              cpu: "100m"      # xin 0.1 CPU; HPA so CPU thực tế với mức này
            limits:
              cpu: "500m"
---
# HPA: tự tăng/giảm số replica của Deployment "api" để giữ CPU trung bình ~50%.
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: api
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: api
  minReplicas: 1
  maxReplicas: 6
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 50
```

> **Bí thì xem `solution/k8s/07-hpa.yaml`.**

> **Lưu ý:** `07-hpa.yaml` cũng đặt `replicas: 1` cho Deployment `api` — giảm xuống
> so với 2 replica ở Stage 3. Điều này hoàn toàn ổn vì HPA có `minReplicas: 1`, và
> từ đây chính HPA (không phải trường `replicas` trong Deployment) sẽ là người quyết
> định số replica thực tế.

---

## 3. Tại sao bắt buộc phải có `resources.requests.cpu`?

HPA tính **phần trăm CPU** theo công thức:

```
% CPU = CPU thực tế đang dùng / CPU request
```

Nếu Pod **không khai báo** `resources.requests.cpu`:

- Kubernetes không biết "mức nền" để so sánh.
- metrics-server vẫn báo CPU thực tế, nhưng HPA **không tính được %**.
- `kubectl get hpa` sẽ hiển thị cột TARGETS là `<unknown>/50%` mãi mãi.
- HPA không bao giờ scale.

Trong manifest trên, ta khai báo `requests.cpu: "100m"` (= 0.1 CPU core). Khi Pod
đang dùng 60m CPU thực tế → HPA tính `60m/100m = 60%` → vượt target 50% → scale lên.

`limits.cpu: "500m"` giới hạn Pod không ngốn quá 0.5 CPU, tránh một Pod chiếm toàn
bộ node.

---

## 4. Tạo `scripts/load-gen.sh`

Tạo file `scripts/load-gen.sh` với nội dung:

```bash
#!/usr/bin/env bash
# Tạo tải: chạy 1 Pod busybox trong cluster, liên tục gọi http://api/work
# để đẩy CPU của api lên -> HPA sẽ tự scale api lên.
# Dừng tải: Ctrl-C (Pod tự xóa nhờ --rm).
set -euo pipefail
echo "==> Bắn tải vào http://api/work ... (Ctrl-C để dừng)"
kubectl run load-gen --rm -it --restart=Never --image=busybox:1.36 -- \
  /bin/sh -c "while true; do wget -q -O- http://api/work >/dev/null; done"
```

Sau đó cấp quyền thực thi:

```bash
chmod +x scripts/load-gen.sh
```

> **Bí thì xem `solution/scripts/load-gen.sh`.**

**Giải thích:** Script khởi động một Pod `busybox` tạm thời (`--rm` tự xóa khi Ctrl-C)
bên trong cluster, liên tục gọi endpoint `/work` của Service `api`. Endpoint `/work`
cố tình thực hiện tính toán nặng để ngốn CPU — đây là cách tạo tải thực tế nhất trong
môi trường lab. Khi Ctrl-C, Pod `load-gen` tự xóa sạch.

---

## 5. Landmine quan trọng

> **⚠️ Landmine 3 — kind KHÔNG có sẵn `metrics-server`; cài mặc định cũng không chạy
> được trên kind nếu thiếu cờ `--kubelet-insecure-tls`.**
>
> **Triệu chứng:** `kubectl get hpa` hiển thị cột TARGETS là `<unknown>/50%` mãi mãi,
> HPA không bao giờ scale dù CPU đang cao ngất.
>
> **Nguyên nhân:** HPA cần metrics-server để lấy chỉ số CPU thực tế. Cluster kind
> dùng kubelet với self-signed certificate không được ký bởi CA của cluster →
> metrics-server từ chối kết nối vì lỗi TLS. Cần thêm cờ `--kubelet-insecure-tls`
> để bỏ qua kiểm tra TLS (chỉ chấp nhận trong môi trường lab/dev).
>
> **Cách sửa — chạy theo thứ tự:**
>
> ```bash
> kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
> kubectl patch -n kube-system deployment metrics-server --type=json \
>   -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
> kubectl -n kube-system rollout status deployment/metrics-server --timeout=120s
> kubectl top nodes
> ```
>
> Lệnh cuối (`kubectl top nodes`) xác nhận metrics-server đang hoạt động — bạn sẽ
> thấy CPU và memory của từng node. Nếu vẫn báo lỗi, đợi thêm 30 giây rồi thử lại.
> **Chỉ tiếp tục Stage này khi `kubectl top nodes` trả về số liệu thực.**

---

## 6. Kịch bản thực hành đầy đủ

### Bước 1 — Cài và patch metrics-server

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch -n kube-system deployment metrics-server --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl -n kube-system rollout status deployment/metrics-server --timeout=120s
kubectl top nodes
```

Kết quả mong đợi của `kubectl top nodes`:
```
NAME                CPU(cores)   CPU%   MEMORY(bytes)   MEMORY%
lab-control-plane   150m         7%     600Mi           30%
lab-worker          80m          4%     400Mi           20%
lab-worker2         75m          3%     380Mi           19%
lab-worker3         70m          3%     360Mi           18%
```

### Bước 2 — Apply manifest HPA

```bash
kubectl apply -f k8s/07-hpa.yaml
```

Kết quả mong đợi:
```
deployment.apps/api configured
horizontalpodautoscaler.autoscaling/api created
```

Kiểm tra HPA đang nhận được metrics (đợi 30–60 giây sau khi apply):

```bash
kubectl get hpa -w
```

Cột TARGETS phải hiển thị dạng `<số>%/50%` (ví dụ `2%/50%`), **không phải**
`<unknown>/50%`. Nếu vẫn thấy `<unknown>` sau 2 phút → quay lại Bước 1.

### Bước 3 — Mở hai terminal song song

**Terminal 1 — Theo dõi HPA và Pod:**

```bash
kubectl get hpa -w
# Khi thấy HPA ổn định, mở thêm:
kubectl get pods -l app=api -w
```

**Terminal 2 — Bắn tải:**

```bash
./scripts/load-gen.sh
```

### Bước 4 — Quan sát scale-up

Trong Terminal 1, sau 1–2 phút bạn sẽ thấy:

```
NAME   REFERENCE        TARGETS    MINPODS   MAXPODS   REPLICAS   AGE
api    Deployment/api   2%/50%     1         6         1          1m
api    Deployment/api   85%/50%    1         6         1          2m
api    Deployment/api   85%/50%    1         6         2          2m
api    Deployment/api   60%/50%    1         6         3          3m
api    Deployment/api   48%/50%    1         6         3          4m
```

Số replica tăng dần từ 1 lên 3 (hoặc cao hơn, tối đa 6) cho đến khi CPU trung bình
ổn định quanh 50%.

### Bước 5 — Dừng tải và quan sát scale-down

Trong Terminal 2, nhấn **Ctrl-C** để dừng `load-gen`. Pod `load-gen` tự xóa.

Trong Terminal 1, HPA sẽ thấy CPU giảm về gần 0%. Tuy nhiên **HPA KHÔNG scale-down
ngay lập tức** — có cửa sổ ổn định (stabilization window) mặc định **~5 phút** cho
scale-down. Đây là thiết kế có chủ ý: tránh "flapping" khi tải dao động lên xuống
liên tục.

Sau khoảng 5 phút, bạn sẽ thấy:

```
api    Deployment/api   1%/50%     1         6         3          8m
api    Deployment/api   1%/50%     1         6         2          9m
api    Deployment/api   0%/50%     1         6         1          13m
```

Replica giảm dần về `minReplicas: 1`.

---

## 7. Toàn bộ lệnh của Stage này

```bash
kubectl apply -f k8s/07-hpa.yaml
kubectl get hpa -w
# terminal khác:  ./scripts/load-gen.sh
kubectl get pods -l app=api -w
```

---

## 8. Kết quả mong đợi

| Thời điểm | Quan sát |
|-----------|---------|
| **Sau `apply` + 30–60 giây** | `kubectl get hpa` hiển thị TARGETS dạng `<số>%/50%` — **KHÔNG phải `<unknown>`** |
| **Trong khi chạy `load-gen.sh`** | REPLICAS của `api` tăng từ 1 lên 3 hoặc hơn (tối đa 6) |
| **Sau khi Ctrl-C `load-gen`** | CPU giảm về gần 0%; sau ~5 phút REPLICAS giảm về 1 |

---

## 9. Tóm tắt

- **HPA** tự động tăng/giảm số replica theo CPU (hoặc custom metrics), không cần người
  vận hành can thiệp.
- **`resources.requests.cpu` là bắt buộc** — HPA tính `% CPU = thực tế / request`;
  thiếu request thì HPA không tính được và luôn hiện `<unknown>`.
- **metrics-server phải được cài và patch `--kubelet-insecure-tls`** trên kind —
  không có metrics-server thì HPA không nhận được dữ liệu CPU.
- **Scale-down không tức thì** — HPA có cửa sổ ổn định ~5 phút để tránh flapping;
  đừng nghĩ HPA hỏng khi thấy replica chưa giảm ngay sau khi dừng tải.

> **Bí thì xem `solution/k8s/07-hpa.yaml` và `solution/scripts/load-gen.sh`.**

---

**Tiếp theo:** Stage 8 — Dọn dẹp & tổng kết: nhìn lại hành trình Giai đoạn 1 và dọn
dẹp cluster lab.
