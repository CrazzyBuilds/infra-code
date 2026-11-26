# L'API : le Deployment et le Service de k8s/api.yaml (piste 3), en HCL.
resource "kubernetes_deployment_v1" "sysinfo" {
  metadata {
    name   = "sysinfo"
    labels = { app = "sysinfo" }
  }

  spec {
    replicas = var.replicas
    selector {
      match_labels = { app = "sysinfo" }
    }
    strategy {
      type = "RollingUpdate"
      rolling_update {
        max_surge       = 1
        max_unavailable = 0
      }
    }

    template {
      metadata {
        labels = { app = "sysinfo" }
      }
      spec {
        container {
          name  = "api"
          image = var.image
          port {
            container_port = 8000
          }
          resources {
            requests = { cpu = "50m", memory = "64Mi" }
            limits   = { cpu = "500m", memory = "128Mi" }
          }
          lifecycle {
            pre_stop {
              exec {
                command = ["sleep", "5"]
              }
            }
          }
          readiness_probe {
            http_get {
              path = "/api/v1/sysinfo"
              port = 8000
            }
            period_seconds = 5
          }
          liveness_probe {
            tcp_socket {
              port = 8000
            }
            period_seconds = 10
          }
        }
      }
    }
  }

  # La politique doit exister AVANT les pods, sinon ils échapperaient au contrôle.
  depends_on = [helm_release.politique]
}

resource "kubernetes_service_v1" "sysinfo" {
  metadata {
    name = "sysinfo"
  }
  spec {
    type     = "NodePort"
    selector = { app = "sysinfo" }
    port {
      port        = 80
      target_port = 8000
      node_port   = 30080
    }
  }
}
