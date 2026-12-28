# VPC and EKS cluster with Terraform

Base infrastructure for ML services on AWS, split into two independent Terraform configurations:

- `vpc/` creates the network with the official `terraform-aws-modules/vpc/aws` module.
- `eks/` creates the EKS cluster and two node groups with `terraform-aws-modules/eks/aws`. It reads the VPC outputs through `terraform_remote_state`.

## Structure

```
eks-vpc-cluster/
├── vpc/
│   ├── main.tf        # VPC, subnets, NAT gateway
│   ├── variables.tf
│   ├── outputs.tf     # vpc_id, public_subnets, private_subnets
│   ├── terraform.tf   # Terraform and provider versions
│   └── backend.tf     # S3 state: vpc/terraform.tfstate
├── eks/
│   ├── main.tf        # cluster, addons, node groups
│   ├── variables.tf
│   ├── outputs.tf
│   ├── terraform.tf
│   ├── backend.tf     # S3 state: eks/terraform.tfstate
│   └── data.tf        # terraform_remote_state of vpc/
├── screenshots/       # results of a real run
└── README.md
```

## What is created

| Resource | Configuration |
| --- | --- |
| Region | `us-east-2` |
| VPC | `10.0.0.0/16`, 3 availability zones, 3 public and 3 private subnets, 1 NAT gateway |
| EKS | `goit-mlops-eks`, Kubernetes 1.36, public API endpoint, nodes in private subnets |
| `cpu-nodes` | `t3.small`, 2 nodes, label `workload=cpu` |
| `gpu-nodes` | `t3.small`, 1 node, label `workload=gpu`, taint `nvidia.com/gpu=true:NoSchedule` |

### About `gpu-nodes`

GPU instances are expensive and are not available on the AWS Free plan, so this group simulates a GPU group on a small CPU instance. The isolation itself is real: because of the taint, ordinary pods run only on `cpu-nodes`. A GPU workload has to select the group and tolerate the taint:

```yaml
nodeSelector:
  workload: gpu
tolerations:
  - key: nvidia.com/gpu
    operator: Equal
    value: "true"
    effect: NoSchedule
```

For real GPUs, set `gpu_instance_types = ["g4dn.xlarge"]` and `gpu_ami_type = "AL2023_x86_64_NVIDIA"`, then install the NVIDIA device plugin.

## Requirements

- Terraform >= 1.11 (S3 state locking without DynamoDB)
- AWS CLI v2 and `kubectl`
- AWS credentials with permissions for VPC, EKS, EC2, IAM and S3. To use a named profile: `export AWS_PROFILE=<profile>`

## 1. Create the state bucket (once)

S3 bucket names are globally unique. To use another name, change it in `vpc/backend.tf`, `eks/backend.tf` and `eks/variables.tf` (`state_bucket`).

```bash
aws s3api create-bucket --bucket mlops-tfstate-spro77 --region us-east-2 \
  --create-bucket-configuration LocationConstraint=us-east-2
aws s3api put-bucket-versioning --bucket mlops-tfstate-spro77 \
  --versioning-configuration Status=Enabled
```

## 2. Create the infrastructure

The order matters: `eks/` reads the state that `vpc/` writes.

```bash
cd vpc
terraform init
terraform apply

cd ../eks
terraform init
terraform apply
```

Creating the cluster and the nodes usually takes 10-20 minutes.

VPC, 23 resources:

![terraform apply in vpc/](screenshots/01-vpc-apply.jpg)

EKS, 38 resources:

![terraform apply in eks/](screenshots/02-eks-apply.jpg)

## 3. Connect and check

```bash
aws eks --region us-east-2 update-kubeconfig --name goit-mlops-eks
kubectl get nodes -L workload
kubectl get pods -A -o wide
```

All nodes must be `Ready`. The CoreDNS pods run only on `cpu-nodes`, because they do not tolerate the GPU taint. The screenshot was taken with one node in `cpu-nodes`:

![kubectl get nodes](screenshots/03-kubectl-get-nodes.jpg)

## 4. Delete the resources

The cluster, the NAT gateway and the nodes are billed by the hour, so delete them after the check. EKS goes first because it uses the VPC:

```bash
cd eks
terraform destroy

cd ../vpc
terraform destroy
```

The state bucket is not managed by Terraform. It is versioned, so the simplest way to delete it is **Empty** and then **Delete** in the S3 console.
