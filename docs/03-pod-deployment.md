# Stage 3 — Pod, Deployment và ReplicaSet: deploy ứng dụng lên cluster

> **Mục tiêu của Stage này**
>
> Bạn sẽ tự tay viết file YAML khai báo hai Deployment (`web` và `api`), áp dụng chúng lên
> cluster kind đã chuẩn bị ở Stage 1–2, rồi quan sát Kubernetes tự duy trì số lượng Pod đúng như
> khai báo — kể cả khi bạn cố tình xóa một Pod đi.

---

## 1. Các khái niệm nền tảng

### 1.1 Pod là gì?

**Pod** là đơn vị nhỏ nhất mà Kubernetes triển khai và quản lý. Một Pod bọc một hoặc nhiều container
lại với nhau — các container trong cùng một Pod chia sẻ network namespace (cùng địa chỉ IP) và
có thể mount chung volume.

Trong thực tế, 90% trường hợp một Pod chứa đúng một container. Bạn hiếm khi tạo Pod trực tiếp;
thay vào đó bạn khai báo **Deployment** và để Kubernetes tạo Pod cho bạn.

### 1.2 Deployment là gì?

**Deployment** là cách bạn nói với Kubernetes: *"Tôi muốn luôn có N bản (replica) của Pod này đang
chạy."* Kubernetes nhận khai báo đó, tạo đủ N Pod, và sau đó **liên tục giám sát** — nếu Pod nào
chết hoặc bị xóa, Kubernetes tự tạo lại để đảm bảo luôn đủ N.

Deployment còn hỗ trợ rolling update (cập nhật từng Pod một, không downtime) và rollback về phiên
bản cũ — những tính năng bạn sẽ khám phá ở các Stage sau.

### 1.3 ReplicaSet là gì?

Khi bạn tạo một Deployment, Kubernetes thực ra tạo ra một đối tượng trung gian tên là **ReplicaSet**.
ReplicaSet là thứ trực tiếp đếm và duy trì đúng số Pod. Deployment quản lý ReplicaSet (ví dụ: khi
bạn đổi image, Deployment tạo ReplicaSet mới và dần thay thế ReplicaSet cũ). Bạn không cần tạo
ReplicaSet thủ công — hãy luôn dùng Deployment.

---

## 2. Giải thích các trường trong YAML

Trước khi tạo file, hãy hiểu ý nghĩa từng trường quan trọng:

| Trường | Ý nghĩa |
|--------|---------|
| `replicas` | Số bản Pod Kubernetes phải duy trì. K8s tự tạo lại nếu thiếu, tự xóa nếu thừa. |
| `selector.matchLabels` | Deployment "nhận ra" Pod của mình qua label này. Phải khớp chính xác với `template.metadata.labels`. |
| `template.metadata.labels` | Label gắn vào mỗi Pod được tạo ra. Dùng để selector tìm đúng Pod. |
| `template.spec.containers` | Danh sách container chạy bên trong mỗi Pod. |
| `image` | Tên Docker image. Ở đây dùng `web:v1` và `api:v1` — đã được nạp vào cluster bằng `kind load` ở Stage 2. |
| `imagePullPolicy: IfNotPresent` | Chỉ kéo image từ registry nếu chưa có trên node. Vì image đã được `kind load` vào node, K8s sẽ dùng ngay bản local, **không** cố kéo từ Docker Hub (nếu kéo sẽ thất bại vì `web:v1`/`api:v1` không tồn tại trên Docker Hub). |
| `ports.containerPort` | Khai báo port container lắng nghe (thuần tài liệu hóa — K8s không tự mở port qua trường này). |
| `env` | Biến môi trường truyền vào container. `web` nhận `API_URL=http://api` để biết địa chỉ gọi sang service `api`. |

---

## 3. Tự tạo `k8s/03-deployment.yaml`

Tạo thư mục `k8s/` ở gốc repo (nếu chưa có) rồi tạo file `k8s/03-deployment.yaml` với nội dung
sau:

