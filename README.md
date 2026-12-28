# Lesson 7: Argo CD with Terraform and GitOps

Argo CD is installed in the EKS cluster with Terraform and deploys everything that is pushed to a separate Git repository.

- **GitOps repository** with the `namespace/*` structure: <https://github.com/spro77/goit-argo>
- **Branch of this homework:** <https://github.com/spro77/goit-mlops/tree/lesson-7>

## How it works

1. `terraform/argocd` installs the `argo-cd` Helm chart into the `infra-tools` namespace.
2. A second Helm release, `argocd-apps`, creates the ApplicationSet. It is separate because the `ApplicationSet` kind exists only after the first chart has installed its CRDs.
3. The ApplicationSet creates one Argo CD Application for each `namespace/<name>` directory in `goit-argo`.
4. After a `git push`, Argo CD applies the change to the cluster. It checks Git every 60 seconds.

## Structure

```
├── eks-vpc-cluster/                    # VPC and EKS from lesson 5
└── terraform/
    └── argocd/
        ├── main.tf                     # helm_release: argo-cd and argocd-apps
        ├── variables.tf
        ├── provider.tf                 # AWS and Helm providers, EKS remote state
        ├── outputs.tf
        ├── terraform.tf
        ├── backend.tf                  # S3 state: argocd/terraform.tfstate
        ├── screenshots/                # results of a real run
        └── values/
            ├── argocd-values.yaml      # service, extraArgs, RBAC, timeouts
            └── applicationset-values.yaml
```

## Requirements

- Terraform >= 1.11, AWS CLI v2, `kubectl`
- AWS credentials with permissions for VPC, EKS, EC2, IAM and S3
- The state bucket and the EKS cluster from [eks-vpc-cluster](eks-vpc-cluster/README.md). Compared to lesson 5, `cpu-nodes` has 2 nodes, because one `t3.small` cannot run all the pods.

Connect to the cluster:

```bash
aws eks --region us-east-2 update-kubeconfig --name goit-mlops-eks
kubectl get nodes
```

## 1. Install Argo CD

```bash
cd terraform/argocd
terraform init
terraform apply
```

![terraform apply](terraform/argocd/screenshots/01-terraform-apply.jpg)

## 2. Check Argo CD

```bash
kubectl get pods -n infra-tools
```

All `argocd-*` pods must be `Running`.

## 3. Open the Argo CD UI

```bash
kubectl -n infra-tools port-forward svc/argocd-server 8080:80
```

Open <http://localhost:8080>. The login is `admin`. This command prints the password:

```bash
kubectl -n infra-tools get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

## 4. Check the ApplicationSet

```bash
kubectl get applicationsets -n infra-tools
kubectl get applications -n infra-tools
```

Two Applications, `application` and `infra-tools`, must be `Synced` and `Healthy`.

This is the state before the demo application was pushed. The `application` namespace exists but is still empty:

![Argo CD pods and Applications](terraform/argocd/screenshots/02-argocd-pods.jpg)

If an Application is not, look at its conditions and events:

```bash
kubectl -n infra-tools describe application <name>
kubectl -n infra-tools logs deploy/argocd-applicationset-controller
```

## 5. Check the demo application

```bash
kubectl get deploy -n application
kubectl get pods -n application
kubectl -n application port-forward deployment/demo-nginx 8081:80
```

Open <http://localhost:8081>, or run `curl http://localhost:8081`. The Nginx welcome page means that the application works.

## 6. Check GitOps

Change a manifest in `goit-argo`, for example `replicas` in `namespace/application/demo-nginx.yaml`, then commit and push it. Watch the cluster follow Git:

```bash
kubectl get deploy -n application -w
```

The demo application was deployed this way. `demo-nginx.yaml` was pushed after Argo CD was already running, and no `kubectl apply` was used. The revision synced by Argo CD is the same commit that is in `main`:

![Demo application deployed after git push](terraform/argocd/screenshots/03-gitops-deploy.jpg)

## 7. Delete the resources

The cluster is billed by the hour. Delete everything in reverse order:

```bash
cd terraform/argocd && terraform destroy
cd ../../eks-vpc-cluster/eks && terraform destroy
cd ../vpc && terraform destroy
```

The S3 state bucket is not managed by Terraform and can stay for the next lesson.
