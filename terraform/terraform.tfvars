# Kind Cluster Configuration
cluster_name         = "kong-api-platform-cluster"
control_plane_count  = 1
worker_count         = 2

# Kong Gateway Ports
kong_http_port  = 8090
kong_https_port = 8443

# Kubernetes Configuration
namespace       = "kong-api-ns"
kubeconfig_path = "~/.kube/config"
