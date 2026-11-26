# Fiche — Piste 5 : l'infrastructure en code (OpenTofu)

> **La question** : au TD4, l'infra Azure a été créée avec des commandes
> (`az …`), et la piste 3 avec un script (`demarrer.sh`). Comment la décrire
> une fois pour toutes, la recréer à l'identique, voir ce qui a changé, et la
> détruire proprement ?
> **La méthode** : OpenTofu, d'abord sur un cluster kind local (gratuit), puis
> sur Azure : importer l'infra du TD4, puis en créer une à part.

---

## 1. L'idée : décrire le résultat, l'outil calcule les étapes

| | Script (`demarrer.sh`, `az container create`) | OpenTofu |
|---|---|---|
| on écrit | **comment faire** : les commandes, dans l'ordre | **ce qu'on veut** : les ressources et leurs liens |
| relancer | échoue (`already exist`) ou recrée | **ne fait rien** si tout est déjà conforme |
| avant d'agir | rien | un **plan** : ce qui sera créé, modifié, détruit |
| modification à la main | invisible | **détectée** au prochain plan |
| tout supprimer | un autre script, à écrire | `tofu destroy` |

```mermaid
flowchart LR
    CODE["code (.tf)<br/>ce qu'on veut"] --> PLAN{"tofu plan"}
    ETAT["état (tfstate)<br/>ce qu'OpenTofu<br/>croit avoir créé"] --> PLAN
    REEL["la réalité<br/>(Azure, le cluster)<br/>relue à chaque plan"] --> PLAN
    PLAN -->|"+ créer ~ modifier<br/>-/+ remplacer - détruire"| APPLY["tofu apply"]
    APPLY --> REEL
    APPLY --> ETAT
```

**OpenTofu ou Terraform ?** Les mêmes fichiers et les mêmes commandes. OpenTofu
est le fork libre (licence MPL, Linux Foundation) créé en 2023 quand HashiCorp
a placé Terraform sous une licence non libre (BUSL).

---

## 2. Local : le cluster de la piste 3, en code

`local/` décrit ce que faisait `demarrer.sh` : un cluster kind, Kyverno, la
politique de signature et l'API (Deployment + Service, en HCL).

```mermaid
flowchart TB
    C["kind_cluster.iac"] --> S["kubernetes_service_v1"]
    C --> K["helm_release.kyverno"]
    K --> P["helm_release.politique"]
    P --> D["kubernetes_deployment_v1<br/>(après la politique : aucun<br/>pod n'échappe au contrôle)"]
```

OpenTofu déduit l'ordre des **références** entre ressources : les fournisseurs
`kubernetes` et `helm` utilisent `kind_cluster.iac.endpoint`, donc le cluster
vient d'abord ; le Service et Kyverno, indépendants, ont été créés **en
parallèle**.

| Commande | Résultat |
|---|---|
| `tofu plan` | `5 to add, 0 to change, 0 to destroy` |
| `tofu apply` | tout en place en **100 s** |
| `tofu apply` (2ᵉ fois) | `No changes` en 3 s : **idempotent** |
| `./demarrer.sh` (2ᵉ fois) | `ERROR: … already exist` |

### La dérive, et qui la corrige

À la main : `kubectl scale --replicas=5` et suppression du Service.

