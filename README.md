# k8s-learning-lab

**English** · [Tiếng Việt](README.vi.md)

A beginner Kubernetes lab that runs on a laptop with [kind](https://kind.sigs.k8s.io/).
It was made as a personal learning exercise. It is a build-along lab, not a
reference: you create each file by following the stage docs, bring up a
4-node cluster, deploy a two-service app, and watch Kubernetes scale it and
recover when a node goes down.

**The stage guides in `docs/` are written in Vietnamese** (Kubernetes terms
are kept in English). Code comments are in Vietnamese too.

## What you build

- A kind cluster with 1 control-plane node and 3 workers
  (`solution/cluster/kind-config.yaml`).
- Two small FastAPI services, about 30 lines each:
  - `web` returns its Pod name and calls `api` through the Service DNS name
    `http://api`.
  - `api` has a `/work` endpoint that burns CPU, used to trigger autoscaling.
- Deployments, Services (NodePort mapped to `localhost:8080`), Pod spreading
  across nodes, and a HorizontalPodAutoscaler.

## Stages

| Stage | Topic |
|---|---|
| 0 | [Background: containers, why Kubernetes, installing the tools](docs/00-nen-tang.md) |
| 1 | [Create the cluster with kind](docs/01-dung-cluster.md) |
| 2 | [First app: build the images and load them into kind](docs/02-app-dau-tien.md) |
| 3 | [Pods and Deployments](docs/03-pod-deployment.md) |
| 4 | [Services and networking](docs/04-service.md) |
| 5 | [Manual scaling](docs/05-scale-thu-cong.md) |
| 6 | [Self-healing when a node goes down](docs/06-self-healing.md) |
| 7 | [Autoscaling with HPA](docs/07-hpa.md) |
| 8 | [Clean-up and summary](docs/08-tong-ket.md) |

Each stage says which file to create, what to put in it, which command to run,
and what the correct output looks like. A complete, working copy of every file
is in `solution/`; use it to compare when you get stuck. All commands assume
you are at the repo root, not inside `solution/`.

**Part 2 is not written yet.** Planned topics: rolling updates and rollback,
Ingress, ConfigMaps and Secrets, health probes, storage and StatefulSets,
namespaces, Helm/Kustomize, observability, RBAC, network policies.

## Prerequisites

- Docker Desktop (running)
- [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)

Check with `docker version`, `kind version` and `kubectl version --client`.

## Common problems

- **Pods stuck in `ImagePullBackOff`:** local images are not visible inside
  kind nodes. Run `./scripts/load-images.sh` (Stage 2).
- **`kubectl get hpa` shows `<unknown>`:** metrics-server is missing, or was
  not patched with `--kubelet-insecure-tls` for kind (Stage 7).
- **Pods on a stopped node are not moved right away:** expected. Kubernetes
  waits about 5 minutes before evicting them; the app keeps serving from
  replicas on other nodes (Stage 6).
- **Start over:** `kind delete cluster --name lab`, then repeat from Stage 1.

## Layout

```
docs/          stage guides (Vietnamese)
docs/design/   the original design notes for this lab (Vietnamese)
solution/      reference answer: apps/, cluster/, k8s/, scripts/
```

The folders you create while following the docs (`apps/`, `cluster/`, `k8s/`,
`scripts/` at the repo root) are gitignored.

## License

MIT, see [`LICENSE`](LICENSE).
