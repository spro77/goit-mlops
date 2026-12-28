variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-2"
}

variable "state_bucket" {
  description = "S3 bucket that stores the VPC state"
  type        = string
  default     = "mlops-tfstate-spro77"
}

variable "state_region" {
  description = "Region of the state bucket"
  type        = string
  default     = "us-east-2"
}

variable "vpc_state_key" {
  description = "Key of the VPC state in the bucket"
  type        = string
  default     = "vpc/terraform.tfstate"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "goit-mlops-eks"
}

variable "kubernetes_version" {
  description = "Kubernetes version; keep it in EKS standard support, extended support costs more"
  type        = string
  default     = "1.36"
}

variable "cpu_instance_types" {
  description = "Instance types of the cpu-nodes group"
  type        = list(string)
  default     = ["t3.small"]
}

variable "cpu_desired_size" {
  description = "Initial number of cpu-nodes; one t3.small runs at most 11 pods, too few for Argo CD and the demo app"
  type        = number
  default     = 2
}

variable "gpu_instance_types" {
  description = "Instance types of the gpu-nodes group; use g4dn.xlarge or similar for real GPUs"
  type        = list(string)
  default     = ["t3.small"]
}

variable "gpu_ami_type" {
  description = "AMI type of the gpu-nodes group; use AL2023_x86_64_NVIDIA for real GPUs"
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default = {
    Project   = "goit-mlops"
    ManagedBy = "terraform"
  }
}
