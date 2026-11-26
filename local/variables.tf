# Les réglages : on peut les changer sans toucher au reste
# (tofu apply -var replicas=5).
variable "replicas" {
  description = "Nombre de copies de l'API"
  type        = number
  default     = 3
}

variable "image" {
  description = "Image de l'API, par digest (signée par la CI, piste 4)"
  type        = string
  default     = "ghcr.io/crazzybuilds/chaine-de-confiance@sha256:ea6d07077f47117758236ae8fcac22f6b91fe0cbe9f97e0bd2727bab40353682"
}

variable "port_hote" {
  description = "Port de 127.0.0.1 relayé vers le Service de l'API"
  type        = number
  default     = 8081 # 8080 est pris par le cluster de la piste 3
}
