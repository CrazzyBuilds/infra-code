# L'infrastructure du TD4 existe déjà (créée à la main et par la CI). On ne la
# recrée pas : on l'IMPORTE dans l'état d'OpenTofu. Une fois importée, elle est
# gérée par le code comme si OpenTofu l'avait créée.
import {
  to = azurerm_resource_group.sysinfo
  id = local.groupe
}

import {
  to = azurerm_user_assigned_identity.deploiement
  id = "${local.groupe}/providers/Microsoft.ManagedIdentity/userAssignedIdentities/github-sysinfo-deploy"
}

import {
  to = azurerm_federated_identity_credential.github_main
  id = "${local.groupe}/providers/Microsoft.ManagedIdentity/userAssignedIdentities/github-sysinfo-deploy/federatedIdentityCredentials/github-main"
}

import {
  to = azurerm_role_assignment.contributeur
  id = "${local.groupe}/providers/Microsoft.Authorization/roleAssignments/1a459594-c694-4494-9991-1763606764ef"
}

import {
  to = azurerm_container_group.sysinfo
  id = "${local.groupe}/providers/Microsoft.ContainerInstance/containerGroups/sysinfo-api"
}
