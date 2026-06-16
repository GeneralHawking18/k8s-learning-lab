# Stage 4 — Service: địa chỉ ổn định, cân tải và service discovery

> **Mục tiêu của Stage này**
>
> Bạn sẽ tự tay viết file YAML khai báo hai Service (`api` kiểu ClusterIP và `web` kiểu NodePort),
> hiểu tại sao Service là cầu nối không thể thiếu giữa các Pod, rồi quan sát load balancing thực tế
> bằng cách gọi `web` nhiều lần và thấy tên Pod đổi qua từng lần.

---

## 1. Tại sao cần Service?

Sau Stage 3 bạn đã có Pod chạy, nhưng có một vấn đề: **IP của Pod không ổn định**.

Mỗi khi Kubernetes tạo lại Pod (do Pod chết, node gặp sự cố, hay bạn tự xóa đi để thử nghiệm),
Pod mới sẽ nhận một địa chỉ IP **khác hoàn toàn** so với Pod cũ. Nếu `web` kết nối thẳng vào IP
của `api`, kết nối sẽ gãy ngay khi Pod `api` khởi động lại.

**Service** giải quyết vấn đề này bằng cách cung cấp:

1. **Một địa chỉ IP ảo ổn định (ClusterIP)** — không đổi dù Pod đến rồi đi.
2. **Tên DNS cố định** — tên của Service chính là tên DNS mà các Pod khác trong cluster có thể
   dùng để kết nối. Service tên `api` → DNS là `api` (hoặc `api.default.svc.cluster.local`).
3. **Load balancing tự động** — mỗi request được phân phối đến một trong các Pod đang chạy thỏa
   mãn `selector`.

---

## 2. Các khái niệm nền tảng

### 2.1 Selector — Service tìm Pod như thế nào?

Service dùng `selector` để lọc Pod. Ví dụ `selector: app: api` nghĩa là *"chuyển traffic đến
mọi Pod đang có label `app=api`"*. Vì Deployment `api` tạo Pod với label `app: api` (xem
`solution/k8s/03-deployment.yaml`), Service sẽ tự động nhận diện và cân tải qua đúng các Pod đó.

### 2.2 ClusterIP — chỉ dùng nội bộ

`type: ClusterIP` (mặc định) cấp cho Service một IP nội bộ chỉ có thể truy cập **từ bên trong
cluster**. Đây là kiểu phù hợp cho `api` vì bạn không muốn lộ nó ra ngoài — chỉ `web` mới cần
gọi vào `api`.

### 2.3 NodePort — mở ra ngoài

`type: NodePort` mở thêm một cổng cố định (ở đây là `30080`) trên **mọi node** trong cluster.
Bất kỳ traffic nào đến `<node-ip>:30080` đều được chuyển tiếp vào Service `web`, rồi từ đó phân
phối đến các Pod `web-*`.

Vì kind đã cấu hình `extraPortMappings` trong Stage 1 (ánh xạ `host 8080 → node port 30080`),
bạn truy cập `localhost:8080` từ máy host là đến thẳng Service `web` trong cluster.

### 2.4 Service discovery — `web` gọi `http://api` như thế nào?

Kubernetes tích hợp một DNS server nội bộ (CoreDNS). Khi bạn tạo Service tên `api`, CoreDNS tự
động đăng ký bản ghi DNS `api` trỏ đến ClusterIP của Service đó. Nhờ vậy container `web` chỉ cần
gọi `http://api` (đúng như biến môi trường `API_URL=http://api` được đặt ở Stage 3) — không cần
biết IP cụ thể, không cần cấu hình thêm.

---

## 3. Tự tạo `k8s/04-service.yaml`

Tạo file `k8s/04-service.yaml` trong thư mục `k8s/` của repo với nội dung sau:

```yaml
# Service = một "địa chỉ ổn định" + cân tải cho nhóm Pod (Pod đến/đi, IP đổi,
# nhưng Service thì cố định). Tên Service cũng là tên DNS trong cluster.
apiVersion: v1
kind: Service
metadata:
  name: api          # web gọi "http://api" chính là nhờ tên này
spec:
  type: ClusterIP    # chỉ truy cập được TỪ BÊN TRONG cluster
  selector:
    app: api
  ports:
    - port: 80
      targetPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  type: NodePort     # mở ra ngoài qua cổng cố định trên mọi node
  selector:
    app: web
  ports:
    - port: 80
      targetPort: 80
      nodePort: 30080  # khớp extraPortMappings trong kind-config -> localhost:8080
```

> **Bí thì xem** `solution/k8s/04-service.yaml` để đối chiếu.

---

## 4. Giải thích các trường trong YAML

| Trường | Ý nghĩa |
|--------|---------|
| `kind: Service` | Loại tài nguyên Kubernetes. |
| `type: ClusterIP` | Service chỉ truy cập được từ bên trong cluster (mặc định). |
| `type: NodePort` | Mở thêm cổng trên mọi node để traffic ngoài cluster đi vào. |
| `selector` | Bộ lọc label — Service chỉ chuyển traffic đến Pod khớp selector. |
| `port` | Cổng mà Service lắng nghe (cổng "ảo" của ClusterIP). |
| `targetPort` | Cổng thực tế trên container Pod. |
| `nodePort: 30080` | Cổng mở trên mỗi node (dải 30000–32767). Khớp `extraPortMappings` trong kind-config → `localhost:8080`. |

---

## 5. Áp dụng lên cluster

```bash
kubectl apply -f k8s/04-service.yaml
```

Kết quả mong đợi:

```
service/api created
service/web created
```

Kiểm tra Service vừa tạo:

```bash
kubectl get service
```

Bạn sẽ thấy `api` có `TYPE=ClusterIP` và `web` có `TYPE=NodePort` với `PORT(S)=80:30080/TCP`.

---

## 6. Kết quả mong đợi

Sau khi apply Service, gọi thử endpoint `web` từ máy host:

```bash
curl localhost:8080/
```

Kết quả trả về JSON có dạng:

```json
{"service":"web","pod":"web-7d9f8c6b5-abc12","api":{"service":"api","pod":"api-6c4b7f9d8-def34"}}
```

- **`pod`** (outer) — tên Pod `web` đang xử lý request này.
- **`api` → `pod`** (nested) — tên Pod `api` mà `web` đã gọi sang để lấy thông tin.

Gọi nhiều lần để thấy load balancing:

```bash
for i in $(seq 5); do curl -s localhost:8080/ | grep -o '"pod":"[^"]*"'; echo; done
```

Mỗi lần gọi, tên Pod trong kết quả sẽ **luân phiên** thay đổi vì Service phân phối request đến
các Pod khác nhau (3 Pod `web-*` và 2 Pod `api-*` từ Stage 3).

---

## 7. Tóm tắt thứ tự thực hiện

```
1. Tạo k8s/04-service.yaml (xem nội dung ở mục 3)
2. kubectl apply -f k8s/04-service.yaml
3. kubectl get service                         # kiểm tra Service đã tạo
4. curl localhost:8080/                        # thấy JSON có "pod" (web) và "api"."pod" (api)
5. for i in $(seq 5); do curl -s localhost:8080/ | grep -o '"pod":"[^"]*"'; echo; done
   # thấy tên Pod thay đổi → load balancing đang hoạt động
```

---

**Tiếp theo:** Stage 5 — ConfigMap & Secret: quản lý cấu hình và dữ liệu nhạy cảm tách khỏi image.
