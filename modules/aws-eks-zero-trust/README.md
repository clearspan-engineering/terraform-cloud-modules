# AWS EKS Zero-Trust Foundation Module (`aws-eks-zero-trust`)

Security-hardened Amazon EKS + Cilium eBPF + Karpenter v1 foundation module graduating Clearspan Engineering's `tofu-eks-zero-trust` blueprint for production deployments.

## What This Module Provisions

- **Customer-Managed KMS Key (`aws_kms_key.eks`)**: Automatic annual key rotation enabled, encrypting EKS Kubernetes secrets, CloudWatch control-plane logs, system node EBS root volumes, and the Karpenter interruption SQS queue.
- **Zero-Trust EKS Control Plane (`aws_eks_cluster.this`)**:
  - Private API endpoint enforced by default (`endpoint_private_access = true`, `endpoint_public_access = false`) with input validation rejecting `0.0.0.0/0`.
  - All 5 control-plane audit/diagnostic log streams (`api`, `audit`, `authenticator`, `controllerManager`, `scheduler`) shipped to a KMS-encrypted CloudWatch Log Group with 90-day default retention.
  - `authentication_mode = "API"` with explicit `aws_eks_access_entry` bindings (no legacy `aws-auth` ConfigMap).
  - `bootstrap_self_managed_addons = false` and `enable_cilium_kube_proxy_replacement = true` (skips `kube-proxy` add-on for Cilium eBPF kube-proxy replacement; installs `coredns` and `eks-pod-identity-agent`).
- **Hardened System Managed Node Group**: Minimal On-Demand pool for CoreDNS, Cilium, and Karpenter controllers using an `aws_launch_template` that enforces **IMDSv2** (`http_tokens = "required"`, `http_put_response_hop_limit = 1`), KMS-encrypted `gp3` EBS volumes, and `CriticalAddonsOnly=true:NO_SCHEDULE` tainting.
- **Karpenter v1 Infrastructure**:
  - KMS-encrypted SQS interruption queue with TLS-only queue policy.
  - EventBridge rules for Spot Interruption Warning, Rebalance Recommendation, EC2 Instance State-change, and AWS Health scheduled change events.
  - Dedicated Karpenter Node IAM role + instance profile + `EC2_LINUX` EKS Access Entry.
  - Least-privilege Karpenter Controller IAM role bound via **EKS Pod Identity** (`aws_eks_pod_identity_association`) with ARN- and cluster-tag-scoped permissions and zero action wildcards.

## Security & Compliance Posture

| Trivy / Checkov Control | Implementation |
| --- | --- |
| `AVD-AWS-0038` (Control plane logging) | All 5 log streams enabled (`api`, `audit`, `authenticator`, `controllerManager`, `scheduler`) |
| `AVD-AWS-0039` (Secrets encryption) | KMS CMK envelope encryption enabled for `secrets` |
| `AVD-AWS-0040` / `AVD-AWS-0041` (Endpoint exposure) | Private-only default; `0.0.0.0/0` rejected by variable validation |
| `AVD-AWS-0065` (KMS rotation) | `enable_key_rotation = true` on `aws_kms_key.eks` |
| `AVD-AWS-0017` (Log group encryption) | CloudWatch Log Group encrypted with `aws_kms_key.eks.arn` |
| `AVD-AWS-0096` (SQS encryption) | Karpenter SQS queue encrypted with `aws_kms_key.eks.arn` |
| `AVD-AWS-0130` (IMDSv2) | `http_tokens = "required"`, `http_put_response_hop_limit = 1` |
| `AVD-AWS-0131` (EBS encryption) | Root `gp3` EBS volume encrypted with KMS CMK |

## Usage

```hcl
module "eks_zero_trust" {
  source = "git::https://github.com/clearspan-engineering/terraform-cloud-modules.git//modules/aws-eks-zero-trust?ref=v1.0.0"

  cluster_name                         = "clearspan-prod-eks"
  environment                          = "prod"
  cost_center                          = "cc-4100-kubernetes"
  team                                 = "platform-engineering"
  kubernetes_version                   = "1.31"
  private_subnet_ids                   = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  enable_public_endpoint               = false
  enable_cilium_kube_proxy_replacement = true
}
```

See [examples/production/main.tf](examples/production/main.tf) for a complete example.

## Requirements

| Name | Version |
| --- | --- |
| `terraform` | `>= 1.5.7` |
| `hashicorp/aws` | `>= 5.60, < 6.0` |

## Key Inputs

| Name | Description | Type | Default | Required |
| --- | --- | --- | --- | --- |
| `cluster_name` | EKS cluster name | `string` | n/a | yes |
| `environment` | Environment (`dev`, `staging`, `prod`, `sandbox`) | `string` | n/a | yes |
| `cost_center` | Mandatory FinOps cost center tag | `string` | n/a | yes |
| `team` | Mandatory owning team tag | `string` | n/a | yes |
| `private_subnet_ids` | At least 2 private VPC subnets across AZs | `list(string)` | n/a | yes |
| `kubernetes_version` | EKS Kubernetes minor version (`1.29`–`1.33`) | `string` | `"1.31"` | no |
| `enable_public_endpoint` | Enable public API server endpoint | `bool` | `false` | no |
| `public_access_cidrs` | Allowed IPv4 CIDRs when public endpoint is enabled (never `0.0.0.0/0`) | `list(string)` | `[]` | no |
| `enable_cilium_kube_proxy_replacement` | Skip `kube-proxy` add-on for Cilium eBPF replacement | `bool` | `true` | no |
| `log_retention_days` | CloudWatch Logs retention period in days | `number` | `90` | no |
| `system_node_instance_types` | EC2 instance types for the system node group | `list(string)` | `["m7i.large"]` | no |
| `karpenter_namespace` | Namespace for Karpenter Pod Identity association | `string` | `"karpenter"` | no |
| `karpenter_service_account` | ServiceAccount name for Karpenter Pod Identity association | `string` | `"karpenter"` | no |

## Outputs

| Name | Description |
| --- | --- |
| `cluster_name` | Provisioned EKS cluster name |
| `cluster_arn` | Provisioned EKS cluster ARN |
| `cluster_endpoint` | Kubernetes API server endpoint URL |
| `cluster_certificate_authority_data` | Base64-encoded cluster CA certificate |
| `cluster_security_group_id` | EKS-managed cluster security group ID |
| `kms_key_arn` | Cluster KMS CMK ARN |
| `cloudwatch_log_group_name` | Control-plane CloudWatch log group name |
| `system_node_group_arn` | Hardened system node group ARN |
| `karpenter_interruption_queue_name` | Karpenter SQS interruption queue name |
| `karpenter_interruption_queue_arn` | Karpenter SQS interruption queue ARN |
| `karpenter_node_role_name` | Karpenter node IAM role name |
| `karpenter_node_role_arn` | Karpenter node IAM role ARN |
| `karpenter_node_instance_profile_name` | Karpenter node IAM instance profile name |
| `karpenter_controller_role_arn` | Karpenter controller IAM role ARN |

## Verification

```bash
terraform init -backend=false
terraform validate
terraform test
```
