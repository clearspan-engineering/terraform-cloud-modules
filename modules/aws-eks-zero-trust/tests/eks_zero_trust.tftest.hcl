mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:root"
      user_id    = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }

  mock_data "aws_region" {
    defaults = {
      name = "us-east-1"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000001"
      key_id = "00000000-0000-0000-0000-000000000001"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/clearspan-prod-eks-mock"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/clearspan-prod-eks-karpenter"
    }
  }

  mock_resource "aws_sqs_queue" {
    defaults = {
      arn = "arn:aws:sqs:us-east-1:123456789012:clearspan-prod-eks-karpenter-interruption"
      id  = "https://sqs.us-east-1.amazonaws.com/123456789012/clearspan-prod-eks-karpenter-interruption"
      url = "https://sqs.us-east-1.amazonaws.com/123456789012/clearspan-prod-eks-karpenter-interruption"
    }
  }

  mock_resource "aws_eks_cluster" {
    defaults = {
      arn      = "arn:aws:eks:us-east-1:123456789012:cluster/clearspan-prod-eks"
      endpoint = "https://00000000000000000000000000000001.gr7.us-east-1.eks.amazonaws.com"
      certificate_authority = [
        {
          data = "LS0tLS1CRUdJTiBDRVJUSUZJQ0FURS0tLS0tCg=="
        }
      ]
    }
  }

  mock_resource "aws_launch_template" {
    defaults = {
      id             = "lt-0123456789abcdef0"
      latest_version = 1
    }
  }
}

variables {
  cluster_name       = "clearspan-prod-eks"
  environment        = "prod"
  cost_center        = "cc-4100-kubernetes"
  team               = "platform-engineering"
  kubernetes_version = "1.31"
  private_subnet_ids = [
    "subnet-0123456789abcdef0",
    "subnet-0123456789abcdef1",
  ]
}

run "apply_zero_trust_defaults" {
  command = apply

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_private_access == true && aws_eks_cluster.this.vpc_config[0].endpoint_public_access == false
    error_message = "EKS cluster must enforce private-only endpoint access by default."
  }

  assert {
    condition     = length(aws_eks_cluster.this.enabled_cluster_log_types) == 5 && contains(aws_eks_cluster.this.enabled_cluster_log_types, "audit") && contains(aws_eks_cluster.this.enabled_cluster_log_types, "authenticator")
    error_message = "All 5 EKS control-plane log streams (api, audit, authenticator, controllerManager, scheduler) must be enabled."
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].authentication_mode == "API"
    error_message = "EKS cluster must use API authentication mode."
  }

  assert {
    condition     = aws_eks_cluster.this.bootstrap_self_managed_addons == false
    error_message = "bootstrap_self_managed_addons must be false for clean Cilium eBPF addon lifecycle."
  }

  assert {
    condition     = aws_kms_key.eks.enable_key_rotation == true
    error_message = "Cluster KMS key must enable automatic annual key rotation."
  }

  assert {
    condition     = aws_eks_cluster.this.encryption_config[0].provider[0].key_arn == "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000001"
    error_message = "EKS secrets envelope encryption must reference the cluster KMS CMK."
  }

  assert {
    condition     = aws_cloudwatch_log_group.eks.retention_in_days == 90 && aws_cloudwatch_log_group.eks.kms_key_id == "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000001"
    error_message = "EKS CloudWatch log group must default to 90-day retention and KMS CMK encryption."
  }

  assert {
    condition     = aws_launch_template.system_nodes.metadata_options[0].http_tokens == "required" && aws_launch_template.system_nodes.metadata_options[0].http_put_response_hop_limit == 1
    error_message = "System node launch template must enforce IMDSv2 with hop limit 1."
  }

  assert {
    condition     = aws_launch_template.system_nodes.block_device_mappings[0].ebs[0].encrypted == "true"
    error_message = "System node root EBS volume must be encrypted."
  }

  assert {
    condition     = length(aws_eks_addon.kube_proxy) == 0
    error_message = "kube-proxy add-on must be skipped when enable_cilium_kube_proxy_replacement is true."
  }

  assert {
    condition     = aws_sqs_queue.karpenter_interruption.kms_master_key_id == "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000001"
    error_message = "Karpenter interruption SQS queue must be encrypted with the cluster KMS CMK."
  }

  assert {
    condition     = length(aws_cloudwatch_event_rule.karpenter) == 4
    error_message = "Expected 4 EventBridge interruption rules for Karpenter v1."
  }

  assert {
    condition     = aws_eks_pod_identity_association.karpenter_controller.namespace == "karpenter" && aws_eks_pod_identity_association.karpenter_controller.service_account == "karpenter"
    error_message = "Expected EKS Pod Identity association for Karpenter v1 controller."
  }
}

run "plan_kube_proxy_enabled_when_cilium_replacement_disabled" {
  command = plan

  variables {
    enable_cilium_kube_proxy_replacement = false
    enable_public_endpoint               = true
    public_access_cidrs                  = ["203.0.113.0/24"]
  }

  assert {
    condition     = length(aws_eks_addon.kube_proxy) == 1
    error_message = "kube-proxy add-on should be provisioned when enable_cilium_kube_proxy_replacement is false."
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_public_access == true
    error_message = "Public endpoint should be enabled when explicitly configured with restricted CIDRs."
  }
}

run "reject_open_public_cidr" {
  command = plan

  variables {
    enable_public_endpoint = true
    public_access_cidrs    = ["0.0.0.0/0"]
  }

  expect_failures = [
    var.public_access_cidrs,
  ]
}

run "reject_public_endpoint_without_cidrs" {
  command = plan

  variables {
    enable_public_endpoint = true
    public_access_cidrs    = []
  }

  expect_failures = [
    aws_eks_cluster.this,
  ]
}

run "reject_invalid_environment" {
  command = plan

  variables {
    environment = "production"
  }

  expect_failures = [
    var.environment,
  ]
}
