# Stage 5 — Scale thủ công: tăng/giảm số Pod theo nhu cầu

> **Mục tiêu của Stage này**
>
> Bạn sẽ hiểu `replicas` là gì, nắm hai cách thay đổi số Pod đang chạy, rồi tự tay scale
> Deployment `web` từ 3 lên 6 — quan sát load balancing trải đều trên nhiều Pod hơn — sau đó
> scale xuống 2 và xem Kubernetes dọn Pod dư ra.

---

## 1. Scale là gì?

**Scale** (tăng/giảm quy mô) trong Kubernetes đơn giản là **đổi giá trị `replicas`** trong
Deployment. Khi bạn tăng `replicas`, Kubernetes tạo thêm Pod để đáp ứng. Khi bạn giảm,
Kubernetes xóa bớt Pod cho đến khi đúng số khai báo.

Bạn không chỉ định được Pod cụ thể nào bị xóa — Kubernetes tự quyết định theo thứ tự ưu tiên nội bộ (thường ưu tiên xóa Pod chưa sẵn sàng hoặc mới tạo gần đây). Service và selector không đổi; các Pod mới tự động gia nhập "nhóm" ngay khi
chúng có đúng label.

---

## 2. Hai cách scale

### Cách 1 — Sửa file YAML rồi `kubectl apply`

Mở `k8s/03-deployment.yaml`, tìm Deployment `web`, đổi:

```yaml
spec:
  replicas: 6   # đổi từ 3 thành 6
```

Rồi chạy:

```bash
kubectl apply -f k8s/03-deployment.yaml
```

**Khi nào dùng:** Đây là cách **khai báo lâu dài**. Thay đổi được lưu trong file — khi bạn
commit file vào Git, toàn team biết "môi trường này đang chạy 6 replica" và bất kỳ ai chạy
`kubectl apply` về sau đều ra đúng trạng thái đó. Phù hợp với production và CI/CD.

### Cách 2 — `kubectl scale` nhanh

```bash
kubectl scale deployment web --replicas=6
```

Lệnh này gọi thẳng vào Kubernetes API, thay đổi `replicas` **ngay lập tức** mà không cần chạm
vào file YAML.

**Khi nào dùng:** Đây là cách **tạm thời, nhanh**. Dùng khi bạn cần xử lý tình huống gấp (ví
dụ: traffic tăng đột ngột) hoặc đang thử nghiệm. Lưu ý — nếu sau đó ai đó chạy lại `kubectl
apply -f k8s/03-deployment.yaml` với `replicas: 3` cũ trong file, số Pod sẽ bị kéo lại về 3.
Thay đổi bằng `kubectl scale` **không được lưu trong file YAML**.

> **Nguyên tắc nhớ mãi:** `kubectl apply` = nguồn sự thật nằm trong file; `kubectl scale` =
> nhanh nhưng "dễ mất" nếu file cũ được apply lại.

---

## 3. Thực hành: scale `web` lên 6

### Bước 1 — Scale up

```bash
kubectl scale deployment web --replicas=6
```

Kết quả mong đợi ngay lập tức:

```
deployment.apps/web scaled
```

### Bước 2 — Quan sát Pod mới xuất hiện

```bash
kubectl get pods -l app=web -o wide
```

Bạn sẽ thấy **6 Pod `web-*`** đang ở trạng thái `Running` (hoặc vài Pod mới đang `ContainerCreating`
nếu bạn chạy lệnh này ngay sau khi scale — chờ vài giây rồi chạy lại). Cột `NODE` cho thấy
Kubernetes phân bổ Pod lên các node khác nhau trong cluster.

**Kết quả mong đợi:**

```
NAME                   READY   STATUS    RESTARTS   AGE    IP           NODE
web-xxxxxxxxx-aaaaa    1/1     Running   0          5m     10.244.0.5   lab-worker
web-xxxxxxxxx-bbbbb    1/1     Running   0          5m     10.244.1.3   lab-worker2
web-xxxxxxxxx-ccccc    1/1     Running   0          5m     10.244.0.6   lab-worker
web-xxxxxxxxx-ddddd    1/1     Running   0          30s    10.244.1.4   lab-worker2
web-xxxxxxxxx-eeeee    1/1     Running   0          30s    10.244.0.7   lab-worker
web-xxxxxxxxx-fffff    1/1     Running   0          30s    10.244.1.5   lab-worker2
```

