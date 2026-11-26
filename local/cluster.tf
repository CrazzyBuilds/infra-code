# Le cluster : la même chose que kind.yaml de la piste 3, mais décrit ici.
resource "kind_cluster" "iac" {
  name           = "iac"
  node_image     = "kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"
      extra_port_mappings {
        container_port = 30080
        host_port      = var.port_hote
        listen_address = "127.0.0.1"
      }
    }
    node {
      role = "worker"
    }
  }
}

# Les deux autres fournisseurs se connectent au cluster qu'on vient de décrire :
# leurs identifiants sont des ATTRIBUTS de la ressource ci-dessus. OpenTofu en
# déduit l'ordre : d'abord le cluster, ensuite ce qu'on installe dedans.
provider "kubernetes" {
  host                   = kind_cluster.iac.endpoint
  client_certificate     = kind_cluster.iac.client_certificate
  client_key             = kind_cluster.iac.client_key
  cluster_ca_certificate = kind_cluster.iac.cluster_ca_certificate
}

provider "helm" {
  kubernetes = {
    host                   = kind_cluster.iac.endpoint
    client_certificate     = kind_cluster.iac.client_certificate
    client_key             = kind_cluster.iac.client_key
    cluster_ca_certificate = kind_cluster.iac.cluster_ca_certificate
  }
}
