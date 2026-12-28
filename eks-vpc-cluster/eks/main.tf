module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.31"

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version

  vpc_id     = data.terraform_remote_state.vpc.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.vpc.outputs.private_subnets

  # Public API endpoint, so that kubectl works from outside the VPC
  endpoint_public_access = true

  # Gives the identity that runs Terraform admin access to the cluster
  enable_cluster_creator_admin_permissions = true

  # Learning environment: no customer-managed KMS key and no control plane logs
  create_kms_key              = false
  encryption_config           = null
  enabled_log_types           = []
  create_cloudwatch_log_group = false

  # Do not move to paid extended support when standard support ends
  upgrade_policy = {
    support_type = "STANDARD"
  }

  addons = {
    # Nodes become Ready only after the CNI is installed
    vpc-cni = {
      before_compute = true
    }
    kube-proxy = {}
    coredns    = {}
  }

  eks_managed_node_groups = {
    cpu-nodes = {
      use_name_prefix = false
      ami_type        = "AL2023_x86_64_STANDARD"
      instance_types  = var.cpu_instance_types

      min_size     = 1
      max_size     = 3
      desired_size = var.cpu_desired_size

      labels = {
        workload = "cpu"
      }
    }

    # Simulates a GPU group on a small CPU instance, see README.md
    gpu-nodes = {
      use_name_prefix = false
      ami_type        = var.gpu_ami_type
      instance_types  = var.gpu_instance_types

      min_size     = 1
      max_size     = 2
      desired_size = 1

      labels = {
        workload = "gpu"
      }

      # Only pods that tolerate this taint can run here
      taints = {
        gpu = {
          key    = "nvidia.com/gpu"
          value  = "true"
          effect = "NO_SCHEDULE"
        }
      }
    }
  }
}
