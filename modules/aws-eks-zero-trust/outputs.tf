output "cluster_name" {
  description = "Name of the provisioned Amazon EKS cluster."
  value       = aws_eks_cluster.this.name
}

output "cluster_arn" {
  description = "ARN of the provisioned Amazon EKS cluster."
  value       = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  description = "Kubernetes API server endpoint URL."
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data required to communicate with the EKS API server."
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

output "cluster_security_group_id" {
  description = "EKS-managed cluster security group ID."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "kms_key_arn" {
  description = "ARN of the customer-managed KMS key encrypting EKS secrets, CloudWatch Logs, EBS root volumes, and Karpenter SQS."
  value       = aws_kms_key.eks.arn
}

output "cloudwatch_log_group_name" {
  description = "Name of the KMS-encrypted CloudWatch Logs group capturing all 5 EKS control-plane log streams."
  value       = aws_cloudwatch_log_group.eks.name
}

output "system_node_group_arn" {
  description = "ARN of the hardened system/controller EKS managed node group."
  value       = aws_eks_node_group.system.arn
}

output "karpenter_interruption_queue_name" {
  description = "Name of the KMS-encrypted SQS interruption queue consumed by Karpenter v1."
  value       = aws_sqs_queue.karpenter_interruption.name
}

output "karpenter_interruption_queue_arn" {
  description = "ARN of the KMS-encrypted SQS interruption queue consumed by Karpenter v1."
  value       = aws_sqs_queue.karpenter_interruption.arn
}

output "karpenter_node_role_name" {
  description = "IAM role name assigned to EC2 nodes provisioned by Karpenter v1 (EC2NodeClass spec.role)."
  value       = aws_iam_role.karpenter_node.name
}

output "karpenter_node_role_arn" {
  description = "IAM role ARN assigned to EC2 nodes provisioned by Karpenter v1."
  value       = aws_iam_role.karpenter_node.arn
}

output "karpenter_node_instance_profile_name" {
  description = "IAM instance profile name associated with the Karpenter node role."
  value       = aws_iam_instance_profile.karpenter_node.name
}

output "karpenter_controller_role_arn" {
  description = "Least-privilege IAM role ARN bound to the Karpenter v1 controller via EKS Pod Identity."
  value       = aws_iam_role.karpenter_controller.arn
}
