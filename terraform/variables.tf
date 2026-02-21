variable "cluster_name" {
  description = "Name of the Kind cluster"
  type        = string
  default     = "kong-api-platform"
}

variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

variable "control_plane_count" {
  description = "Number of control plane nodes"
  type        = number
  default     = 1
}

variable "worker_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 2
}

variable "kong_http_port" {
  description = "Host port for Kong HTTP proxy"
  type        = number
  default     = 8000
}

variable "kong_https_port" {
  description = "Host port for Kong HTTPS proxy"
  type        = number
  default     = 8443
}

variable "namespace" {
  description = "Kubernetes namespace for API platform"
  type        = string
  default     = "api-platform"
}
