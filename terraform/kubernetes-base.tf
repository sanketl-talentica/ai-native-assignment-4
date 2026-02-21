# Create namespace for API platform
resource "kubernetes_namespace" "api_platform" {
  metadata {
    name = var.namespace
    labels = {
      name        = var.namespace
      environment = "development"
      managed-by  = "terraform"
    }
  }

  depends_on = [kind_cluster.kong_platform]
}

# Resource quota for the namespace
resource "kubernetes_resource_quota" "api_platform_quota" {
  metadata {
    name      = "api-platform-quota"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }

  spec {
    hard = {
      "requests.cpu"    = "4"
      "requests.memory" = "8Gi"
      "limits.cpu"      = "8"
      "limits.memory"   = "16Gi"
      "pods"            = "20"
    }
  }
}

# Network policy - allow all traffic within namespace
resource "kubernetes_network_policy" "allow_namespace" {
  metadata {
    name      = "allow-same-namespace"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }

  spec {
    pod_selector {}

    ingress {
      from {
        namespace_selector {
          match_labels = {
            name = var.namespace
          }
        }
      }
    }

    egress {
      to {
        namespace_selector {
          match_labels = {
            name = var.namespace
          }
        }
      }
    }

    policy_types = ["Ingress", "Egress"]
  }
}

# Network policy - allow DNS
resource "kubernetes_network_policy" "allow_dns" {
  metadata {
    name      = "allow-dns"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }

  spec {
    pod_selector {}

    egress {
      to {
        namespace_selector {
          match_labels = {
            "kubernetes.io/metadata.name" = "kube-system"
          }
        }
      }

      ports {
        protocol = "UDP"
        port     = "53"
      }
    }

    policy_types = ["Egress"]
  }
}

# Service account for applications
resource "kubernetes_service_account" "app_service_account" {
  metadata {
    name      = "app-service-account"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
    labels = {
      app        = "api-platform"
      managed-by = "terraform"
    }
  }
}

# Role for application pods
resource "kubernetes_role" "app_role" {
  metadata {
    name      = "app-role"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }

  rule {
    api_groups = [""]
    resources  = ["configmaps", "secrets"]
    verbs      = ["get", "list"]
  }

  rule {
    api_groups = [""]
    resources  = ["pods"]
    verbs      = ["get", "list"]
  }
}

# Role binding
resource "kubernetes_role_binding" "app_role_binding" {
  metadata {
    name      = "app-role-binding"
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.app_role.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.app_service_account.metadata[0].name
    namespace = kubernetes_namespace.api_platform.metadata[0].name
  }
}
