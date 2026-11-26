# Les fournisseurs (providers) : les plugins qui savent parler à chaque
# système. Versions exactes (et d'au moins deux semaines, piste 4) ; leurs
# empreintes sont enregistrées dans .terraform.lock.hcl, à committer.
terraform {
  required_version = ">= 1.13"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "= 0.13.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "= 3.3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "= 3.5.0"
    }
  }
}
