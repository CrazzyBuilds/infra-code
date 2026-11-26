# L'infrastructure du TD4, réécrite à partir du code généré par
# « tofu plan -generate-config-out » : les identifiants en dur sont remplacés
# par des RÉFÉRENCES entre ressources, et les champs vides retirés.

resource "azurerm_resource_group" "sysinfo" {
  name     = "rg-sysinfo"
  location = "westeurope"
}

# L'identité que la CI du TD4 « devient » grâce à son jeton OIDC.
resource "azurerm_user_assigned_identity" "deploiement" {
  name                = "github-sysinfo-deploy"
  resource_group_name = azurerm_resource_group.sysinfo.name
  location            = "francecentral"
}

# « Fais confiance aux jetons de GitHub pour ce dépôt, sur main. »
# Le sujet utilise les identifiants numériques (propriétaire 204672074, dépôt
# 1469937144) : renommer le compte ou le dépôt ne suffit pas à l'usurper.
resource "azurerm_federated_identity_credential" "github_main" {
  name                      = "github-main"
  user_assigned_identity_id = azurerm_user_assigned_identity.deploiement.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = "repo:CrazzyBuilds@204672074/Arch_Dist_Virt@1469937144:ref:refs/heads/main"
}

# Le moindre privilège : Contributeur, mais sur ce seul groupe de ressources.
resource "azurerm_role_assignment" "contributeur" {
  scope                = azurerm_resource_group.sysinfo.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.deploiement.principal_id
  principal_type       = "ServicePrincipal"
}

# Le conteneur de l'API (Azure Container Instances).
resource "azurerm_container_group" "sysinfo" {
  name                = "sysinfo-api"
  resource_group_name = azurerm_resource_group.sysinfo.name
  location            = "francecentral"
  os_type             = "Linux"
  ip_address_type     = "Public"
  dns_name_label      = "sysinfo-crazzybuilds"

  # Créé par « az container create » sans politique de redémarrage : Azure n'a
  # rien enregistré, le fournisseur suppose « Always », et ce champ ne se
  # modifie pas sur place. Sans cette ligne, le plan d'import DÉTRUISAIT et
  # recréait le conteneur.
  lifecycle {
    ignore_changes = [restart_policy]
  }

  container {
    name   = "sysinfo-api"
    image  = "docker.io/crazzybuilds/sysinfo-api:4d4c552caee5f6c0d3237c26cd47401ff92edb3c"
    cpu    = 1
    memory = 1.5
    ports {
      port     = 8000
      protocol = "TCP"
    }
  }
}

output "adresse" {
  value = "http://${azurerm_container_group.sysinfo.fqdn}:8000/api/v1/sysinfo"
}
