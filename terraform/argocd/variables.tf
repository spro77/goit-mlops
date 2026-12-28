variable "region" {
  description = "AWS region of the cluster and the state bucket"
  type        = string
  default     = "us-east-2"
}

variable "state_bucket" {
  description = "S3 bucket that stores the EKS state"
  type        = string
  default     = "mlops-tfstate-spro77"
}

variable "eks_state_key" {
  description = "Key of the EKS state in the bucket"
  type        = string
  default     = "eks/terraform.tfstate"
}

variable "namespace" {
  description = "Namespace for Argo CD"
  type        = string
  default     = "infra-tools"
}

variable "argocd_chart_version" {
  description = "Version of the argo-cd Helm chart"
  type        = string
  default     = "10.20.14"
}

variable "argocd_apps_chart_version" {
  description = "Version of the argocd-apps Helm chart"
  type        = string
  default     = "2.0.10"
}

variable "gitops_repo_url" {
  description = "Git repository with the Kubernetes manifests"
  type        = string
  default     = "https://github.com/spro77/goit-argo.git"
}

variable "gitops_revision" {
  description = "Branch, tag or commit tracked by Argo CD"
  type        = string
  default     = "main"
}
