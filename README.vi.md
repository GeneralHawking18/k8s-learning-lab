# k8s-learning-lab

[English](README.md) · **Tiếng Việt**

Học Kubernetes từ con số 0 bằng cách **tự tay xây dần** (build-along). Bạn sẽ tự tạo
từng file theo hướng dẫn, dựng một cluster trên máy mình, chạy một app nhỏ gồm 2
service, rồi tận mắt thấy Kubernetes **tự scale** và **tự hồi phục khi một máy (node)
bị sập**.

> Bạn KHÔNG cần biết Python. Code chỉ ~30 dòng, có chú thích tiếng Việt.
> Trọng tâm là Kubernetes (YAML + lệnh kubectl).

## Cách học
Mỗi stage trong `docs/` sẽ chỉ bạn **tạo file gì, nội dung ra sao, chạy lệnh nào**, và
**kết quả đúng trông thế nào**. Bạn gõ/chép bằng tay → nhớ lâu hơn.
**Bí thì xem đáp án trong `solution/`** (bản hoàn chỉnh đã chạy được). Cố tự làm trước
khi mở solution nhé.

## Cần cài trước
- **Docker Desktop** (đang chạy) — https://docs.docker.com/get-docker/
- **kind** — https://kind.sigs.k8s.io/docs/user/quick-start/#installation
- **kubectl** — https://kubernetes.io/docs/tasks/tools/

Kiểm tra: `docker version`, `kind version`, `kubectl version --client`

## Lộ trình (làm tuần tự)

0. [Nền tảng: container, vì sao cần K8s, cài công cụ](docs/00-nen-tang.md)
1. [Dựng cluster với kind](docs/01-dung-cluster.md)
2. [App đầu tiên: build & nạp image](docs/02-app-dau-tien.md)
3. [Pod & Deployment](docs/03-pod-deployment.md)
4. [Service & networking](docs/04-service.md)
5. [Scale thủ công](docs/05-scale-thu-cong.md)
6. [Self-healing khi node sập](docs/06-self-healing.md)
7. [Tự động scale với HPA](docs/07-hpa.md)
8. [Dọn dẹp & tổng kết](docs/08-tong-ket.md)

## Lưu ý nhanh (đọc khi gặp lỗi)
- **Pod kẹt `ImagePullBackOff`?** Bạn quên `./scripts/load-images.sh` (image cục bộ không tự vào kind).
- **`kubectl get hpa` hiện `<unknown>`?** metrics-server chưa cài hoặc chưa patch `--kubelet-insecure-tls` (xem Stage 7).
- **Kill node mà Pod cũ không chuyển ngay?** Bình thường — K8s đợi ~5 phút mới evict. App vẫn sống nhờ replica ở node khác (xem Stage 6).
- **So với đáp án:** mọi file bạn tạo đều có bản mẫu trong `solution/`.
- **Reset tất cả:** `kind delete cluster --name lab` rồi làm lại từ Stage 1.

## Giai đoạn 2 (chưa viết)
Dự kiến: rolling update & rollback, Ingress, ConfigMap & Secret, health probes,
storage & StatefulSet, namespaces, Helm/Kustomize, observability, RBAC,
network policies.

## Giấy phép
MIT, xem [`LICENSE`](LICENSE).
