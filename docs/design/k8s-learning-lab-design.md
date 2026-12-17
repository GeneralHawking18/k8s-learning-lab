# Thiết kế: k8s-learning-lab

> Spec cho một repo học Kubernetes từ cơ bản, dành cho người mới hoàn toàn.
> Ngày: 2026-06-16
>
> Ghi chú khi public: các file stub của Giai đoạn 2 (mục 5) đã được bỏ khỏi repo;
> danh sách chủ đề dự kiến nằm trong README.

## 1. Mục tiêu & bối cảnh

**Người học:** Mới hoàn toàn với Kubernetes (biết Docker cơ bản). Muốn học "từ A-Z nhưng vừa đủ".

**Mục tiêu cốt lõi:** Hiểu và *tận mắt thấy* hai khả năng quan trọng nhất của Kubernetes:
1. **Scale** — tăng/giảm số bản chạy của ứng dụng (thủ công và tự động).
2. **Self-healing** — hệ thống tự hồi phục khi một node trong cluster bị sập.

**Triết lý thiết kế:** Lộ trình học **tăng dần theo từng chặng (stage)**. Mỗi stage thêm đúng một khái niệm mới, dựa trên cái vừa làm, và **luôn chạy được + tự kiểm chứng được kết quả**. Chống "phình" phạm vi (YAGNI): chỉ dạy thứ phục vụ trực tiếp 2 mục tiêu trên; phần còn lại để dành Giai đoạn 2 dưới dạng placeholder.

**Cách học: build-along (tự tay xây dần).** Repo KHÔNG ship sẵn các file app/manifest/script. Người học **tự tạo từng file** theo hướng dẫn trong docs của mỗi stage (nội dung đầy đủ nằm trong docs để chép lại), rồi tự chạy lệnh. Nhờ vậy người học thấy rõ "mỗi stage thêm gì" và xây hệ thống bằng chính tay mình. Repo đi kèm một thư mục **`solution/`** chứa đáp án hoàn chỉnh, đã chạy được, để đối chiếu khi bí.

## 2. Quyết định công nghệ (đã chốt)

| Hạng mục | Lựa chọn | Lý do |
|---|---|---|
| Môi trường cluster | **kind** (Kubernetes in Docker) | Miễn phí, chạy multi-node trong Docker, giả lập "node sập" cực dễ (`docker stop`). |
| Ngôn ngữ service | **Python (FastAPI)** | Người học chọn — code đọc dễ như tiếng Anh thường. Người học chỉ *đọc*, không viết. |
| Ngôn ngữ docs | **Tiếng Việt + giữ thuật ngữ Anh** | Dễ tiếp thu, nhưng giữ từ khóa gốc (Pod, Deployment, HPA...) để quen tài liệu chính thức. |
| Số lượng service | **Tối đa 2** | Một service replicate là đủ dạy scale/self-healing; service thứ hai chỉ để dạy service-to-service discovery. |
| Cấu hình cluster | **1 control-plane + 3 worker** | Bắt buộc multi-worker mới demo được reschedule khi 1 node sập. |

## 3. Kiến trúc & app demo

Hai service Python/FastAPI, mỗi cái ~30 dòng, **chú thích tiếng Việt từng dòng**:

- **`web`** — HTTP service:
  - `GET /` → trả về hostname của chính nó (= tên Pod) và kết quả gọi sang `api`.
  - Chạy nhiều replica → khi gọi nhiều lần thấy hostname đổi liên tục = **load balancing**; khi một node sập, các replica còn lại vẫn phục vụ = **self-healing nhìn thấy ngay**.
- **`api`** — service nội bộ:
  - `GET /` → trả JSON nhỏ.
  - `GET /work` → endpoint **ngốn CPU** (vòng lặp tính toán) để đẩy CPU lên, dùng kích hoạt HPA.

Luồng: người dùng → `web` → (qua DNS nội bộ của K8s) → `api`. Đây là cách dạy **service discovery**.

## 4. Lộ trình học (9 stage cốt lõi)

Mỗi stage gồm: 1 file docs (`docs/NN-*.md`) hướng dẫn người học **tự tạo** file của stage đó (nội dung file in trong docs) rồi chạy lệnh. File tham chiếu tương ứng nằm trong `solution/`. Mỗi docs kết thúc bằng mục **"Kết quả mong đợi"** (lệnh cần chạy + output đúng trông thế nào) để người học tự xác nhận.

- **Stage 0 — Nền tảng** (`docs/00-nen-tang.md`)
  Container vs VM; vì sao cần Kubernetes; hướng dẫn cài Docker + kind + kubectl. Không có manifest.

- **Stage 1 — Dựng cluster** (`docs/01-dung-cluster.md` + `cluster/kind-config.yaml`)
  File config kind tạo 1 control-plane + 3 worker. Lệnh `kind create cluster`, `kubectl get nodes`. Giải thích control-plane vs worker.

