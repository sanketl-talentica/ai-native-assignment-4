# Terraform Infrastructure for Kong API Platform

This Terraform configuration provisions a local Kind (Kubernetes in Docker) cluster with base infrastructure for the API platform.

## What Gets Created

### Kind Cluster
- 1 Control plane node
- 2 Worker nodes
- Port mappings for Kong Gateway (8000, 8443)

### Kubernetes Resources
- Namespace: `api-platform`
- Resource quotas
- Network policies (namespace isolation, DNS access)
- Service account with RBAC
- Role and role binding

## Prerequisites

- Docker running
- Kind CLI installed
- kubectl installed
- Terraform installed

## Usage

### Initialize Terraform
```bash
terraform init
```

### Validate Configuration
```bash
terraform validate
```

### Plan Infrastructure
```bash
terraform plan
```

### Apply Configuration
```bash
terraform apply
```

### Verify Cluster
```bash
# Check cluster info
kubectl cluster-info --context kind-kong-api-platform

# Check nodes
kubectl get nodes

# Check namespace
kubectl get ns api-platform

# Check resources in namespace
kubectl get all -n api-platform
```

### Destroy Infrastructure
```bash
terraform destroy
```

## Outputs

After applying, Terraform will output:
- Cluster name
- Cluster endpoint
- Namespace name
- Kong proxy URLs
- Kubectl context name

## Variables

You can customize the deployment by modifying `terraform.tfvars`:

- `cluster_name`: Name of the Kind cluster (default: kong-api-platform)
- `worker_count`: Number of worker nodes (default: 2)
- `kong_http_port`: Host port for Kong HTTP (default: 8000)
- `kong_https_port`: Host port for Kong HTTPS (default: 8443)
- `namespace`: Kubernetes namespace (default: api-platform)

## Network Policies

The configuration includes network policies for:
- Allow traffic within the same namespace
- Allow DNS queries to kube-system
- Deny all other traffic by default

## Resource Quotas

Namespace resource limits:
- CPU requests: 4 cores
- Memory requests: 8Gi
- CPU limits: 8 cores
- Memory limits: 16Gi
- Max pods: 20
