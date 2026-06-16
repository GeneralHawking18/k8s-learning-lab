# Stage 6 — Self-healing: Pod tự phục hồi khi node sập

> **Mục tiêu của Stage này**
>
> Bạn sẽ hiểu tại sao Kubernetes được gọi là "tự phục hồi" (self-healing), cách
> `topologySpreadConstraints` ép các Pod rải đều trên nhiều node khác nhau, và tận
> mắt thấy ứng dụng **vẫn sống** ngay cả khi một node bị dừng đột ngột — trong khi
> chờ K8s lên lịch lại Pod.

---

## 1. Vấn đề: tất cả replica trên cùng một node

Sau Stage 5, Deployment `web` đang ở **2 replica**; file `06-spread.yaml` ở stage này
nâng lên **4 replica** và thêm `topologySpreadConstraints`. Với 4 replica, Kubernetes có
thể đặt tất cả 4 Pod lên **cùng một node** nếu bộ scheduler thấy thuận tiện. Nếu node
đó sập → tất cả 4 Pod biến mất cùng một lúc → ứng dụng chết hoàn toàn trong thời gian
chờ K8s tạo lại Pod.

Giải pháp: dùng **`topologySpreadConstraints`** để ép K8s rải Pod **đều trên các node
khác nhau**. Node nào sập thì chỉ mất Pod trên node đó; các Pod còn lại trên node khác
**vẫn đang phục vụ traffic ngay lập tức**.

---

## 2. Tạo `k8s/06-spread.yaml`

Tạo file `k8s/06-spread.yaml` với nội dung sau (đây là Deployment `web` được cập nhật
— khi `kubectl apply`, nó sẽ thay thế Deployment hiện tại):

```yaml
# Cập nhật Deployment web: ÉP các replica rải ĐỀU trên các node khác nhau.
# Nhờ vậy khi 1 node sập, các replica ở node khác VẪN phục vụ traffic ngay.
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 4
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      topologySpreadConstraints:
        - maxSkew: 1                      # chênh lệch số Pod giữa các node <= 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app: web
      containers:
        - name: web
          image: web:v1
          imagePullPolicy: IfNotPresent
          ports:
            - containerPort: 80
          env:
            - name: API_URL
              value: "http://api"
```

> **Bí thì xem `solution/k8s/06-spread.yaml`.**

---

## 3. Giải thích `topologySpreadConstraints`

| Trường | Giá trị | Ý nghĩa |
|--------|---------|---------|
| `maxSkew` | `1` | Chênh lệch số Pod giữa hai node bất kỳ không được vượt quá 1. Ví dụ: với 4 Pod và 3 node, K8s có thể phân bổ 2-1-1 nhưng không được 3-1-0. |
| `topologyKey` | `kubernetes.io/hostname` | Mỗi "zone" là một **node riêng** (phân biệt theo hostname). Nếu bạn dùng cloud có nhiều AZ, bạn có thể đổi thành `topology.kubernetes.io/zone`. |
| `whenUnsatisfiable` | `DoNotSchedule` | Nếu không thể đặt Pod mà vẫn thỏa điều kiện maxSkew → **không schedule Pod đó** (Pod ở trạng thái `Pending`). Lựa chọn khác là `ScheduleAnyway` (cố schedule dù vi phạm, chấp nhận mất cân bằng). |
| `labelSelector` | `app: web` | Chỉ đếm Pod có label này khi tính toán spread — bạn chỉ muốn cân bằng các Pod `web`, không đếm lẫn Pod `api`. |

**Tại sao cần spread?** Khi 4 Pod rải trên 3 node (ví dụ 2-1-1), nếu node có 2 Pod
sập thì còn 2 Pod trên 2 node khác vẫn hoạt động. Service vẫn forward traffic đến
2 Pod còn sống — **ứng dụng không bị gián đoạn từ góc nhìn người dùng**.

---

## 4. Tạo `scripts/kill-node.sh`

Tạo file `scripts/kill-node.sh` với nội dung:

```bash
#!/usr/bin/env bash
# Giả lập "một máy bị sập" bằng cách DỪNG container của 1 worker node trong kind.
# Dùng: ./scripts/kill-node.sh            (dừng worker đầu tiên)
#       ./scripts/kill-node.sh lab-worker2
set -euo pipefail

NODE="${1:-lab-worker}"
echo "==> Dừng node: $NODE (giả lập node sập)"
docker stop "$NODE"
echo "==> Đã dừng. Theo dõi: kubectl get nodes ; kubectl get pods -o wide -w"
echo "==> Khôi phục lại sau bằng: docker start $NODE"
```

Sau đó cấp quyền thực thi:

```bash
chmod +x scripts/kill-node.sh
```

> **Bí thì xem `solution/scripts/kill-node.sh`.**

**Giải thích:** Script này dùng `docker stop` để dừng container Docker của một worker
node trong kind. Cluster kind chạy mỗi node như một Docker container — dừng container
đó giả lập đúng tình huống một máy chủ vật lý bị mất điện hoặc mất mạng. Cluster `lab`
có 3 worker (`lab-worker`, `lab-worker2`, `lab-worker3`) — script mặc định dừng
`lab-worker` nếu không truyền tham số.

---

## 5. Landmine quan trọng

> **⚠️ Landmine 2 — Self-healing KHÔNG tức thì.**
>
> Khi một node mất liên lạc, Kubernetes **không lập tức** evict (di chuyển) Pod sang
> node khác. Cơ chế hoạt động như sau:
>
> 1. Node controller phát hiện node không phản hồi → gắn taint
>    `node.kubernetes.io/unreachable` lên node đó.
> 2. Pod trên node đó có `tolerationSeconds` mặc định **khoảng 5 phút (300 giây)** cho
>    taint này — K8s chờ hết 300 giây mới evict Pod.
> 3. Sau 300 giây, Pod bị evict và được tạo lại trên node còn sống.
>
> **Đừng tưởng K8s hỏng khi thấy Pod vẫn `Terminating` trong nhiều phút!** Đây là thiết
> kế có chủ ý — tránh "storm" của việc di chuyển Pod khi node chỉ mất mạng tạm thời
> (flap).
>
> **Thứ cứu ứng dụng NGAY LẬP TỨC không phải rescheduling — mà là các replica đang
> chạy trên node KHÁC.** Node sập, Pod trên node đó offline, nhưng Service tự động
> ngừng forward traffic đến các Pod đó và chỉ gửi đến Pod còn sống. Người dùng không
> thấy gián đoạn.

> **⚠️ Landmine 4 — Demo cần cluster nhiều worker.**
>
> `topologySpreadConstraints` chỉ có tác dụng nếu cluster có nhiều node để rải Pod.
> Cluster `lab` đã được tạo với 3 worker từ Stage 1 — bạn đã sẵn sàng.

---

## 6. Kịch bản thực hành đầy đủ

### Bước 1 — Apply spread

```bash
kubectl apply -f k8s/06-spread.yaml
```

Kết quả mong đợi:
```
deployment.apps/web configured
```

### Bước 2 — Xác nhận Pod rải trên các node khác nhau

```bash
kubectl get pods -l app=web -o wide
```

Kết quả mong đợi — cột `NODE` cho thấy Pod phân bổ trên nhiều node:
```
NAME                   READY   STATUS    RESTARTS   AGE   IP           NODE
web-xxxxxxxxx-aaaaa    1/1     Running   0          30s   10.244.0.5   lab-worker
web-xxxxxxxxx-bbbbb    1/1     Running   0          30s   10.244.1.3   lab-worker2
web-xxxxxxxxx-ccccc    1/1     Running   0          30s   10.244.2.4   lab-worker3
web-xxxxxxxxx-ddddd    1/1     Running   0          30s   10.244.0.6   lab-worker
```

4 Pod trải trên 3 node (2-1-1), đúng với `maxSkew: 1`.

### Bước 3 — Giả lập node sập

```bash
./scripts/kill-node.sh lab-worker
```

Output:
```
==> Dừng node: lab-worker (giả lập node sập)
lab-worker
==> Đã dừng. Theo dõi: kubectl get nodes ; kubectl get pods -o wide -w
==> Khôi phục lại sau bằng: docker start lab-worker
```

