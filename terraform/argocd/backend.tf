# Backend blocks cannot use variables. The bucket is shared with eks-vpc-cluster/.
terraform {
  backend "s3" {
    bucket       = "mlops-tfstate-spro77"
    key          = "argocd/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
