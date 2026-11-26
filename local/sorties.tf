output "url" {
  description = "Adresse de l'API depuis l'hôte"
  value       = "http://127.0.0.1:${var.port_hote}/api/v1/sysinfo"
}

output "kubeconfig" {
  description = "Pour kubectl : tofu output -raw kubeconfig > kubeconfig-iac"
  value       = kind_cluster.iac.kubeconfig
  sensitive   = true # masqué à l'écran… mais en clair dans l'état
}
