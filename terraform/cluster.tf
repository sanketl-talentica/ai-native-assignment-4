resource "kind_cluster" "kong_platform" {
  name           = var.cluster_name
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    # Control plane node
    node {
      role = "control-plane"

      # Port mappings for Kong Gateway
      extra_port_mappings {
        container_port = 30080
        host_port      = var.kong_http_port
        protocol       = "TCP"
      }

      extra_port_mappings {
        container_port = 30443
        host_port      = var.kong_https_port
        protocol       = "TCP"
      }

      # Additional port for testing
      extra_port_mappings {
        container_port = 30000
        host_port      = 30000
        protocol       = "TCP"
      }
    }

    # Worker nodes
    dynamic "node" {
      for_each = range(var.worker_count)
      content {
        role = "worker"
      }
    }

    # Networking configuration
    networking {
      api_server_address = "127.0.0.1"
      api_server_port    = 6443
    }
  }
}