### Bước 4 — Kiểm tra ứng dụng vẫn sống NGAY LẬP TỨC

Chạy vòng lặp curl trong khi node đang chết — ứng dụng vẫn trả lời:

```bash
for i in $(seq 10); do curl -m 2 -s localhost:8080/ | grep -o '"pod":"web[^"]*"'; sleep 1; done
```

Bạn sẽ thấy các tên Pod còn sống (trên `lab-worker2` và `lab-worker3`) tiếp tục trả lời.
Pod trên `lab-worker` không còn xuất hiện trong kết quả.

### Bước 5 — Xem trạng thái node

```bash
kubectl get nodes
```

Kết quả mong đợi:
```
NAME                STATUS     ROLES           AGE   VERSION
lab-control-plane   Ready      control-plane   1d    v1.29.x
lab-worker          NotReady   <none>          1d    v1.29.x
lab-worker2         Ready      <none>          1d    v1.29.x
lab-worker3         Ready      <none>          1d    v1.29.x
```

`lab-worker` hiển thị `NotReady`. Các node còn lại vẫn `Ready`.

### Bước 6 — Theo dõi Pod tạo lại (sau ~5 phút)

```bash
kubectl get pods -l app=web -o wide -w
```

Sau khoảng **5 phút (300 giây)**, bạn sẽ thấy Pod trên `lab-worker` chuyển sang
`Terminating` rồi Pod mới được tạo trên `lab-worker2` hoặc `lab-worker3`. Tổng số Pod
`Running` trở về 4.

### Bước 7 — Khôi phục node

```bash
docker start lab-worker
```

Node `lab-worker` sẽ trở lại `Ready` sau vài chục giây.

---

## 7. Toàn bộ lệnh của Stage này

```bash
kubectl apply -f k8s/06-spread.yaml
kubectl get pods -l app=web -o wide
./scripts/kill-node.sh lab-worker
for i in $(seq 10); do curl -m 2 -s localhost:8080/ | grep -o '"pod":"web[^"]*"'; sleep 1; done
kubectl get nodes
kubectl get pods -l app=web -o wide -w
docker start lab-worker
```

---

## 8. Kết quả mong đợi

| Thời điểm | Quan sát |
|-----------|---------|
| **Ngay sau `kill-node.sh`** | Phần lớn request vẫn trả JSON từ các Pod còn sống; một số request có thể bị **timeout ~2s** vì traffic tới Pod trên node đã chết CHƯA bị gỡ khỏi Service cho đến khi eviction xảy ra (~5 phút — đúng cơ chế Landmine 2). Đây chính là lý do ta cần **readiness probe** (Giai đoạn 2) để gỡ endpoint nhanh hơn. |
| **Ngay sau `kill-node.sh`** | `kubectl get nodes` hiển thị `lab-worker` ở trạng thái `NotReady` |
| **Sau ~5 phút (300 giây)** | `kubectl get pods -l app=web -o wide` cho thấy tổng số Pod `Running` trở về 4, tất cả trên các node còn sống |
| **Sau `docker start lab-worker`** | `kubectl get nodes` hiển thị `lab-worker` trở lại `Ready` |

---

## 9. Tóm tắt

- **`topologySpreadConstraints`** đảm bảo Pod được rải đều trên các node — đây là lớp
  bảo vệ đầu tiên và quan trọng nhất.
- **Self-healing thực sự** là: ứng dụng sống sót ngay lập tức nhờ replica ở node khác,
  **không phải** nhờ K8s tạo lại Pod nhanh (việc đó mất ~5 phút mặc định).
- **`whenUnsatisfiable: DoNotSchedule`** đảm bảo K8s không vi phạm ràng buộc spread
  ngay cả khi schedule Pod mới.

> **Bí thì xem `solution/k8s/06-spread.yaml` và `solution/scripts/kill-node.sh`.**

---

**Tiếp theo:** Stage 7 — Horizontal Pod Autoscaler: để Kubernetes tự động scale số
replica dựa trên CPU/memory thực tế.