```yaml
# Deployment = "tôi muốn N bản (replica) của Pod này luôn chạy".
# K8s tự duy trì đúng N; Pod nào chết nó tạo lại.
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: web
          image: web:v1
          imagePullPolicy: IfNotPresent  # dùng image đã kind-load, không kéo từ mạng
          ports:
            - containerPort: 80
          env:
            - name: API_URL
              value: "http://api"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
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
```

> **Bí thì xem** `solution/k8s/03-deployment.yaml` để đối chiếu.

---

## 4. Áp dụng lên cluster

### 4.1 Apply Deployment

```bash
kubectl apply -f k8s/03-deployment.yaml
```

Lệnh `apply` đọc file YAML và nói với Kubernetes API server: *"Hãy tạo hoặc cập nhật các tài nguyên
này theo đúng khai báo."* Kubernetes lưu trạng thái mong muốn (desired state) và bắt đầu điều phối
để đạt được trạng thái đó.

Kết quả mong đợi:

```
deployment.apps/web created
deployment.apps/api created
```

### 4.2 Xem trạng thái Pod

```bash
kubectl get pods -o wide
```

`-o wide` hiện thêm cột IP của Pod và node đang chạy. Chờ vài giây cho đến khi cột `STATUS` chuyển
sang `Running`.

### 4.3 Xem chi tiết một Pod

```bash
kubectl describe pod <tên-pod>
```

`describe` in ra toàn bộ thông tin: node đang chạy, image, biến môi trường, các Event (rất hữu ích
khi debug — ví dụ `ImagePullBackOff` sẽ xuất hiện ở đây).

### 4.4 Xem log của một Pod

```bash
kubectl logs <tên-pod>
```

In ra stdout/stderr của container trong Pod. Thêm `-f` để stream log thời gian thực (giống
`tail -f`).

---

## 5. Quan sát K8s tự tạo lại Pod

Đây là phần thú vị nhất của Stage này: bạn xóa một Pod và xem Kubernetes lập tức tạo lại.

```bash
# Lấy tên Pod đầu tiên có label app=web
POD=$(kubectl get pod -l app=web -o jsonpath='{.items[0].metadata.name}')

# Xóa Pod đó
kubectl delete pod "$POD"

# Quan sát — Pod mới sẽ xuất hiện với tên khác (vài giây)
kubectl get pods -l app=web   # thấy Pod mới được tạo lại
```

**Tại sao Pod được tạo lại?** Vì Deployment khai báo `replicas: 3`. ReplicaSet liên tục kiểm tra:
*"Hiện có bao nhiêu Pod đang chạy với label `app=web`?"* Ngay khi con số xuống 2 (do bạn xóa một),
ReplicaSet tạo ngay Pod thứ 3 mới.

---

## 6. Kết quả mong đợi

Sau khi chạy `kubectl apply`, `kubectl get pods` phải cho kết quả tương tự:

```
NAME                   READY   STATUS    RESTARTS   AGE
api-xxxxxxxxx-xxxxx    1/1     Running   0          30s
api-xxxxxxxxx-xxxxx    1/1     Running   0          30s
web-xxxxxxxxx-xxxxx    1/1     Running   0          30s
web-xxxxxxxxx-xxxxx    1/1     Running   0          30s
web-xxxxxxxxx-xxxxx    1/1     Running   0          30s
```

- **3 Pod `web-*`** đều ở trạng thái `Running`
- **2 Pod `api-*`** đều ở trạng thái `Running`
- Sau khi xóa 1 Pod `web-*` → K8s tạo lại → vẫn có đủ 3 Pod `web-*`

---

## 7. Tóm tắt thứ tự thực hiện

```
1. Tạo thư mục k8s/ ở gốc repo
2. Tạo k8s/03-deployment.yaml (xem nội dung ở mục 3)
3. kubectl apply -f k8s/03-deployment.yaml
4. kubectl get pods -o wide          # chờ STATUS = Running
5. kubectl describe pod <tên-pod>    # xem chi tiết nếu cần debug
6. Xóa 1 Pod, quan sát K8s tạo lại
```

---

**Tiếp theo:** Stage 4 — Tạo Service để các Pod giao tiếp với nhau và để bạn truy cập `web` từ bên ngoài cluster.