| Changement | Kubernetes | OpenTofu |
|---|---|---|
| 5 réplicas au lieu de 3 | applique 5 : c'est le nouvel état voulu pour lui | `~ replicas = "5" -> "3"` au plan, corrigé à l'`apply` |
| Service supprimé | rien (l'API est injoignable) | `will be created` au plan |
| un pod supprimé | **recréé en 5 s**, tout seul | `No changes` : les pods ne sont pas dans son code |

> [!tip] À retenir
> **Deux boucles de réconciliation, à deux vitesses.** Kubernetes compare en
> permanence ; OpenTofu compare **seulement quand on le lance**. Entre deux
> `apply`, une modification à la main reste en place. C'est ce que comblent
> les outils *GitOps* (Argo CD, Flux) : une boucle permanente entre git et le
> cluster.

---

## 3. Azure : importer l'existant, puis travailler à part

### Importer l'infra du TD4

Des blocs `import` (sans décrire les ressources), puis :

```sh
tofu plan -generate-config-out=genere.tf
```

OpenTofu **écrit le code** à partir de ce qui existe : groupe `rg-sysinfo`,
conteneur `sysinfo-api`, identité `github-sysinfo-deploy`, sa confiance
envers GitHub (sujet `repo:CrazzyBuilds@204672074/Arch_Dist_Virt@1469937144:ref:refs/heads/main`)
et son rôle Contributeur. Le code généré est un **brouillon** : identifiants
en dur, champs vides refusés par le fournisseur (`expected priority to be one
of ["Regular" "Spot"], got`). Réécrit avec des références entre ressources.

Le premier plan d'import annonçait pourtant :

```text
# azurerm_container_group.sysinfo must be replaced
  # Warning: this will destroy the imported resource
  + restart_policy = "Always" # forces replacement
```

`az container create` n'avait enregistré aucune politique de redémarrage ; le
fournisseur suppose `Always`, et ce champ ne se modifie pas sur place. **Un
import mal relu aurait détruit le conteneur.** Corrigé par
`lifecycle { ignore_changes = [restart_policy] }`, puis :
`5 to import, 0 to add, 0 to change, 0 to destroy` → `No changes`.

### Puis le rendre à son propriétaire

L'infra du TD4 a déjà un gestionnaire : son workflow CD, qui change l'image à
chaque push. Deux gestionnaires se contrediraient (OpenTofu voudrait remettre
l'ancienne image). On la fait donc **oublier** sans la détruire :

```hcl
removed {
  from = azurerm_container_group.sysinfo
  lifecycle { destroy = false }
}
```

`5 forgotten` : l'état est vide, le TD4 tourne comme avant.

### Une infra à part : `rg-iac`

Un groupe à elle, créé, modifié, puis détruit par OpenTofu : l'API signée de
la piste 4 (par digest) et un proxy Caddy.

```mermaid
flowchart LR
    NET["Internet<br/>port 80"] --> CADDY
    subgraph CG["groupe de conteneurs ACI = une petite VM (noyau 6.1 …-microsoft)"]
        CADDY["proxy : Caddy<br/>root, port 80"] -->|"localhost:8000"| API["api : node<br/>non root, port 8000"]
    end
```

Le chemin pour y arriver :

| Essai | Problème | Leçon |
|---|---|---|
| API sur le port 8000 | injoignable : le Wi-Fi bloque les ports non standards en sortie (8000, 8080 ; 80 passe) | tester le réseau avant d'accuser le cloud (`portquiz.net`) |
| `PORT=80` dans l'API | `listen EACCES` en boucle : l'image tourne en utilisateur `node`, seul root ouvre un port < 1024 | en local, Docker autorise les ports bas (`ip_unprivileged_port_start=0`), pas ACI |
| proxy Caddy à côté (comme un pod, piste 3) | destruction réussie, **création refusée** : mémoire `0.25` | le plan ne connaît pas les règles d'Azure (multiples de 0,1 Go) |
| mémoire `0.3` | ✅ HTTP 200 : `Alpine Linux v3.23, noyau 6.1.158.2-microsoft-standard, 0.8 Go vus` | |

La mémoire vue, **0,8 Go = 0,5 + 0,3**, est celle du groupe : ACI loge chaque
groupe dans une petite VM Hyper-V (piste 1 : isolation par le noyau entre
clients inconnus).

> [!warning] Le remplacement détruit d'abord
> Changer un port ou une variable d'un conteneur ACI **force son
> remplacement** (`-/+`). OpenTofu détruit l'ancien **puis** crée le nouveau :
> quand la création a échoué, il ne restait plus rien. `create_before_destroy`
> inverse l'ordre, mais le nouveau conteneur doit alors avoir un autre nom.

Dérive : une étiquette modifiée à la main (`az group update`) est vue au plan
(`~ "gere-par" = "portail" -> "opentofu"`) et remise à l'`apply`. Fin :
`tofu destroy`, `2 destroyed` en 43 s. Le TD4 n'a pas bougé.

---

## 4. L'état : le fichier le plus sensible du projet

`terraform.tfstate` est la mémoire d'OpenTofu : sans lui, il ne sait plus ce
qu'il a créé. Il contient **tout**, y compris ce que le code masque :

| Constat | Risque | Ce qu'on a fait |
|---|---|---|
| la **clé privée** d'admin du cluster, en clair | qui lit l'état administre le cluster | `chmod 600` |
| le fichier était lisible par tous (`-rw-r--r--`) | tout utilisateur de la machine | idem |
| `sensitive = true` sur la sortie `kubeconfig` | masque **l'écran**, pas le fichier | — |
| le fournisseur kind écrit aussi `iac-config` (le kubeconfig) à côté du code | **commité par erreur**, retiré avant tout push | `.gitignore`, commit corrigé |

En équipe, l'état se range dans un stockage partagé, chiffré et **verrouillé**
(un *backend* : compte de stockage Azure, S3…) pour que deux `apply` ne se
marchent pas dessus. OpenTofu sait aussi chiffrer l'état lui-même.

---

## 5. Chaîne d'approvisionnement (piste 4), ici aussi

- **Fournisseurs épinglés** (`version = "= 3.5.0"`) et d'au moins deux
  semaines ; empreintes dans `.terraform.lock.hcl`, commité.
- `hashicorp/*` : *signed* à l'installation. `tehcyx/kind` : **signature non
  vérifiée** (le registre n'a pas sa clé) : seule l'empreinte du fichier de
  verrouillage protège les installations suivantes.
- Images par digest : l'API (signée par la CI) et Caddy.

---

## 6. Les pièges rencontrés

| Symptôme | Cause | Leçon |
|---|---|---|
| ajouter un nœud au cluster : `apply` refuse, `dial tcp [::1]:80` | les fournisseurs kubernetes/helm tirent leurs identifiants d'un cluster qui serait remplacé : adresse inconnue, repli sur localhost | séparer **le cluster** et **son contenu** en deux configurations |
| la politique Kyverno ne passe pas par le fournisseur kubernetes | type ajouté par une CRD : il faudrait le cluster dès le plan | l'emballer dans un mini chart Helm local |
| plan d'import : `must be replaced` | champ absent côté Azure, valeur par défaut côté fournisseur | relire chaque plan ; `ignore_changes` |
| code généré invalide | génération expérimentale : champs vides | c'est un brouillon à réécrire |
| création refusée après destruction | règle d'Azure (mémoire) inconnue du plan | un plan valide n'est pas une garantie |
| API injoignable sur le port 8000 | réseau Wi-Fi filtrant | — |
| `listen EACCES` sur le port 80 | utilisateur non root | un proxy à côté, comme un pod |
| `docker run` de test bloqué 2 min | en local, le port 80 *fonctionne* (Docker autorise les ports bas) | `--sysctl net.ipv4.ip_unprivileged_port_start=1024` pour reproduire |

---

## 7. Reproduire

```sh
# Local (cluster kind « iac », API sur 127.0.0.1:8081)
cd local && tofu init && tofu apply
tofu output -raw kubeconfig > ~/.kube/iac && KUBECONFIG=~/.kube/iac kubectl get pods
# pause sans rien perdre (les nœuds sont des conteneurs) ; l'API revient ~20 s après le start
docker stop iac-control-plane iac-worker && docker start iac-control-plane iac-worker
tofu destroy

# Azure (après az login ; quelques centimes de l'heure tant qu'il tourne)
cd azure && export TF_VAR_abonnement=$(az account show --query id -o tsv)
tofu init && tofu apply      # rg-iac : API + proxy, ~1 min 30
curl "$(tofu output -raw adresse)"
tofu destroy
```

Outils : OpenTofu 1.13, fournisseurs kind 0.13.0, helm 3.3.0, kubernetes
3.5.0, azurerm 5.13.0 ; `az` 2.90.

---

## 8. Questions pour vérifier

<details><summary>1. Quelle différence entre un script de déploiement et du code OpenTofu ?</summary>
Le script décrit des étapes ; relancé, il échoue ou recrée. OpenTofu décrit un résultat, compare à la réalité et n'applique que l'écart : relancé sur une infra conforme, il ne fait rien.
</details>

<details><summary>2. À quoi sert l'état, et pourquoi est-il sensible ?</summary>
C'est la liste de ce qu'OpenTofu a créé, avec tous les attributs. Il contient des secrets en clair (ici, la clé privée d'admin du cluster), même ceux marqués sensitive dans le code. Il ne va jamais dans git et doit être protégé.
</details>

<details><summary>3. On modifie une ressource à la main : que se passe-t-il ?</summary>
Rien, jusqu'au prochain plan : OpenTofu relit la réalité, voit l'écart (la dérive) et propose de revenir au code. Il ne surveille pas en continu, contrairement à Kubernetes.
</details>

<details><summary>4. Pourquoi un pod supprimé n'apparaît-il pas dans le plan ?</summary>
OpenTofu gère le Deployment (« 3 réplicas »), pas les pods. C'est Kubernetes qui gère les pods et les a déjà recréés.
</details>

<details><summary>5. Que signifie « must be replaced », et pourquoi est-ce dangereux ?</summary>
Le changement ne peut pas se faire sur place : la ressource sera détruite puis recréée. Si la création échoue, il ne reste rien ; et sur un import mal relu, on détruit une ressource qui marchait.
</details>

<details><summary>6. Comment reprendre en code une infrastructure créée à la main ?</summary>
Avec des blocs import et tofu plan -generate-config-out : OpenTofu écrit un brouillon du code. On le nettoie, et on vise un plan « 0 to change, 0 to destroy » avant d'appliquer l'import.
</details>

<details><summary>7. Pourquoi avoir détaché l'infra du TD4 au lieu de la garder dans OpenTofu ?</summary>
Elle a déjà un gestionnaire (le workflow CD, qui change l'image à chaque push). Deux gestionnaires se contredisent : OpenTofu voudrait remettre l'ancienne image. Le bloc removed la retire de l'état sans la détruire.
</details>

<details><summary>8. Pourquoi l'API ne pouvait-elle pas écouter sur le port 80 dans ACI ?</summary>
Elle tourne en utilisateur non root, et Linux réserve les ports inférieurs à 1024 à root. Docker en local lève cette restriction, pas ACI. Solution : un proxy (root) dans le même groupe, qui relaie vers localhost:8000, comme un second conteneur dans un pod.
</details>

<details><summary>9. Le plan était valide et la création a échoué : comment est-ce possible ?</summary>
Le plan vérifie la syntaxe et les types ; les règles propres à Azure (mémoire en multiples de 0,1 Go) ne sont connues qu'au moment de l'appel à son API.
</details>
