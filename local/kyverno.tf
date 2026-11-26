# Kyverno et la politique « images signées par la CI » (piste 3, étape 6).
resource "helm_release" "kyverno" {
  name             = "kyverno"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  version          = "3.9.2"
  namespace        = "kyverno"
  create_namespace = true
  wait             = true
  timeout          = 600
  values           = [file("${path.module}/../../orchestration/k8s/kyverno-values.yaml")]
}

# La politique est un objet d'un type ajouté par Kyverno (une CRD). Le
# fournisseur kubernetes voudrait vérifier ce type dès le « plan », avant même
# que le cluster existe : on l'emballe dans un mini chart Helm local, que Helm
# n'installe qu'au moment de l'« apply ».
resource "helm_release" "politique" {
  name       = "politique-signature"
  chart      = "${path.module}/politique"
  namespace  = "kyverno"
  depends_on = [helm_release.kyverno]
}
