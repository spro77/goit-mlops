# Backend blocks cannot use variables. If you change the bucket or the region,
# update vpc/backend.tf and variables.tf as well.
terraform {
  backend "s3" {
    bucket       = "mlops-tfstate-spro77"
    key          = "eks/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