- **Stage 2 — App đầu tiên** (`docs/02-app-dau-tien.md` + `apps/web`, `apps/api`)
  Đọc code Python, hiểu Dockerfile, `docker build`.
  ⚠️ **Landmine 1 — image cục bộ không tự thấy trong kind:** phải chạy `kind load docker-image <name>` (hoặc dùng local registry). Bỏ bước này → deploy đầu tiên lỗi `ImagePullBackOff`. Docs phải nêu rõ và cung cấp `scripts/load-images.sh`.

- **Stage 3 — Pod & Deployment** (`docs/03-pod-deployment.md` + `k8s/03-deployment.yaml`)
  Khái niệm Pod, Deployment, ReplicaSet (ngầm). Deploy lên cluster. Các lệnh kubectl cốt lõi: `get`, `describe`, `logs`, `delete`.

- **Stage 4 — Service & networking** (`docs/04-service.md` + `k8s/04-service.yaml`)
  Service là gì, vì sao Pod cần Service. `web` gọi `api` qua DNS nội bộ (service discovery). Các loại Service (ClusterIP, NodePort) ở mức cần biết.

- **Stage 5 — Scale thủ công** (`docs/05-scale-thu-cong.md`)
  `kubectl scale deployment ... --replicas=N`. Gọi `web` nhiều lần → thấy hostname đổi = đang cân tải. Quan sát Pod tăng/giảm.

- **Stage 6 — Self-healing khi NODE SẬP** (`docs/06-self-healing.md` + `k8s/06-spread.yaml` + `scripts/kill-node.sh`)
  `docker stop` một worker để giả lập node sập.
  ⚠️ **Landmine 2 — failover KHÔNG tức thì:** mặc định ~5 phút (cơ chế taint-based eviction, `tolerationSeconds` mặc định ~300s) Pod trên node chết mới bị evict & tạo lại nơi khác. Docs **phải set kỳ vọng này** và giải thích cơ chế, nếu không người học tưởng "K8s hỏng".
  ⚠️ **Landmine 4 — cần multi-worker:** cluster ở Stage 1 đã có 3 worker nên reschedule sang node khác mới khả thi.
  **Giải pháp để thấy "vẫn sống" NGAY:** dùng `topologySpreadConstraints` để trải replica đều trên các node → node chết vẫn còn replica ở node khác phục vụ traffic tức thì (đặc biệt quan trọng vì Python boot chậm, không thể trông chờ Pod mới lên nhanh).
  *Lưu ý xác minh khi viết:* tên/giá trị mặc định của knob eviction thay đổi giữa các bản K8s — kiểm tra lại theo phiên bản kind/k8s thực tế, không hard-code con số không kiểm chứng được.

- **Stage 7 — Tự động scale (HPA)** (`docs/07-hpa.md` + `k8s/07-hpa.yaml` + `scripts/load-gen.sh`)
  HorizontalPodAutoscaler tự tăng/giảm replica theo CPU.
  ⚠️ **Landmine 3 — kind KHÔNG có metrics-server sẵn:** docs phải hướng dẫn cài metrics-server **và** patch `--kubelet-insecure-tls` (kind cần patch này mới chạy). Thiếu → `kubectl get hpa` hiện target `<unknown>` mãi mãi, demo tắc.
  **Bắt buộc:** manifest Deployment phải khai báo **CPU `resources.requests`** — HPA không hoạt động nếu thiếu. (Đây là lý do resource requests xuất hiện ở Stage 7 dù không tách thành bài riêng.)
  **Load generator:** dùng `scripts/load-gen.sh` (busybox `wget`-loop bắn vào `/work`) để đẩy CPU → xem Pod tự nhân lên rồi tự co lại.
  *Lưu ý xác minh khi viết:* kiểm tra lại cách patch metrics-server theo tài liệu kind hiện hành.

- **Stage 8 — Dọn dẹp & tổng kết** (`docs/08-tong-ket.md`)
  `kind delete cluster`. Bản đồ khái niệm đã học. Trỏ sang Giai đoạn 2.

## 5. Giai đoạn 2 — Placeholder (viết stub, bổ sung sau)

Tạo thư mục `docs/phase-2/` với các file stub. Mỗi stub gồm: tiêu đề, một dòng mô tả sẽ học gì, và ghi chú "🚧 Sẽ viết sau". KHÔNG triển khai nội dung lần này.

