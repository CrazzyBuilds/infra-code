terraform {
  required_version = ">= 1.13"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 5.13.0"
    }
  }
}

# Connexion : celle de « az login » (ton compte), aucun secret dans le code.
# L'abonnement vient de l'environnement :
#   export TF_VAR_abonnement=$(az account show --query id -o tsv)
provider "azurerm" {
  features {}
  subscription_id = var.abonnement
}

variable "abonnement" {
  description = "Identifiant de l'abonnement Azure (pas dans git)"
  type        = string
}

locals {
  groupe = "/subscriptions/${var.abonnement}/resourceGroups/rg-sysinfo"
}
