# infra-code

L'infrastructure du TP « Programmer le Cloud » décrite en code, avec
[OpenTofu](https://opentofu.org) (le fork libre de Terraform).

Explications, mesures et pièges rencontrés : **[FICHE.md](FICHE.md)**.

| Dossier | Contenu |
|---|---|
| `local/` | un cluster kind avec Kyverno, la politique « images signées » et l'API (la piste 3, sans script) |
| `azure/` | l'infra Azure du TD4 importée puis détachée (`removed.tf`), et une infra à part, `rg-iac` : l'API signée + un proxy Caddy sur le port 80 |

```sh
cd local && tofu init && tofu apply        # API sur http://127.0.0.1:8081/api/v1/sysinfo
cd azure && az login && export TF_VAR_abonnement=$(az account show --query id -o tsv)
tofu init && tofu apply && curl "$(tofu output -raw adresse)"
tofu destroy
```

L'état (`terraform.tfstate`) n'est pas dans le dépôt : il contient des secrets.

Mettre le cluster local en pause sans rien perdre (ses nœuds sont des
conteneurs Docker), puis le relancer (l'API répond ~20 s après) :

```sh
docker stop iac-control-plane iac-worker
docker start iac-control-plane iac-worker
```