- `docs/phase-2/01-rolling-update-rollback.md` — cập nhật phiên bản không downtime & quay lui.
- `docs/phase-2/02-ingress.md` — truy cập ứng dụng từ bên ngoài, định tuyến theo path/host.
- `docs/phase-2/03-configmap-secret.md` — quản lý cấu hình & bí mật.
- `docs/phase-2/04-health-probes.md` — liveness/readiness/startup probe.
- `docs/phase-2/05-storage-statefulset.md` — lưu trữ bền (PV/PVC) & ứng dụng có state (database).
- `docs/phase-2/06-namespaces.md` — phân vùng tài nguyên.
- `docs/phase-2/07-helm-kustomize.md` — đóng gói & quản lý manifest.
- `docs/phase-2/08-observability.md` — Prometheus/Grafana, log, metric.
- `docs/phase-2/09-rbac-bao-mat.md` — phân quyền & bảo mật.
- `docs/phase-2/10-network-policies.md` — kiểm soát traffic giữa các Pod.

## 6. Cấu trúc repo (build-along)

Repo **ship ra** chỉ gồm `README.md`, `docs/`, và `solution/`. Các thư mục `apps/`, `cluster/`, `k8s/`, `scripts/` ở **gốc do người học tự tạo** khi đi qua từng stage (được `.gitignore` để không lẫn với đáp án). `solution/` là bản sao hoàn chỉnh, đã chạy được, dùng để đối chiếu.

```
k8s-learning-lab/                 # = repo ship cho người học
├── README.md                     # mục lục lộ trình + yêu cầu cài đặt + cách dùng solution/
├── .gitignore                    # bỏ qua apps/ cluster/ k8s/ scripts/ ở gốc (file người học tự tạo)
├── docs/
│   ├── 00-nen-tang.md            # mỗi stage: hướng dẫn TỰ TẠO file (nội dung in trong docs) + chạy
│   ├── 01-dung-cluster.md
│   ├── 02-app-dau-tien.md
│   ├── 03-pod-deployment.md
│   ├── 04-service.md
│   ├── 05-scale-thu-cong.md
│   ├── 06-self-healing.md
│   ├── 07-hpa.md
│   ├── 08-tong-ket.md
│   └── phase-2/                  # các stub Giai đoạn 2 (xem mục 5)
└── solution/                     # ĐÁP ÁN đầy đủ, đã verify chạy được (đối chiếu khi bí)
    ├── apps/
    │   ├── web/                  # main.py (FastAPI, chú thích VN), Dockerfile, requirements.txt
    │   └── api/                  # main.py (FastAPI, chú thích VN), Dockerfile, requirements.txt
    ├── cluster/
    │   └── kind-config.yaml      # cluster 1 control-plane + 3 worker
    ├── k8s/
    │   ├── 03-deployment.yaml
    │   ├── 04-service.yaml
    │   ├── 06-spread.yaml        # topologySpreadConstraints
    │   └── 07-hpa.yaml           # HPA + resources.requests
    └── scripts/
        ├── load-images.sh        # kind load docker-image cho cả 2 service
        ├── kill-node.sh          # docker stop một worker (giả lập node sập)
        └── load-gen.sh           # busybox wget-loop bắn /work để kích HPA
```

**Quy ước build-along trong mỗi docs stage:** (a) "Bạn sẽ tạo file gì" + nội dung đầy đủ để chép; (b) lệnh tạo thư mục/chạy; (c) "Kết quả mong đợi"; (d) "Bí thì xem `solution/<đường-dẫn>`". Nội dung in trong docs **phải khớp y hệt** file tương ứng trong `solution/` (rủi ro lệch nội dung — plan phải có bước kiểm tra khớp).

## 7. Cách kiểm chứng (tự xác nhận)

Repo không có test tự động (đây là tài liệu học, không phải sản phẩm). Thay vào đó, **mỗi stage docs có mục "Kết quả mong đợi"** liệt kê:
- Lệnh `kubectl`/`docker` cần chạy.
- Output đúng trông như thế nào (vd: `kubectl get nodes` hiện 4 node `Ready`; `kubectl get hpa` hiện target CPU dạng `15%/50%` chứ không phải `<unknown>`; gọi `web` nhiều lần ra nhiều hostname khác nhau).

Khi **xây dựng repo** (lúc triển khai plan): mọi bước chạy lệnh thực thi trên thư mục `solution/` để chứng minh đáp án đúng; nội dung file trong docs được kiểm tra khớp với `solution/`.

Tiêu chí "hoàn thành" tổng thể (với người học): tự tay tạo file qua hết Stage 0→8 trên máy mình và quan sát được (a) Pod tự nhân lên khi tải cao, (b) ứng dụng vẫn phục vụ khi một node bị `docker stop`.

## 8. Ngoài phạm vi (Out of scope)

- Triển khai nội dung Giai đoạn 2 (chỉ tạo stub).
- Cloud (GKE/EKS/AKS), CI/CD, Helm chart thật, monitoring stack.
- Bảo mật production, RBAC chi tiết, network policy.
- Test tự động cho app.
