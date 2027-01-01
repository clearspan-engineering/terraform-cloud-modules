variable "cluster_name" {
  description = "Name of the zero-trust Amazon EKS cluster."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{1,62}$", var.cluster_name))
    error_message = "cluster_name must be 2-63 alphanumeric or hyphen characters starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment used for FinOps cost allocation tags."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod", "sandbox"], var.environment)
    error_message = "environment must be one of: dev, staging, prod, sandbox."
  }
}

variable "cost_center" {
  description = "FinOps cost center identifier applied as a mandatory tag across all AWS resources."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,62}$", var.cost_center))
    error_message = "cost_center must be 2-63 lowercase alphanumeric characters, hyphens, or underscores."
  }
}

variable "team" {
  description = "Owning engineering team tag applied across all AWS resources."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,62}$", var.team))
    error_message = "team must be 2-63 lowercase alphanumeric characters, hyphens, or underscores."
  }
}

variable "additional_tags" {
  description = "Additional AWS resource tags merged onto all taggable resources."
  type        = map(string)
  default     = {}
}

variable "kubernetes_version" {
  description = "Amazon EKS Kubernetes minor version (e.g. 1.31)."
  type        = string
  default     = "1.31"

  validation {
    condition     = can(regex("^1\\.(29|30|31|32|33)$", var.kubernetes_version))
    error_message = "kubernetes_version must be a supported EKS minor version between 1.29 and 1.33."
  }
}

variable "private_subnet_ids" {
  description = "List of at least two private VPC subnet IDs across multiple Availability Zones for the EKS control plane and system node group."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "private_subnet_ids must include at least 2 private subnets across separate Availability Zones."
  }
}

variable "additional_cluster_security_group_ids" {
  description = "Optional additional VPC security group IDs attached to the EKS cluster ENIs."
  type        = list(string)
  default     = []
}

variable "enable_public_endpoint" {
  description = "Enable the public Kubernetes API server endpoint. Defaults to false for zero-trust private-only control plane access."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "Restricted IPv4 CIDR blocks allowed to reach the public EKS API endpoint when enable_public_endpoint is true. Must never contain 0.0.0.0/0."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.public_access_cidrs :
      can(cidrhost(cidr, 0)) && cidr != "0.0.0.0/0"
    ])
    error_message = "Every entry in public_access_cidrs must be a valid CIDR block and must never be 0.0.0.0/0."
  }
}

variable "bootstrap_cluster_creator_admin_permissions" {
  description = "Grant EKS cluster admin permissions to the IAM principal creating the cluster. Defaults to false in favor of explicit cluster_admin_principal_arns."
  type        = bool
  default     = false
}

variable "cluster_admin_principal_arns" {
  description = "Optional map of logical names to IAM role/user ARNs granted AmazonEKSClusterAdminPolicy via EKS Access Entries (API authentication mode)."
  type        = map(string)
  default     = {}
}

variable "enable_cilium_kube_proxy_replacement" {
  description = "Skip installing the AWS kube-proxy EKS add-on so Cilium eBPF runs in kube-proxy replacement mode."
  type        = bool
  default     = true
}

variable "coredns_addon_version" {
  description = "Optional explicit version for the coredns EKS managed add-on."
  type        = string
  default     = null
}

variable "pod_identity_addon_version" {
  description = "Optional explicit version for the eks-pod-identity-agent EKS managed add-on."
  type        = string
  default     = null
}

variable "kube_proxy_addon_version" {
  description = "Optional explicit version for the kube-proxy EKS managed add-on (only used when enable_cilium_kube_proxy_replacement is false)."
  type        = string
  default     = null
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days for the EKS control-plane log group."
  type        = number
  default     = 90

  validation {
    condition     = contains([7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch Logs retention period (>= 7 days)."
  }
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period in days before scheduled deletion of the cluster KMS customer-managed key."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30
    error_message = "kms_deletion_window_in_days must be between 7 and 30 days."
  }
}

variable "system_node_instance_types" {
  description = "EC2 instance types for the minimal system/controller EKS managed node group (CoreDNS, Cilium, Karpenter)."
  type        = list(string)
  default     = ["m7i.large"]

  validation {
    condition     = length(var.system_node_instance_types) >= 1
    error_message = "system_node_instance_types must contain at least one EC2 instance type."
  }
}

variable "system_node_ami_type" {
  description = "EKS managed node group AMI type for the system pool."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "system_node_disk_size_gb" {
  description = "Encrypted gp3 root EBS volume size in GiB for system node group instances."
  type        = number
  default     = 50

  validation {
    condition     = var.system_node_disk_size_gb >= 20 && var.system_node_disk_size_gb <= 1000
    error_message = "system_node_disk_size_gb must be between 20 and 1000 GiB."
  }
}

variable "system_node_desired_size" {
  description = "Desired number of nodes in the system/controller managed node group."
  type        = number
  default     = 2

  validation {
    condition     = var.system_node_desired_size >= 1
    error_message = "system_node_desired_size must be at least 1."
  }
}

variable "system_node_min_size" {
  description = "Minimum number of nodes in the system/controller managed node group."
  type        = number
  default     = 2

  validation {
    condition     = var.system_node_min_size >= 1
    error_message = "system_node_min_size must be at least 1."
  }
}

variable "system_node_max_size" {
  description = "Maximum number of nodes in the system/controller managed node group."
  type        = number
  default     = 4

  validation {
    condition     = var.system_node_max_size >= 1
    error_message = "system_node_max_size must be at least 1."
  }
}

variable "taint_system_nodes" {
  description = "Apply the CriticalAddonsOnly=true:NO_SCHEDULE taint to the system node group so application workloads schedule onto Karpenter-managed nodes."
  type        = bool
  default     = true
}

variable "enable_ssm_node_access" {
  description = "Attach AmazonSSMManagedInstanceCore to system and Karpenter node IAM roles for break-glass Session Manager access without SSH."
  type        = bool
  default     = false
}

variable "karpenter_namespace" {
  description = "Kubernetes namespace where the Karpenter v1 controller runs for EKS Pod Identity association."
  type        = string
  default     = "karpenter"
}

variable "karpenter_service_account" {
  description = "Kubernetes ServiceAccount name used by the Karpenter v1 controller for EKS Pod Identity association."
  type        = string
  default     = "karpenter"
}
