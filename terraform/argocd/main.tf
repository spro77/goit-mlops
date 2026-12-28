resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.argocd_chart_version

  namespace        = var.namespace
  create_namespace = true

  values = [file("${path.module}/values/argocd-values.yaml")]

  wait    = true
  timeout = 600
}

# A separate release, because the ApplicationSet kind does not exist
# until the argo-cd chart has installed its CRDs.
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  namespace = var.namespace

  values = [
    templatefile("${path.module}/values/applicationset-values.yaml", {
      namespace = var.namespace
      repo_url  = var.gitops_repo_url
      revision  = var.gitops_revision
    })
  ]

  depends_on = [helm_release.argocd]
}