Đếm đủ 6 dòng, cột `READY` là `1/1` và `STATUS` là `Running` — thành công.

### Bước 3 — Quan sát load balancing trải đều trên 6 Pod

Gọi endpoint `web` 12 lần liên tiếp và in ra tên Pod đang xử lý mỗi request:

```bash
for i in $(seq 12); do curl -s localhost:8080/ | grep -o '"pod":"web[^"]*"'; done | sort -u
```

Giải thích lệnh:
- `curl -s localhost:8080/` — gọi `web` (qua NodePort 30080, được ánh xạ từ host port 8080 ở Stage 1).
- `grep -o '"pod":"web[^"]*"'` — trích chính xác phần `"pod":"web-xxxxxxxxx-xxxxx"` từ JSON trả về
  (JSON có dạng `{"service":"web","pod":"web-xxxxxxxxx-xxxxx","api":{...}}`). Pattern `web[^"]*` khớp
  chuỗi bắt đầu bằng `web` và kéo dài đến dấu `"` kế tiếp — đảm bảo chỉ lấy tên Pod `web-*`, không
  lấy lẫn Pod `api-*`.
- `sort -u` — sắp xếp và loại trùng để đếm có bao nhiêu Pod khác nhau đã được gọi đến.

Kết quả mong đợi — bạn sẽ thấy nhiều tên Pod `web-*` khác nhau:

```
"pod":"web-xxxxxxxxx-aaaaa"
"pod":"web-xxxxxxxxx-bbbbb"
"pod":"web-xxxxxxxxx-ccccc"
"pod":"web-xxxxxxxxx-ddddd"
"pod":"web-xxxxxxxxx-eeeee"
"pod":"web-xxxxxxxxx-fffff"
```

Với 3 replica ở Stage 4, mỗi lần gọi chỉ thấy tối đa 3 tên Pod. Bây giờ có 6, bạn thấy nhiều
tên hơn — **load balancing đang trải đều traffic trên toàn bộ 6 Pod**.

---

## 4. Scale xuống 2

### Bước 4 — Scale down

```bash
kubectl scale deployment web --replicas=2
```

### Bước 5 — Quan sát Pod bị xóa

```bash
kubectl get pods -l app=web
```

Kubernetes lập tức **xóa 4 Pod thừa**. Nếu bạn chạy lệnh ngay sau khi scale, có thể thấy một
vài Pod ở trạng thái `Terminating` trong vài giây trước khi biến mất hoàn toàn.

Kết quả mong đợi sau khi ổn định:

```
NAME                   READY   STATUS    RESTARTS   AGE
web-xxxxxxxxx-aaaaa    1/1     Running   0          10m
web-xxxxxxxxx-bbbbb    1/1     Running   0          10m
```

Chỉ còn 2 Pod `web-*` — đúng như khai báo.

---

## 5. Toàn bộ lệnh của Stage này

```bash
kubectl scale deployment web --replicas=6
kubectl get pods -l app=web -o wide
for i in $(seq 12); do curl -s localhost:8080/ | grep -o '"pod":"web[^"]*"'; done | sort -u
kubectl scale deployment web --replicas=2
kubectl get pods -l app=web
```

---

## 6. Tóm tắt

| | `kubectl apply -f ...` (sửa YAML) | `kubectl scale ...` |
|---|---|---|
| **Lưu trong file** | Có | Không |
| **Phù hợp với Git/CI** | Có | Không |
| **Tốc độ** | Cần sửa file trước | Một lệnh, tức thì |
| **Nguy cơ bị ghi đè** | Không (file là nguồn sự thật) | Có, nếu ai apply lại file cũ |
| **Dùng khi nào** | Thay đổi lâu dài, production | Thử nghiệm nhanh, xử lý khẩn cấp |

> **Bí thì đối chiếu `solution/k8s/03-deployment.yaml` nếu muốn đổi `replicas` trong file.**

---

**Tiếp theo:** Stage 6 — Self-healing: quan sát Kubernetes tự động phát hiện và phục hồi khi
Pod bị lỗi hoặc bị xóa đột ngột.
