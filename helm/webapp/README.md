# Helm chart `u3dk7xHW` (directory `helm/webapp`)

Deploys the whole two-tier application into one namespace (release name `webapp`, namespace `u3dk7x`).

| Template | Resource |
|---|---|
| `python-deployment.yaml` | Deployment `python-backend` (APP_MODE=server, probes on `/health`, requests/limits) |
| `python-service.yaml` | ClusterIP Service `python-backend` (`python.service.port` → 5000) |
| `python-hpa.yaml` | HPA `python-hpa` (autoscaling/v2, CPU utilisation) – `hpa.enabled` |
| `nginx-configmap.yaml` | ConfigMap `nginx-config` (`files/nginx.conf`, `files/index.html`) |
| `nginx-deployment.yaml` | Deployment `nginx-frontend` (official nginx image, ConfigMap mounted) |
| `nginx-service.yaml` | NodePort Service `nginx-frontend` |
| `load-generator-configmap.yaml` | ConfigMap `load-generator-config` |
| `load-generator-deployment.yaml` | Deployment `python-load-generator` (same image, APP_MODE=load-generator, `envFrom`) |

`files/` is a copy of the top-level `nginx/` directory; `deploy.sh` refreshes it before every install/upgrade
(Helm can only read files inside the chart).

Both Deployments that read a ConfigMap carry a `checksum/config` annotation, so `helm upgrade` with a changed
ConfigMap automatically rolls their Pods (env vars from `envFrom` are only read at container start).

## Values

| Key | Default | Meaning |
|---|---|---|
| `python.image.repository` / `.tag` | `python-homework` / `"1.0"` | backend + load-generator image |
| `python.replicas` | `2` | initial backend replicas (the HPA takes over) |
| `python.service.name` / `.port` | `python-backend` / `8417` | backend Service (RandomPort-1) |
| `python.resources` | 100m/500m CPU, 128Mi/256Mi | requests / limits |
| `hpa.enabled` | `true` | create the HPA |
| `hpa.minReplicas` / `maxReplicas` | `2` / `5` | |
| `hpa.targetCPUUtilizationPercentage` | `50` | % of the CPU *request* |
| `nginx.replicas` | `1` | |
| `nginx.service.type` / `.port` / `.nodePort` | `NodePort` / `80` / `31417` | RandomPort-2 |
| `nginx.resources` | 50m/250m CPU, 64Mi/128Mi | |
| `loadGenerator.replicas` | `1` | |
| `loadGenerator.resources` | 50m/200m CPU, 64Mi/128Mi | |
| `loadGenerator.config.backendUrl` | `""` | empty → `http://<python.service.name>:<port>` |
| `loadGenerator.config.requestInterval` | `1` | seconds between batches |
| `loadGenerator.config.computeDuration` | `5` | seconds of CPU work per request |
| `loadGenerator.config.concurrentRequests` | `3` | parallel requests per batch |

## Usage

```bash
helm lint ./helm/webapp
helm template webapp ./helm/webapp --namespace u3dk7x
./deploy.sh                                   # install or upgrade (helm upgrade --install … --create-namespace)
./deploy.sh --set loadGenerator.config.concurrentRequests=10   # one-off override
helm uninstall webapp -n u3dk7x
```
