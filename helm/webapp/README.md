# u3dk7xHW

```bash
./deploy.sh
```

| Érték | Kezdőérték |
|---|---|
| `python.image.repository` | `python-homework` |
| `python.image.tag` | `1.0` |
| `python.replicas` | 2 |
| `python.resources` | request 100m / 128Mi, limit 500m / 256Mi |
| `hpa.minReplicas` | 2 |
| `hpa.maxReplicas` | 5 |
| `hpa.targetCPUUtilizationPercentage` | 50 |
| `nginx.image.repository` | `nginx` |
| `nginx.image.tag` | `latest` |
| `nginx.replicas` | 1 |
| `nginx.service.nodePort` | 31417 |
| `nginx.resources` | request 50m / 64Mi, limit 250m / 128Mi |
| `loadGenerator.replicas` | 1 |
| `loadGenerator.resources` | request 50m / 64Mi, limit 200m / 128Mi |
| `loadGenerator.config.requestInterval` | 1 |
| `loadGenerator.config.computeDuration` | 5 |
| `loadGenerator.config.concurrentRequests` | 3 |
