# Stage 8 — Tổng kết Giai đoạn 1

> **Mục tiêu của Stage này**
>
> Nhìn lại toàn bộ những gì bạn đã xây dựng qua Stage 0–7, củng cố bản đồ khái niệm,
> và dọn dẹp cluster lab trước khi bước sang Giai đoạn 2.

---

## 1. Bản đồ khái niệm đã học

Dưới đây là chuỗi khái niệm bạn đã đi qua — mỗi dòng là một bước mở rộng so với bước trước:

| Khái niệm | Ý nghĩa cốt lõi |
|---|---|
| **Container** | Đóng gói ứng dụng + mọi phụ thuộc vào một đơn vị chạy được, cô lập với máy host. |
| **Cluster / Node** | Cluster là tập hợp máy (Node) do Kubernetes quản lý; control-plane điều phối, worker chạy ứng dụng. |
| **Pod** | Đơn vị nhỏ nhất Kubernetes lên lịch — một hoặc nhiều container chia sẻ network và storage. |
| **Deployment / ReplicaSet** | Deployment khai báo trạng thái mong muốn; ReplicaSet đảm bảo đúng số lượng Pod luôn chạy. |
| **Service (ClusterIP / NodePort)** | Địa chỉ ổn định (VIP) phía trước một nhóm Pod; ClusterIP dùng nội bộ, NodePort mở ra ngoài node. |
| **DNS discovery** | Kubernetes tự tạo bản ghi DNS cho mỗi Service — các Pod trong cluster gọi nhau bằng tên, không cần IP cứng. |
| **Scale thủ công** | `kubectl scale` thay đổi số replica ngay lập tức — đơn giản nhưng cần người thao tác. |
| **HPA (tự động scale)** | HorizontalPodAutoscaler liên tục đo CPU (qua metrics-server) và tự tăng/giảm replica để giữ mức tải mục tiêu. |
| **Self-healing** | Redundancy (nhiều replica) + reschedule (Kubernetes khởi động lại / dời Pod khi node chết) giữ ứng dụng luôn sống. |

---

## 2. Những thứ bạn đã tự tay xây

```
localhost:8080
    │
    │  (host port → NodePort 30080)
    ▼
Service: web (NodePort 30080)    ← Stage 4 — truy cập từ ngoài
    │
    │  load balancing
    ▼
Deployment: web (~4 replica, topology spread) ← Stage 3, nâng lên 4 ở Stage 6
    │   └── Pod × 4 (rải đều trên worker × 3)
    │
    │  http://api  (DNS nội bộ)
    ▼
Service: api (ClusterIP)         ← Stage 4 — chỉ truy cập nội bộ cluster
    │
    │  load balancing
    ▼
Deployment: api                  ← Stage 3
    │   └── Pod × N              ← tự tăng/giảm nhờ HPA (Stage 7)
    │
HPA: api (minReplicas: 1, maxReplicas: 6, target CPU 50%)  ← Stage 7
```

---

## 3. Dọn dẹp cluster

Khi bạn đã hoàn thành Giai đoạn 1, xóa cluster lab để giải phóng tài nguyên máy:

```bash
kind delete cluster --name lab
```

### Kết quả mong đợi

Sau lệnh trên, chạy kiểm tra:

```bash
kind get clusters
```

Kết quả mong đợi: lệnh không in ra `lab` (có thể in danh sách trống, hoặc chỉ các cluster khác nếu bạn có).

```
# Ví dụ output khi đã xóa thành công:
# (không có gì, hoặc danh sách không chứa "lab")
```

---

## 4. Nhìn lại hành trình

| Stage | Đã làm |
|---|---|
| **Stage 0** | Cài đặt nền tảng: Docker, kubectl, kind. |
| **Stage 1** | Tạo cluster `lab` với 1 control-plane + 3 worker. |
| **Stage 2** | Build image, chạy ứng dụng đầu tiên trong Pod. |
| **Stage 3** | Dùng Deployment để quản lý Pod — khai báo trạng thái mong muốn. |
| **Stage 4** | Expose ứng dụng bằng Service (ClusterIP + NodePort) và DNS nội bộ. |
| **Stage 5** | Scale thủ công bằng `kubectl scale`. |
| **Stage 6** | Self-healing: xóa Pod, tắt Node — Kubernetes tự phục hồi. |
| **Stage 7** | HPA: Kubernetes tự động tăng/giảm replica theo CPU thực tế. |

---

## 5. Bước tiếp theo — Giai đoạn 2

Giai đoạn 1 đã cho bạn nền tảng vững: bạn biết cách **chạy**, **expose**, **scale**, và **tự phục hồi** ứng dụng trên Kubernetes.

Giai đoạn 2 sẽ đi sâu hơn vào các chủ đề thực tế trong môi trường production:

- Rolling update & rollback không gây downtime
- Ingress — định tuyến HTTP từ bên ngoài
- ConfigMap & Secret — quản lý cấu hình và dữ liệu nhạy cảm
- Health probes — liveness / readiness / startup
- Storage & StatefulSet — lưu trữ bền và ứng dụng có trạng thái
- Namespaces, Helm/Kustomize, Observability, RBAC, Network Policies

Xem toàn bộ danh sách tại thư mục [`docs/phase-2/`](./phase-2/).

---

> **Chúc mừng — bạn đã hoàn thành Giai đoạn 1!**
