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
