# L'infra de la piste 5, à part du TD4 : un groupe de ressources à elle, créé
# et détruit entièrement par OpenTofu.

variable "image" {
  description = "Image de l'API, par digest (signée par la CI, piste 4)"
  type        = string
  default     = "ghcr.io/crazzybuilds/chaine-de-confiance@sha256:ea6d07077f47117758236ae8fcac22f6b91fe0cbe9f97e0bd2727bab40353682"
}

locals {
  lieu = "francecentral"
  # Étiquettes posées sur tout ce qu'on crée : on sait d'où ça vient.
  etiquettes = {
    projet   = "piste-5-iac"
    gere-par = "opentofu"
  }
}

resource "azurerm_resource_group" "iac" {
  name     = "rg-iac"
  location = local.lieu
  tags     = local.etiquettes
}

resource "azurerm_container_group" "api" {
  name                = "sysinfo-iac"
  resource_group_name = azurerm_resource_group.iac.name
  location            = local.lieu
  os_type             = "Linux"
  ip_address_type     = "Public"
  dns_name_label      = "sysinfo-iac-crazzybuilds"
  restart_policy      = "Always" # écrit explicitement, cette fois
  tags                = local.etiquettes

  # Seul le port 80 est ouvert sur Internet : celui du proxy.
  exposed_port {
    port     = 80
    protocol = "TCP"
  }

  # Comme un pod (piste 3) : les conteneurs d'un groupe ACI partagent le même
  # réseau, donc le même localhost.
  #
  # L'API, inchangée : port 8000, utilisateur non root. (Lui faire ouvrir le
  # port 80 échoue : « listen EACCES », seul root peut ouvrir un port < 1024.)
  container {
    name   = "api"
    image  = var.image
    cpu    = 0.5
    memory = 0.5
    ports {
      port     = 8000
      protocol = "TCP"
    }
  }

  # Le proxy : reçoit sur le port 80 (certains réseaux, dont le Wi-Fi utilisé
  # ici, bloquent le port 8000 en sortie) et relaie vers l'API.
  container {
    name     = "proxy"
    image    = "docker.io/library/caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0"
    cpu      = 0.25
    memory   = 0.3 # multiple de 0,1 Go exigé par Azure
    commands = ["caddy", "reverse-proxy", "--from", ":80", "--to", "localhost:8000"]
    ports {
      port     = 80
      protocol = "TCP"
    }
  }
}

output "adresse" {
  value = "http://${azurerm_container_group.api.fqdn}/api/v1/sysinfo"
}
