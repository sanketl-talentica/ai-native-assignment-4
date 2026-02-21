output "cluster_name" {
  description = "Name of the Kind cluster"
  value       = kind_cluster.kong_platform.name
}

output "cluster_endpoint" {
  description = "Kubernetes cluster endpoint"
  value       = kind_cluster.kong_platform.endpoint
}

output "kubeconfig" {
  description = "Kubeconfig for the cluster"
  value       = kind_cluster.kong_platform.kubeconfig
  sensitive   = true
}

output "namespace" {
  description = "Kubernetes namespace for API platform"
  value       = kubernetes_namespace.api_platform.metadata[0].name
}

output "kong_http_url" {
  description = "Kong HTTP proxy URL"
  value       = "http://localhost:${var.kong_http_port}"
}

output "kong_https_url" {
  description = "Kong HTTPS proxy URL"
  value       = "https://localhost:${var.kong_https_port}"
}

output "cluster_context" {
  description = "Kubectl context name"
  value       = "kind-${var.cluster_name}"
}
