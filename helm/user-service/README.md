# User Service Helm Chart

Helm chart for deploying User Service API with JWT authentication on Kubernetes.

## Prerequisites

- Kubernetes 1.19+
- Helm 3.0+
- Image loaded to cluster: `user-service:v1.0`

## Installation

### Install to kong-api-ns namespace

```bash
helm install user-service ./helm/user-service -n kong-api-ns
```

### Install with custom values

```bash
helm install user-service ./helm/user-service \
  -n kong-api-ns \
  --set replicaCount=3 \
  --set jwtSecret="your-super-secret-key"
```

### Install from values file

```bash
helm install user-service ./helm/user-service \
  -n kong-api-ns \
  -f custom-values.yaml
```

## Uninstallation

```bash
helm uninstall user-service -n kong-api-ns
```

## Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `replicaCount` | Number of replicas | `2` |
| `image.repository` | Image repository | `user-service` |
| `image.tag` | Image tag | `v1.0` |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `service.type` | Service type | `ClusterIP` |
| `service.port` | Service port | `80` |
| `service.targetPort` | Container port | `8001` |
| `resources.limits.cpu` | CPU limit | `500m` |
| `resources.limits.memory` | Memory limit | `512Mi` |
| `resources.requests.cpu` | CPU request | `250m` |
| `resources.requests.memory` | Memory request | `256Mi` |
| `jwtSecret` | JWT secret key | `change-this-secret-key-in-production-use-strong-random-string` |
| `config.dbPath` | SQLite database path | `/app/data/users.db` |

## Verification

```bash
# Check deployment status
kubectl get all -n kong-api-ns -l app.kubernetes.io/name=user-service

# Check pods
kubectl get pods -n kong-api-ns -l app.kubernetes.io/name=user-service

# Check logs
kubectl logs -f deployment/user-service -n kong-api-ns

# Port forward to test
kubectl port-forward svc/user-service 8001:80 -n kong-api-ns

# Test health endpoint
curl http://localhost:8001/health
```

## Upgrading

```bash
helm upgrade user-service ./helm/user-service -n kong-api-ns
```

## Values Override Example

Create `custom-values.yaml`:

```yaml
replicaCount: 3

resources:
  limits:
    cpu: 1000m
    memory: 1Gi
  requests:
    cpu: 500m
    memory: 512Mi

jwtSecret: "my-production-secret-key-change-me"

config:
  logLevel: "DEBUG"
```

Then install:

```bash
helm install user-service ./helm/user-service \
  -n kong-api-ns \
  -f custom-values.yaml
```
