terraform {
  required_version = ">= 1.5.7"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.60, < 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

module "eks_zero_trust" {
  source = "../../"

  cluster_name                         = "clearspan-prod-eks"
  environment                          = "prod"
  cost_center                          = "cc-4100-kubernetes"
  team                                 = "platform-engineering"
  kubernetes_version                   = "1.31"
  private_subnet_ids                   = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1", "subnet-0123456789abcdef2"]
  enable_public_endpoint               = false
  enable_cilium_kube_proxy_replacement = true
  log_retention_days                   = 90
  system_node_instance_types           = ["m7i.large"]
  system_node_desired_size             = 2
  system_node_min_size                 = 2
  system_node_max_size                 = 4

  cluster_admin_principal_arns = {
    platform_sre = "arn:aws:iam::123456789012:role/PlatformSREAdmin"
  }
}

output "cluster_name" {
  description = "Provisioned EKS cluster name."
  value       = module.eks_zero_trust.cluster_name
}

output "karpenter_interruption_queue_name" {
  description = "Karpenter v1 SQS interruption queue name."
  value       = module.eks_zero_trust.karpenter_interruption_queue_name
}

output "karpenter_controller_role_arn" {
  description = "Karpenter v1 controller IAM role ARN."
  value       = module.eks_zero_trust.karpenter_controller_role_arn
}
