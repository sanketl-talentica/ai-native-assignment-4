# Kong API Platform on Kubernetes

A production-ready, secure API platform built with Kong Gateway on Kubernetes, featuring JWT authentication, rate limiting, custom Lua plugins, and DDoS protection with CrowdSec.

## 🎯 Project Overview

This project implements a complete API gateway solution that:
- Exposes a FastAPI microservice through Kong Gateway
- Provides JWT-based authentication and authorization
- Implements IP-based rate limiting (100 req/min per pod)
- Includes custom Kong Lua plugins for enhanced security
- Protects against DDoS attacks using CrowdSec
- Runs on local Kubernetes (Kind cluster)
- Uses Infrastructure as Code (Terraform + Helm)

## 📋 Table of Contents

- [Architecture](#architecture)
- [Technology Stack](#technology-stack)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Detailed Setup](#detailed-setup)
- [API Endpoints](#api-endpoints)
- [Testing](#testing)
- [Security Features](#security-features)
- [Troubleshooting](#troubleshooting)
- [Cleanup](#cleanup)
- [Documentation](#documentation)

## 🏗️ Architecture

```
┌─────────────┐
│   Client    │
└──────┬──────┘
       │
       ▼
┌─────────────────────────────────────────┐
│         Kong Gateway (2 pods)           │
│  ┌────────────────────────────────────┐ │
│  │  Plugins:                          │ │
│  │  • JWT Authentication              │ │
│  │  • Rate Limiting (100/min)         │ │
│  │  • IP Restriction                  │ │
│  │  • CORS                            │ │
│  │  • Custom Security (Lua)           │ │
│  │  • CrowdSec Bouncer (Lua)          │ │
│  └────────────────────────────────────┘ │
└──────┬──────────────────────────────────┘
       │
       ▼
┌─────────────────────┐    ┌──────────────┐
│  User Service       │◄───│  CrowdSec    │
│  (FastAPI)          │    │  LAPI        │
│  • 2 replicas       │    │  (DDoS)      │
│  • SQLite DB        │    └──────────────┘
│  • JWT validation   │
└─────────────────────┘
```

### Component Interactions

1. **Client → Kong**: All requests go through Kong Gateway
2. **Kong → CrowdSec**: IP addresses checked against ban list
3. **Kong → User Service**: Validated requests forwarded to microservice
4. **User Service → SQLite**: User data stored in local database

## 🛠️ Technology Stack

| Component | Technology | Version | Purpose |
|-----------|-----------|---------|---------|
| **Kubernetes** | Kind | Latest | Local K8s cluster |
| **IaC** | Terraform | 1.x | Cluster provisioning |
| **Deployment** | Helm | 3.x | Application deployment |
| **API Gateway** | Kong OSS | 3.5.0 | Gateway & routing |
| **Microservice** | FastAPI | Latest | REST API service |
| **Database** | SQLite | 3.x | User data storage |
| **DDoS Protection** | CrowdSec | Latest | IP-based blocking |
| **Custom Logic** | Lua | 5.1 | Kong plugins |
| **Testing** | Bash + Postman | - | Automated testing |

## 📦 Prerequisites

### Required Software

```bash
# Docker (for Kind)
docker --version  # >= 20.10

# Kind CLI
kind --version  # >= 0.20.0

# kubectl
kubectl version --client  # >= 1.28

# Helm
helm version  # >= 3.12

# Terraform
terraform --version  # >= 1.5

# Python (for local testing)
python3 --version  # >= 3.9

# curl (for testing)
curl --version
```

### Installation Commands

```bash
# Install Docker (Ubuntu/Debian)
sudo apt-get update
sudo apt-get install docker.io
sudo usermod -aG docker $USER

# Install Kind
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x ./kind
sudo mv ./kind /usr/local/bin/kind

# Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/

# Install Helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# Install Terraform
wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip
unzip terraform_1.6.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/
```

## 🚀 Quick Start

### 1. Clone and Setup

```bash
git clone <repository-url>
cd ai-native-assignment-4
```

### 2. Provision Kubernetes Cluster

```bash
cd terraform/
terraform init
terraform apply -auto-approve
cd ..
```

**Expected Output**: Kind cluster with 3 nodes (1 control-plane, 2 workers)

### 3. Build and Load Microservice Image

```bash
# Build Docker image
docker build -t user-service:v1.0 ./microservice

# Load image to Kind cluster nodes
kind load docker-image user-service:v1.0 --name kong-api-platform-cluster
```

### 4. Deploy User Service

```bash
helm install user-service ./helm/user-service -n kong-api-ns
```

### 5. Deploy Kong Gateway

```bash
# Add Kong Helm repository
helm repo add kong https://charts.konghq.com
helm repo update

# Deploy Kong configuration
helm install kong-config ./helm/kong -n kong-api-ns

# Deploy Kong Gateway
helm install kong kong/kong -f helm/kong-values.yaml -n kong-api-ns
```

### 6. Deploy CrowdSec (DDoS Protection)

```bash
# Add CrowdSec Helm repository
helm repo add crowdsec https://crowdsecurity.github.io/helm-charts
helm repo update

# Deploy CrowdSec
helm install crowdsec crowdsec/crowdsec -f helm/crowdsec-values.yaml -n kong-api-ns
```

### 7. Verify Deployment

```bash
# Check all pods are running
kubectl get pods -n kong-api-ns

# Expected output:
# NAME                             READY   STATUS    RESTARTS   AGE
# crowdsec-lapi-xxx                1/1     Running   0          1m
# kong-kong-xxx                    1/1     Running   0          2m
# kong-kong-xxx                    1/1     Running   0          2m
# user-service-xxx                 1/1     Running   0          3m
# user-service-xxx                 1/1     Running   0          3m
```

### 8. Test the API

```bash
# Health check (public endpoint)
curl http://localhost:8000/health

# Login to get JWT token
curl -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}'

# Access protected endpoint (replace <TOKEN> with actual JWT)
curl http://localhost:8000/users \
  -H "Authorization: Bearer <TOKEN>"
```

## 📚 Detailed Setup

### Step 1: Terraform Infrastructure

The Terraform configuration creates:
- Kind cluster with 3 nodes
- Kubernetes namespace: `kong-api-ns`
- Network policies
- Resource quotas
- RBAC roles and bindings

```bash
cd terraform/
terraform init
terraform plan
terraform apply -auto-approve
```

**Verify**:
```bash
kubectl cluster-info --context kind-kong-api-platform-cluster
kubectl get nodes
kubectl get ns kong-api-ns
```

### Step 2: Microservice Deployment

The FastAPI microservice includes:
- SQLite database (auto-initialized)
- 3 pre-seeded users (admin, user1, user2)
- JWT token generation and validation
- Password hashing with bcrypt

**Build and Load**:
```bash
docker build -t user-service:v1.0 ./microservice
kind load docker-image user-service:v1.0 --name kong-api-platform-cluster
```

**Deploy with Helm**:
```bash
helm install user-service ./helm/user-service -n kong-api-ns
```

**Verify**:
```bash
kubectl get pods -n kong-api-ns -l app=user-service
kubectl logs -f deployment/user-service -n kong-api-ns
```

### Step 3: Kong Gateway Configuration

Kong is deployed in **DB-less mode** with declarative configuration:

**Features**:
- JWT authentication on protected routes
- Rate limiting: 100 requests/minute per IP per pod
- IP whitelisting (configurable CIDR ranges)
- CORS support
- Custom Lua plugins
- CrowdSec integration

**Deploy**:
```bash
helm repo add kong https://charts.konghq.com
helm install kong-config ./helm/kong -n kong-api-ns
helm install kong kong/kong -f helm/kong-values.yaml -n kong-api-ns
```

**Verify**:
```bash
kubectl get pods -n kong-api-ns -l app.kubernetes.io/name=kong
curl http://localhost:8000/health
```

### Step 4: CrowdSec DDoS Protection

CrowdSec provides IP-based threat detection and blocking:

**Components**:
- CrowdSec LAPI (Local API)
- Custom Kong Bouncer Plugin (Lua)

**Deploy**:
```bash
helm repo add crowdsec https://crowdsecurity.github.io/helm-charts
helm install crowdsec crowdsec/crowdsec -f helm/crowdsec-values.yaml -n kong-api-ns
```

**Verify**:
```bash
kubectl get pods -n kong-api-ns -l type=lapi
kubectl exec -it deployment/crowdsec-lapi -n kong-api-ns -- cscli bouncers list
```

## 🔌 API Endpoints

### Public Endpoints (No Authentication)

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/health` | GET | Health check with database status |
| `/verify` | GET | Verify JWT token validity |
| `/login` | POST | Authenticate and get JWT token |
| `/docs` | GET | Swagger UI documentation |
| `/redoc` | GET | ReDoc API documentation |

### Protected Endpoints (JWT Required)

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/users` | GET | List all users (requires JWT) |

### Example Requests

**1. Health Check**
```bash
curl http://localhost:8000/health
```

**Response**:
```json
{
  "status": "healthy",
  "service": "user-service",
  "version": "1.0.0",
  "database": "Connected (3 users)"
}
```

**2. Login**
```bash
curl -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{
    "username": "admin",
    "password": "admin123"
  }'
```

**Response**:
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "token_type": "bearer",
  "username": "admin",
  "email": "admin@example.com"
}
```

**3. Get Users (Protected)**
```bash
curl http://localhost:8000/users \
  -H "Authorization: Bearer <YOUR_JWT_TOKEN>"
```

**Response**:
```json
[
  {
    "id": 1,
    "username": "admin",
    "email": "admin@example.com"
  },
  {
    "id": 2,
    "username": "user1",
    "email": "user1@example.com"
  },
  {
    "id": 3,
    "username": "user2",
    "email": "user2@example.com"
  }
]
```

### Default Users

| Username | Password | Email |
|----------|----------|-------|
| admin | admin123 | admin@example.com |
| user1 | password123 | user1@example.com |
| user2 | password456 | user2@example.com |

## 🧪 Testing

### Automated Test Scripts

```bash
# Run all tests
./tests/test-auth.sh           # Authentication tests (9 tests)
./tests/test-custom-headers.sh # Custom Lua plugin tests (10 tests)
./tests/test-rate-limit.sh     # Rate limiting tests (6 tests)
./tests/test-ddos-crowdsec.sh  # DDoS protection tests (10 tests)
```

### Test Results

**Overall**: ✅ 35/35 tests passed (100% pass rate)

- ✅ Authentication: 9/9 passed
- ✅ Custom Headers: 10/10 passed
- ✅ Rate Limiting: 6/6 passed
- ✅ DDoS Protection: 10/10 passed

See [tests/TEST-RESULTS.md](tests/TEST-RESULTS.md) for detailed results.

### Postman Collection

Import `tests/postman-collection.json` into Postman for interactive testing.

**Collection includes**:
- Health check
- Login (admin, user1, invalid credentials)
- Token verification (valid, invalid)
- Protected endpoint access (with/without JWT)
- Rate limiting tests
- Custom header validation
- CrowdSec protection checks
- CORS preflight requests

### Manual Testing

**Test Rate Limiting**:
```bash
# Send 210 rapid requests (should get some 429 responses)
seq 1 210 | xargs -P 210 -I {} curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8000/health | sort | uniq -c
```

**Test Custom Headers**:
```bash
# Check custom Kong headers
curl -i http://localhost:8000/health | grep X-Kong
```

**Test CrowdSec Blocking**:
```bash
# Ban a test IP
kubectl exec -it deployment/crowdsec-lapi -n kong-api-ns -- cscli decisions add --ip 192.168.99.99 --duration 2m --reason "Test ban"

# Verify ban
kubectl exec -it deployment/crowdsec-lapi -n kong-api-ns -- cscli decisions list
```

## 🔒 Security Features

### 1. JWT Authentication

- **Algorithm**: HS256
- **Token Expiration**: 30 minutes
- **Claims**: sub, email, exp, iat, type, iss
- **Protected Routes**: `/users`
- **Public Routes**: `/health`, `/verify`, `/login`, `/docs`

### 2. Rate Limiting

- **Policy**: Local (per Kong pod)
- **Limit**: 100 requests per minute per IP per pod
- **Effective Limit**: ~200 req/min (with 2 Kong pods)
- **Response**: 429 Too Many Requests when exceeded
- **Headers**: X-RateLimit-Limit-Minute, X-RateLimit-Remaining-Minute

### 3. IP Restriction

- **Default**: Allow all (0.0.0.0/0)
- **Configurable**: Edit `kong/kong.yaml` to restrict IPs
- **Example**: Allow only private networks (10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16)

### 4. Custom Lua Plugin (custom-security)

**Features**:
- **Custom Headers**: X-Kong-Custom-Security, X-Kong-Plugin-Version
- **Request ID**: X-Request-ID (UUID for each request)
- **JWT Validation Logging**: Enhanced logging for JWT tokens
- **Structured Logging**: JSON-like format for easy parsing

### 5. CrowdSec DDoS Protection

**Features**:
- **IP Blocking**: Automatic blocking of malicious IPs
- **Custom Bouncer**: Lua plugin integrates Kong with CrowdSec LAPI
- **Fail-Open**: Allows traffic if LAPI is unreachable
- **Headers**: X-CrowdSec-Action (allowed/ban)

### 6. CORS Support

- **Origins**: * (all origins)
- **Methods**: GET, POST, PUT, DELETE, OPTIONS
- **Headers**: Accept, Authorization, Content-Type
- **Credentials**: Enabled

## 🐛 Troubleshooting

### Issue: Pods not starting

```bash
# Check pod status
kubectl get pods -n kong-api-ns

# Check pod logs
kubectl logs <pod-name> -n kong-api-ns

# Describe pod for events
kubectl describe pod <pod-name> -n kong-api-ns
```

### Issue: Kong returns 503 Service Unavailable

**Cause**: User service not reachable

**Solution**:
```bash
# Check user-service pods
kubectl get pods -n kong-api-ns -l app=user-service

# Check service
kubectl get svc user-service -n kong-api-ns

# Test service directly
kubectl port-forward svc/user-service 8001:80 -n kong-api-ns
curl http://localhost:8001/health
```

### Issue: Image not found in Kind

**Cause**: Docker image not loaded to Kind cluster

**Solution**:
```bash
# Load image to Kind
kind load docker-image user-service:v1.0 --name kong-api-platform-cluster

# Verify image in nodes
docker exec -it kong-api-platform-cluster-control-plane crictl images | grep user-service
```

### Issue: Rate limiting not working

**Cause**: Multiple Kong pods with local policy

**Explanation**: With 2 Kong pods and `local` policy, each pod has its own counter (100 req/min each = ~200 total)

**Solution**: Send more requests or use `redis` policy for centralized rate limiting

### Issue: CrowdSec not blocking IPs

**Cause**: No decisions in CrowdSec database

**Solution**:
```bash
# Manually ban an IP for testing
kubectl exec -it deployment/crowdsec-lapi -n kong-api-ns -- \
  cscli decisions add --ip 192.168.99.99 --duration 5m --reason "Test"

# Check decisions
kubectl exec -it deployment/crowdsec-lapi -n kong-api-ns -- cscli decisions list
```

### Issue: JWT authentication fails

**Cause**: Token expired or invalid secret

**Solution**:
```bash
# Get a fresh token
curl -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}'

# Verify token
curl http://localhost:8000/verify \
  -H "Authorization: Bearer <TOKEN>"
```

### Common Commands

```bash
# Restart Kong pods
kubectl rollout restart deployment kong-kong -n kong-api-ns

# Restart user-service
kubectl rollout restart deployment user-service -n kong-api-ns

# View Kong logs
kubectl logs -f deployment/kong-kong -n kong-api-ns

# View CrowdSec logs
kubectl logs -f deployment/crowdsec-lapi -n kong-api-ns

# Check all resources
kubectl get all -n kong-api-ns
```

## 🧹 Cleanup

### Remove All Deployments

```bash
# Uninstall Helm releases
helm uninstall user-service -n kong-api-ns
helm uninstall kong -n kong-api-ns
helm uninstall kong-config -n kong-api-ns
helm uninstall crowdsec -n kong-api-ns
```

### Destroy Kubernetes Cluster

```bash
# Using Terraform
cd terraform/
terraform destroy -auto-approve

# Or directly with Kind
kind delete cluster --name kong-api-platform-cluster
```

### Clean Docker Images

```bash
# Remove user-service image
docker rmi user-service:v1.0

# Remove unused images
docker image prune -a
```

## 📖 Documentation

### Project Documentation

- [API Documentation](docs/API-DOCUMENTATION.md) - Complete API reference
- [DDoS Protection](docs/DDOS-PROTECTION.md) - CrowdSec implementation details
- [Test Results](tests/TEST-RESULTS.md) - Comprehensive test results
- [Implementation Plan](IMPLEMENTATION-PLAN.md) - Step-by-step implementation guide
- [Technology Choices](Tech-and-tools-choice.md) - Technology stack decisions

### External Documentation

- [Kong Gateway Docs](https://docs.konghq.com/)
- [CrowdSec Docs](https://docs.crowdsec.net/)
- [FastAPI Docs](https://fastapi.tiangolo.com/)
- [Helm Docs](https://helm.sh/docs/)
- [Kind Docs](https://kind.sigs.k8s.io/)

## 🎓 Learning Resources

### Kong Gateway
- [Kong Plugin Development](https://docs.konghq.com/gateway/latest/plugin-development/)
- [Kong DB-less Mode](https://docs.konghq.com/gateway/latest/production/deployment-topologies/db-less-and-declarative-config/)

### Kubernetes
- [Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/)
- [Helm Charts](https://helm.sh/docs/topics/charts/)

### Security
- [JWT Best Practices](https://tools.ietf.org/html/rfc8725)
- [API Security](https://owasp.org/www-project-api-security/)

## 🤝 Contributing

This is an educational project. Feel free to:
- Report issues
- Suggest improvements
- Submit pull requests
- Share feedback

## 📝 License

This project is for educational purposes.

## 👤 Author

Created as part of AI-Native DevOps Assignment 4

## 🙏 Acknowledgments

- Kong Gateway team for excellent documentation
- CrowdSec community for DDoS protection tools
- FastAPI framework for rapid API development
- Kubernetes and Helm communities

---

**Status**: ✅ Production Ready | **Tests**: 35/35 Passed (100%) | **Last Updated**: January 2026
