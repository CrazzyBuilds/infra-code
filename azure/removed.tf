# L'infra du TD4 reste gérée par son propre workflow (Arch_Dist_Virt, cd.yml).
# Après l'avoir importée (commit de50696), on la fait OUBLIER à OpenTofu, sans
# la détruire : deux gestionnaires pour les mêmes ressources se contrediraient
# (le workflow change l'image à chaque push, OpenTofu voudrait la remettre).
removed {
  from = azurerm_container_group.sysinfo
  lifecycle { destroy = false }
}
removed {
  from = azurerm_federated_identity_credential.github_main
  lifecycle { destroy = false }
}
removed {
  from = azurerm_role_assignment.contributeur
  lifecycle { destroy = false }
}
removed {
  from = azurerm_user_assigned_identity.deploiement
  lifecycle { destroy = false }
}
removed {
  from = azurerm_resource_group.sysinfo
  lifecycle { destroy = false }
}
