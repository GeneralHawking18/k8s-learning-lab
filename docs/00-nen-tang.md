# Stage 0 — Nền tảng: Container, Kubernetes và cài công cụ

Trước khi bắt tay dựng cluster, hãy dành 10 phút đọc phần này. Bạn sẽ hiểu *tại sao*
chúng ta lại cần Kubernetes và những từ khoá nào sẽ xuất hiện xuyên suốt lab.

---

## Container vs VM — điều gì khác biệt?

Một **VM (Virtual Machine)** mang theo cả một hệ điều hành đầy đủ — kernel, driver,
system library — bên trong mỗi máy ảo. Khởi động một VM thường mất vài mươi giây đến
vài phút, và mỗi VM tiêu tốn hàng trăm MB đến vài GB RAM chỉ cho phần "hạ tầng ảo"
đó, chưa tính ứng dụng chạy bên trong.

Một **container** thì khác: nó *chia sẻ kernel* của máy host thay vì mang theo kernel
riêng. Container chỉ đóng gói đúng những thư viện và file mà ứng dụng cần. Kết quả là
container khởi động trong vài mili-giây, nhẹ hơn nhiều lần so với VM, và nhiều container
có thể cùng chạy trên một máy mà không giẫm chân nhau nhờ cơ chế cách ly (namespace +
cgroups) của Linux kernel.

> **Tóm tắt:** VM = máy ảo độc lập, nặng, chậm khởi động. Container = tiến trình cách
> ly, nhẹ, nhanh, chia sẻ kernel với host.

---

## Vì sao cần Kubernetes?

Khi bạn chỉ có **một container**, Docker là quá đủ:

```bash
docker run -p 8080:8080 my-app
```

Nhưng thực tế sản xuất phức tạp hơn nhiều:

- Ứng dụng gồm **nhiều service** (ví dụ: web frontend + API backend + database).
- Mỗi service cần **nhiều bản sao (replica)** để chịu tải.
- Khi một container **bị crash**, bạn muốn nó **tự khởi động lại** mà không cần ai
  canh.
- Khi lưu lượng tăng đột biến, bạn muốn **tự động thêm bản sao**; khi giảm, tự bớt
  lại để tiết kiệm tài nguyên.
- Bạn muốn **rải container lên nhiều máy vật lý (node)** để không có điểm sập duy nhất.

Quản lý tất cả những việc này bằng tay — gõ lệnh Docker từng cái một — là không thể.
Bạn cần một **"người điều phối" (orchestrator)** đủ thông minh để:

1. Biết mình có bao nhiêu máy và máy nào còn tài nguyên trống.
2. Tự đặt container lên đúng máy.
3. Theo dõi sức khoẻ của từng container và tự khởi động lại nếu nó chết.
4. Mở rộng hay thu nhỏ số lượng bản sao theo tải thực tế.
5. Cập nhật phiên bản mới mà không gây downtime (rolling update).

**Kubernetes (K8s)** là orchestrator phổ biến nhất thế giới hiện nay, ra đời từ kinh
nghiệm vận hành hàng tỉ container của Google. Trong lab này bạn sẽ tự tay trải nghiệm
tất cả những khả năng trên.

---

## Từ vựng sẽ gặp

| Thuật ngữ | Ý nghĩa ngắn gọn |
|---|---|
| **Cluster** | Tập hợp các máy (thật hoặc ảo) mà Kubernetes quản lý như một thể thống nhất. |
| **Node** | Một máy trong cluster. Có hai loại: **control-plane** (bộ não — lên lịch, ra quyết định) và **worker** (cơ bắp — nơi thực sự chạy ứng dụng). |
| **Pod** | Đơn vị nhỏ nhất K8s quản lý. Thường chứa 1 container; đôi khi vài container cần chia sẻ tài nguyên được nhóm vào chung 1 Pod. |
| **Deployment** | Bản mô tả "tôi muốn luôn có N bản sao của Pod X". K8s đọc Deployment và tự đảm bảo con số đó luôn đúng. |
| **Service** | Địa chỉ mạng ổn định để truy cập một nhóm Pod. Pod có thể chết/sinh mới liên tục nhưng Service vẫn trỏ đúng vào chúng. |

---

## Cài công cụ

Xem mục **"Cần cài trước"** trong [README](../README.md) để biết link tải và hướng dẫn
cài đặt Docker Desktop, kind, và kubectl.

Sau khi cài xong, mở terminal và chạy ba lệnh sau để kiểm tra:

```bash
docker version
kind version
kubectl version --client
```

---

## Lưu ý về cách học

Từ Stage 1 trở đi, bạn sẽ **tự tạo file** ở thư mục gốc của repo (không phải trong
`solution/`). Mỗi doc sẽ cho bạn biết chính xác tên file, đường dẫn, và nội dung cần
viết. Gõ hoặc chép tay — đừng vội copy-paste nguyên khối mà không đọc. Nếu bí hoặc
muốn đối chiếu, **xem đáp án trong `solution/`** — nhưng hãy cố tự làm trước nhé.

---

## Kết quả mong đợi

Sau khi chạy ba lệnh kiểm tra ở trên, bạn thấy output tương tự như sau (số phiên bản
có thể khác nhau):

```
# docker version
Client:
 Version:           27.x.x
 ...

# kind version
kind v0.x.x go1.x linux/amd64

# kubectl version --client
Client Version: v1.x.x
Kustomize Version: vx.x.x
```

**Cả ba lệnh đều chạy không lỗi** — không có thông báo "command not found" hay
"Cannot connect" — là bạn đã sẵn sàng cho Stage 1.
