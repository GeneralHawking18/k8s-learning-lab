#!/usr/bin/env bash
# Tạo tải: chạy 1 Pod busybox trong cluster, liên tục gọi http://api/work
# để đẩy CPU của api lên -> HPA sẽ tự scale api lên.
# Dừng tải: Ctrl-C (Pod tự xóa nhờ --rm).
set -euo pipefail
echo "==> Bắn tải vào http://api/work ... (Ctrl-C để dừng)"
kubectl run load-gen --rm -it --restart=Never --image=busybox:1.36 -- \
  /bin/sh -c "while true; do wget -q -O- http://api/work >/dev/null; done"
