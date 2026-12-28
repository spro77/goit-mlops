output "namespace" {
  description = "Namespace of Argo CD"
  value       = helm_release.argocd.namespace
}

output "argocd_version" {
  description = "Argo CD version"
  value       = helm_release.argocd.metadata.app_version
}

output "gitops_repo_url" {
  description = "Repository tracked by the ApplicationSet"
  value       = var.gitops_repo_url
}

output "admin_password_command" {
  description = "Command that prints the initial admin password"
  value       = "kubectl -n ${helm_release.argocd.namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}

output "port_forward_command" {
  description = "Command that opens the Argo CD UI on http://localhost:8080"
  value       = "kubectl -n ${helm_release.argocd.namespace} port-forward svc/argocd-server 8080:80"
}
