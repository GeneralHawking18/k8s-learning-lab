#!/usr/bin/env bash
# Build 2 image rồi NẠP vào cluster kind.
# ⚠️ Bắt buộc: image build trên máy bạn KHÔNG tự xuất hiện trong các node kind.
# Phải "kind load" thì node mới thấy, nếu không deploy sẽ lỗi ImagePullBackOff.
set -euo pipefail

CLUSTER="${CLUSTER:-lab}"

echo "==> Build api:v1"
docker build -t api:v1 apps/api

echo "==> Build web:v1"
docker build -t web:v1 apps/web

echo "==> Nạp image vào cluster kind '$CLUSTER'"
kind load docker-image api:v1 --name "$CLUSTER"
kind load docker-image web:v1 --name "$CLUSTER"

echo "==> Xong. Hai image api:v1 và web:v1 đã có trong cluster."
