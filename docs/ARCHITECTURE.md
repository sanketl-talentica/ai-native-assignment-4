# Architecture Documentation

## System Architecture Overview

This document explains the architectural decisions, component interactions, and design rationale for the Kong API Platform on Kubernetes.

## Table of Contents

- [High-Level Architecture](#high-level-architecture)
- [Component Architecture](#component-architecture)
- [Security Architecture](#security-architecture)
- [Network Architecture](#network-architecture)
- [Data Flow](#data-flow)
- [Design Decisions](#design-decisions)
- [Scalability Considerations](#scalability-considerations)
- [High Availability](#high-availability)

## High-Level Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    External Clients                          │
│              (Browser, Mobile App, API Client)               │
└────────────────────────┬─────────────────────────────────────┘
                         │
                         │ HTTP/HTTPS
                         │ Port 8000/8443
                         ▼
┌──────────────────────────────────────────────────────────────┐
│                  Kind Kubernetes Cluster                     │
│  ┌────────────────────────────────────────────────────────┐  │
│  │              Namespace: kong-api-ns                    │  │
│  │                                                        │  │
│  │  ┌──────────────────────────────────────────────┐    │  │
│  │  │         Kong Gateway (2 replicas)            │    │  │
│  │  │  ┌────────────────────────────────────────┐  │    │  │
│  │  │  │  Global Plugins:                       │  │    │  │
│  │  │  │  • CrowdSec Bouncer (Lua)             │  │    │  │
│  │  │  │  • Custom Security (Lua)               │  │    │  │
│  │  │  │  • Rate Limiting (100/min)             │  │    │  │
│  │  │  │  • IP Restriction                      │  │    │  │
│  │  │  │  • CORS                                │  │    │  │
│  │  │  │  • File Logging                        │  │    │  │
│  │  │  └────────────────────────────────────────┘  │    │  │
│  │  │  ┌────────────────────────────────────────┐  │    │  │
│  │  │  │  Route-Specific Plugins:               │  │    │  │
│  │  │  │  • JWT (on /users route)               │  │    │  │
│  │  │  └────────────────────────────────────────┘  │    │  │
│  │  └──────────────┬───────────────────────────────┘    │  │
│  │                 │                                     │  │
│  │                 │ Service: user-service               │  │
│  │                 │ Port: 80                            │  │
│  │                 ▼                                     │  │
│  │  ┌──────────────────────────────────────────────┐    │  │
│  │  │    User Service (FastAPI - 2 replicas)       │    │  │
│  │  │  ┌────────────────────────────────────────┐  │    │  │
│  │  │  │  • JWT Token Generation                │  │    │  │
│  │  │  │  • Password Hashing (bcrypt)           │  │    │  │
│  │  │  │  • User Authentication                 │  │    │  │
│  │  │  │  • REST API Endpoints                  │  │    │  │
│  │  │  └────────────────────────────────────────┘  │    │  │
│  │  │  ┌────────────────────────────────────────┐  │    │  │
│  │  │  │  SQLite Database (embedded)            │  │    │  │
│  │  │  │  • Users table                         │  │    │  │
│  │  │  │  • Auto-initialized on startup         │  │    │  │
│  │  │  └────────────────────────────────────────┘  │    │  │
│  │  └──────────────────────────────────────────────┘    │  │
│  │                                                        │  │
│  │  ┌──────────────────────────────────────────────┐    │  │
│  │  │    CrowdSec LAPI (1 replica)                 │    │  │
│  │  │  ┌────────────────────────────────────────┐  │    │  │
│  │  │  │  • Decision API (IP ban list)          │  │    │  │
│  │  │  │  • Bouncer Management                  │  │    │  │
│  │  │  │  • Manual IP Banning (cscli)           │  │    │  │
│  │  │  └────────────────────────────────────────┘  │    │  │
│  │  └──────────────▲───────────────────────────────┘    │  │
│  │                 │                                     │  │
│  │                 │ HTTP API                            │  │
│  │                 │ Port: 8080                          │  │
│  │                 │                                     │  │
│  │  ┌──────────────┴───────────────────────────────┐    │  │
│  │  │  Kong CrowdSec Bouncer Plugin (Lua)          │    │  │
│  │  │  • Checks every request against LAPI         │    │  │
│  │  │  • Blocks banned IPs (403)                   │    │  │
│  │  │  • Adds X-CrowdSec-Action header             │    │  │
│  │  └──────────────────────────────────────────────┘    │  │
│  └────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
```

## Component Architecture

### 1. Kong Gateway

**Purpose**: API Gateway and traffic management

**Responsibilities**:
- Request routing to backend services
- Authentication and authorization (JWT)
- Rate limiting and throttling
- IP-based access control
- CORS handling
- Custom header injection
- DDoS protection integration
- Request/response logging

**Configuration**:
- **Mode**: DB-less (declarative configuration)
- **Replicas**: 2 (for high availability)
- **Service Type**: NodePort (ports 30080, 30443)
- **Resource Limits**: 512Mi memory, 500m CPU per pod

**Why DB-less Mode?**
- Simpler deployment (no database required)
- Faster startup time
- Configuration as code (version controlled)
- Easier to replicate across environments
- Reduced operational complexity

### 2. User Service (FastAPI)

**Purpose**: Backend microservice providing user management APIs

**Responsibilities**:
- User authentication (username/password)
- JWT token generation and validation
- User data management
- Password hashing and verification
- Health check endpoint
- API documentation (Swagger/ReDoc)

**Configuration**:
- **Replicas**: 2 (for high availability)
- **Port**: 8001 (internal), exposed as 80 via Service
- **Database**: SQLite (embedded, auto-initialized)
- **Resource Limits**: 256Mi memory, 250m CPU per pod

**Technology Choice - FastAPI**:
- Fast and modern Python framework
- Automatic API documentation (OpenAPI/Swagger)
- Built-in data validation (Pydantic)
- Async support for better performance
- Easy JWT integration

### 3. SQLite Database

**Purpose**: User data persistence

**Responsibilities**:
- Store user credentials (hashed passwords)
- Store user profile information
- Auto-initialize on first startup
- Seed with default users

**Configuration**:
- **Location**: `/app/sqlite.db` (inside container)
- **Schema**: Users table (id, username, email, hashed_password)
- **Seeded Users**: admin, user1, user2

**Why SQLite?**
- Embedded database (no separate server)
- Zero configuration required
- Perfect for development and testing
- File-based (easy to backup)
- Sufficient for assignment requirements
- Production alternative: PostgreSQL/MySQL

### 4. CrowdSec LAPI

**Purpose**: DDoS protection and IP reputation management

**Responsibilities**:
- Maintain IP ban/allow lists
- Provide decision API for bouncers
- Accept manual IP bans via cscli
- Manage bouncer registrations

**Configuration**:
- **Mode**: LAPI-only (no agent daemonset)
- **Replicas**: 1
- **Port**: 8080 (internal)
- **API Key**: Shared with Kong bouncer plugin

**Why CrowdSec?**
- Open-source and self-managed
- Kubernetes-native deployment
- Flexible IP-based blocking
- Easy integration with Kong via Lua plugin
- Community-driven threat intelligence (optional)

### 5. Custom Kong Plugins (Lua)

#### a) Custom Security Plugin

**Purpose**: Enhanced security features and observability

**Features**:
- **Custom Headers**: X-Kong-Custom-Security, X-Kong-Plugin-Version
- **Request ID**: UUID generation for request tracking
- **JWT Validation Logging**: Enhanced logging for JWT tokens
- **Structured Logging**: JSON-like format for easy parsing

**Implementation**: Lua script mounted via ConfigMap

#### b) CrowdSec Bouncer Plugin

**Purpose**: Integrate Kong with CrowdSec LAPI

**Features**:
- Check every request against CrowdSec decisions API
- Block banned IPs with 403 response
- Add X-CrowdSec-Action header (allowed/ban)
- Fail-open behavior (allow traffic if LAPI unreachable)

**Implementation**: Lua script mounted via ConfigMap

## Security Architecture

### Authentication Flow

```
1. Client → Kong: POST /login {username, password}
2. Kong → User Service: Forward request
3. User Service: Verify credentials against SQLite
4. User Service: Generate JWT token (HS256)
5. User Service → Kong: Return JWT token
6. Kong → Client: Return JWT token

7. Client → Kong: GET /users (Authorization: Bearer <JWT>)
8. Kong: Validate JWT (Kong JWT plugin)
9. Kong → User Service: Forward request (if valid)
10. User Service: Return user list
11. Kong → Client: Return response
```

### JWT Token Structure

```json
{
  "header": {
    "alg": "HS256",
    "typ": "JWT"
  },
  "payload": {
    "sub": "admin",
    "email": "admin@example.com",
    "exp": 1738000000,
    "iat": 1737998200,
    "type": "access",
    "iss": "user-service-issuer"
  }
}
```

**Security Features**:
- **Algorithm**: HS256 (HMAC with SHA-256)
- **Expiration**: 30 minutes
- **Issuer**: user-service-issuer (validated by Kong)
- **Secret**: Stored in Kubernetes Secret

### Rate Limiting Architecture

**Policy**: Local (per Kong pod)

**Configuration**:
- **Limit**: 100 requests per minute per IP
- **Scope**: Per Kong pod
- **Effective Limit**: ~200 req/min (with 2 Kong pods)

**Why Local Policy?**
- No external dependencies (Redis not required)
- Faster response time (in-memory counters)
- Simpler deployment
- Sufficient for most use cases

**Production Consideration**:
- For centralized rate limiting across all pods, use `redis` policy
- Requires Redis deployment in cluster

### DDoS Protection Architecture

**CrowdSec Integration**:

```
1. Client → Kong: HTTP Request
2. Kong (Bouncer Plugin): Extract client IP
3. Kong → CrowdSec LAPI: Check IP decision
4. CrowdSec LAPI: Return decision (allow/ban)
5. Kong: 
   - If allowed: Forward to backend
   - If banned: Return 403 Forbidden
6. Kong: Add X-CrowdSec-Action header
```

**Fail-Open Behavior**:
- If CrowdSec LAPI is unreachable, allow traffic
- Prevents service disruption due to CrowdSec issues
- Logs error for monitoring

## Network Architecture

### Port Mappings

**Kind Cluster → Host**:
- `8000` → Kong HTTP (NodePort 30080)
- `8443` → Kong HTTPS (NodePort 30443)
- `30000` → Custom port (reserved)

**Internal Services**:
- Kong Proxy: `kong-kong-proxy.kong-api-ns:80`
- User Service: `user-service.kong-api-ns:80`
- CrowdSec LAPI: `crowdsec-service.kong-api-ns:8080`

### Network Policies

**Ingress Rules**:
- Allow external traffic to Kong (ports 80, 443)
- Allow Kong to User Service (port 80)
- Allow Kong to CrowdSec LAPI (port 8080)

**Egress Rules**:
- Allow DNS resolution
- Allow internal cluster communication

## Data Flow

### Request Flow (Public Endpoint)

```
Client
  ↓ GET /health
Kong Gateway
  ↓ CrowdSec Bouncer Plugin: Check IP
  ↓ Custom Security Plugin: Add headers
  ↓ Rate Limiting Plugin: Check limit
  ↓ CORS Plugin: Add CORS headers
  ↓ Forward to user-service
User Service
  ↓ Process request
  ↓ Query SQLite
  ↓ Return response
Kong Gateway
  ↓ Add response headers
  ↓ Log request
Client
```

### Request Flow (Protected Endpoint)

```
Client
  ↓ GET /users (Authorization: Bearer <JWT>)
Kong Gateway
  ↓ CrowdSec Bouncer Plugin: Check IP
  ↓ Custom Security Plugin: Add headers, log JWT
  ↓ JWT Plugin: Validate token
  ↓   - Check signature
  ↓   - Check expiration
  ↓   - Check issuer
  ↓ Rate Limiting Plugin: Check limit
  ↓ Forward to user-service
User Service
  ↓ Process request
  ↓ Query SQLite
  ↓ Return user list
Kong Gateway
  ↓ Add response headers
  ↓ Log request
Client
```

## Design Decisions

### 1. Why Kong Gateway?

**Pros**:
- Open-source and self-managed
- Extensive plugin ecosystem
- DB-less mode for simplicity
- Lua plugin support for custom logic
- Production-ready and battle-tested
- Excellent documentation

**Alternatives Considered**:
- **NGINX Ingress**: Less feature-rich, harder to extend
- **Traefik**: Good but less mature plugin ecosystem
- **Envoy**: More complex, steeper learning curve

### 2. Why CrowdSec for DDoS Protection?

**Pros**:
- Open-source and self-managed
- Kubernetes-native deployment
- Easy integration with Kong via Lua
- Flexible IP-based blocking
- Community threat intelligence (optional)
- Simple API for custom integrations

**Alternatives Considered**:
- **ModSecurity**: More complex setup, WAF-focused
- **Fail2ban**: Not Kubernetes-native
- **Envoy Rate Limiting**: Requires Envoy, not Kong-compatible

### 3. Why DB-less Kong?

**Pros**:
- No database to manage (PostgreSQL/Cassandra)
- Configuration as code (version controlled)
- Faster startup and deployment
- Easier to replicate across environments
- Simpler disaster recovery

**Cons**:
- No Admin API (configuration via declarative files)
- Limited dynamic configuration
- No plugin-specific storage

**Decision**: DB-less mode is perfect for this use case (static configuration, no dynamic updates needed)

### 4. Why SQLite?

**Pros**:
- Zero configuration
- Embedded (no separate server)
- Perfect for development/testing
- File-based (easy backup)
- Sufficient for assignment requirements

**Cons**:
- Not suitable for high concurrency
- No network access
- Limited scalability

**Decision**: SQLite is ideal for this assignment. Production would use PostgreSQL/MySQL.

### 5. Why Terraform + Helm?

**Terraform**:
- Infrastructure provisioning (cluster, namespaces, base resources)
- Declarative and idempotent
- State management

**Helm**:
- Application deployment (Kong, User Service, CrowdSec)
- Parameterized configurations
- Easy upgrades and rollbacks

**Decision**: Use Terraform for infrastructure, Helm for applications (separation of concerns)

## Scalability Considerations

### Horizontal Scaling

**Kong Gateway**:
- Currently: 2 replicas
- Can scale to N replicas
- Load balanced via Kubernetes Service
- Rate limiting: Use `redis` policy for centralized counters

**User Service**:
- Currently: 2 replicas
- Can scale to N replicas
- Stateless (except SQLite)
- For production: Use external database (PostgreSQL)

**CrowdSec LAPI**:
- Currently: 1 replica
- Can scale to N replicas
- Requires shared storage for decisions database

### Vertical Scaling

**Resource Limits** (current):
- Kong: 512Mi memory, 500m CPU
- User Service: 256Mi memory, 250m CPU
- CrowdSec: 256Mi memory, 250m CPU

**Scaling Up**:
- Increase resource limits in Helm values
- Monitor actual usage with `kubectl top pods`

### Database Scaling

**Current**: SQLite (embedded, not scalable)

**Production Options**:
1. **PostgreSQL**: Managed service (AWS RDS, GCP Cloud SQL)
2. **MySQL**: Managed service or self-hosted
3. **MongoDB**: For document-based storage

## High Availability

### Current Setup

**Kong Gateway**: 2 replicas
- Load balanced via Kubernetes Service
- If one pod fails, traffic routes to healthy pod
- Rolling updates with zero downtime

**User Service**: 2 replicas
- Load balanced via Kubernetes Service
- If one pod fails, traffic routes to healthy pod
- Rolling updates with zero downtime

**CrowdSec LAPI**: 1 replica
- Single point of failure (acceptable for assignment)
- Fail-open behavior in Kong bouncer plugin

### Production Improvements

1. **Multi-Zone Deployment**: Spread pods across availability zones
2. **Pod Disruption Budgets**: Ensure minimum replicas during updates
3. **Health Checks**: Liveness and readiness probes (already configured)
4. **Monitoring**: Prometheus + Grafana for observability
5. **Alerting**: Alert on pod failures, high error rates
6. **Backup**: Regular backups of CrowdSec decisions database

## Performance Considerations

### Current Performance

**Kong Gateway**:
- Latency: ~10-50ms (plugin processing)
- Throughput: ~1000 req/sec per pod (estimated)

**User Service**:
- Latency: ~5-20ms (SQLite query)
- Throughput: ~500 req/sec per pod (estimated)

### Optimization Opportunities

1. **Caching**: Add Redis cache for user data
2. **Connection Pooling**: Database connection pooling
3. **Async Processing**: Use async/await in FastAPI
4. **CDN**: Add CDN for static content
5. **Database Indexing**: Add indexes on frequently queried columns

## Monitoring and Observability

### Current Logging

**Kong**:
- File logging to `/tmp/kong-logs.log`
- Structured logging in custom plugin
- Request ID tracking (X-Request-ID)

**User Service**:
- Uvicorn access logs
- Application logs to stdout

**CrowdSec**:
- Decision logs
- Bouncer activity logs

### Production Monitoring

**Recommended Stack**:
1. **Prometheus**: Metrics collection
2. **Grafana**: Visualization and dashboards
3. **Loki**: Log aggregation
4. **Jaeger**: Distributed tracing
5. **AlertManager**: Alerting

**Key Metrics**:
- Request rate (req/sec)
- Error rate (4xx, 5xx)
- Latency (p50, p95, p99)
- Pod CPU/memory usage
- Rate limit hits
- CrowdSec blocks

## Security Best Practices

### Implemented

✅ JWT authentication with expiration  
✅ Password hashing (bcrypt)  
✅ Rate limiting (DDoS mitigation)  
✅ IP-based access control  
✅ CORS configuration  
✅ Request ID tracking  
✅ CrowdSec IP blocking  

### Production Recommendations

1. **HTTPS/TLS**: Enable TLS termination at Kong
2. **Secret Management**: Use Kubernetes Secrets or Vault
3. **Network Policies**: Restrict pod-to-pod communication
4. **RBAC**: Implement Kubernetes RBAC
5. **Image Scanning**: Scan Docker images for vulnerabilities
6. **Audit Logging**: Enable Kubernetes audit logs
7. **WAF**: Add Web Application Firewall (ModSecurity)
8. **mTLS**: Mutual TLS between services

## Disaster Recovery

### Backup Strategy

**Configuration**:
- All configuration in Git (IaC)
- Helm values files version controlled
- Kong declarative config in Git

**Data**:
- SQLite database: File-based backup
- CrowdSec decisions: Export via cscli

### Recovery Procedure

1. **Cluster Failure**: Recreate with Terraform
2. **Application Failure**: Redeploy with Helm
3. **Data Loss**: Restore from backup
4. **Configuration Drift**: Reapply from Git

**RTO** (Recovery Time Objective): ~15 minutes  
**RPO** (Recovery Point Objective): ~1 hour (backup frequency)

## Conclusion

This architecture provides a solid foundation for a production-ready API platform with:
- ✅ Security (JWT, rate limiting, DDoS protection)
- ✅ Scalability (horizontal scaling, load balancing)
- ✅ Observability (logging, request tracking)
- ✅ High Availability (multiple replicas)
- ✅ Maintainability (IaC, declarative config)

The design balances simplicity (for assignment requirements) with production-readiness (for real-world deployment).
