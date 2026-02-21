terraform {
  required_version = ">= 1.0"
  
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.2"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }
}

provider "kind" {}

provider "kubernetes" {
  host                   = kind_cluster.kong_platform.endpoint
  cluster_ca_certificate = kind_cluster.kong_platform.cluster_ca_certificate
  client_certificate     = kind_cluster.kong_platform.client_certificate
  client_key             = kind_cluster.kong_platform.client_key
}
