# Stage 1 — Dựng cluster với kind

Trong stage này bạn sẽ tự tay tạo file cấu hình cluster, rồi dùng kind để khởi động
một cluster Kubernetes 4 node ngay trên máy mình.

> **Nhắc lại:** Tự tạo file ở thư mục gốc repo (không phải trong `solution/`). Nếu bí,
> xem đáp án tại `solution/cluster/kind-config.yaml`.

---

## Bước 1 — Tạo file `cluster/kind-config.yaml`

Tạo thư mục và file theo đường dẫn sau (tính từ gốc repo):

```
cluster/kind-config.yaml
```

Nội dung của file:

```yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  # control-plane là "bộ não" điều phối cluster. Mặc định KHÔNG chạy app trên đây.
  - role: control-plane
    # Map cổng 8080 trên máy bạn -> cổng NodePort 30080 trong cluster (xem Stage 4),
    # để bạn mở được app từ trình duyệt/curl ở localhost:8080.
    extraPortMappings:
      - containerPort: 30080
        hostPort: 8080
        protocol: TCP
  # 3 worker: nơi thực sự chạy các Pod. Cần >=2 worker để demo "node sập".
  - role: worker
  - role: worker
  - role: worker
```

Gõ tay hoặc chép nguyên nội dung trên — đừng bỏ sót dòng nào.

---

## Giải thích cấu hình

### 1 control-plane + 3 worker — tại sao lại cần nhiều worker?

kind là viết tắt của **Kubernetes IN Docker** — mỗi Node trong cluster thực chất là
một Docker container chạy trên máy bạn. Cấu hình trên tạo ra 4 Node:

- **1 control-plane:** "bộ não" của cluster. Đây là nơi chạy các thành phần điều phối
  như API server, scheduler, và controller manager. Kubernetes mặc định đặt một
  **taint** (nhãn cấm) lên control-plane để các Pod ứng dụng thông thường **không được
  lên lịch chạy ở đây** — bạn không muốn app của mình tranh tài nguyên với bộ não
  điều phối.

- **3 worker:** nơi thực sự chạy các Pod ứng dụng. Có đủ 3 worker là điều kiện cần để
  ở Stage 6 bạn **tắt hẳn một worker** (mô phỏng "node sập") mà cluster vẫn còn 2
  worker hoạt động và tự di chuyển Pod sang — đó chính là tính năng **self-healing** mà
  lab muốn bạn tận mắt chứng kiến.

### `extraPortMappings` — ánh xạ cổng ra ngoài

```yaml
extraPortMappings:
  - containerPort: 30080
    hostPort: 8080
    protocol: TCP
```

kind chạy cluster trong Docker, nghĩa là các Node thực chất là container bị cách ly
khỏi máy host của bạn. Dòng `extraPortMappings` bảo kind: *"hãy chuyển tiếp lưu lượng
từ cổng 8080 trên máy bạn vào cổng 30080 bên trong cluster."*

Ở Stage 4, bạn sẽ tạo một **Service kiểu NodePort** lắng nghe ở cổng 30080. Nhờ ánh
xạ này, bạn chỉ cần mở `http://localhost:8080` trên trình duyệt hoặc chạy
`curl localhost:8080` là truy cập được vào app, dù app đang chạy sâu bên trong cluster.

### Taint trên control-plane

Như đã đề cập, Kubernetes tự động thêm taint
`node-role.kubernetes.io/control-plane:NoSchedule` vào Node control-plane. Điều này có
nghĩa: trừ khi bạn khai báo **toleration** (chấp nhận taint đó), Pod của bạn sẽ không
bao giờ được xếp lịch lên control-plane. Đây là hành vi mặc định và là thực hành tốt —
hãy để control-plane tập trung vào việc điều phối cluster.

---

## Bước 2 — Tạo cluster

Chạy lệnh sau từ thư mục gốc repo (nơi chứa thư mục `cluster/`):

```bash
kind create cluster --name lab --config cluster/kind-config.yaml
```

kind sẽ kéo image Docker về (lần đầu mất vài phút), khởi động 4 container làm Node,
cài kubeconfig vào máy bạn, và in ra thông báo khi hoàn tất.

---

## Bước 3 — Kiểm tra cluster

```bash
kubectl get nodes
```

---

## Kết quả mong đợi

Lệnh `kubectl get nodes` phải hiện đúng **4 node**, tất cả ở trạng thái `Ready`:

```
NAME                 STATUS   ROLES           AGE   VERSION
lab-control-plane    Ready    control-plane   Xm    v1.x.x
lab-worker           Ready    <none>          Xm    v1.x.x
lab-worker2          Ready    <none>          Xm    v1.x.x
lab-worker3          Ready    <none>          Xm    v1.x.x
```

- Tên cluster là `lab` (từ flag `--name lab`), nên mỗi node đều có tiền tố `lab-`.
- **STATUS = `Ready`** với cả 4 node là dấu hiệu cluster khoẻ mạnh, sẵn sàng nhận Pod.
- Nếu một node vẫn ở `NotReady` sau 2-3 phút, chờ thêm chút — các thành phần nội bộ
  cần thời gian khởi động.

---

## Bí thì xem đáp án

Nếu file YAML của bạn có lỗi indent hoặc cluster không khởi động được, hãy đối chiếu
với file đáp án:

```
solution/cluster/kind-config.yaml
```
