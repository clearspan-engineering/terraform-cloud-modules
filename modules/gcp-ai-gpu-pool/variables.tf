variable "project_id" {
  type        = string
  description = "GCP project ID hosting the GKE cluster, GPU node pools, model cache bucket, and service accounts."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 lowercase letters, digits, or hyphens, starting with a letter)."
  }
}

variable "project_number" {
  type        = string
  description = "Optional GCP project number used in Cloud Billing budget filters (defaults to project_id when null)."
  default     = null

  validation {
    condition     = var.project_number == null || can(regex("^[0-9]+$", var.project_number))
    error_message = "project_number must be null or a numeric GCP project number."
  }
}

variable "cluster_name" {
  type        = string
  description = "Name of the existing GKE cluster to attach the GPU node pool(s) to."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,38}[a-z0-9]$", var.cluster_name))
    error_message = "cluster_name must be a valid GKE cluster name."
  }
}

variable "location" {
  type        = string
  description = "GCP region or zone of the target GKE cluster."

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must be a non-empty GCP region or zone."
  }
}

variable "pool_name" {
  type        = string
  description = "Base name for the primary GPU node pool and associated IAM/GCS resources."
  default     = "ai-gpu"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}[a-z0-9]$", var.pool_name))
    error_message = "pool_name must be 3-32 lowercase alphanumeric characters or hyphens, starting with a letter."
  }
}

variable "gpu_preset" {
  type        = string
  description = "Pre-validated GPU hardware preset (l4-1x, l4-4x, l40s-1x, a100-80gb-1x, or h100-80gb-1x)."
  default     = "l4-1x"

  validation {
    condition     = contains(["l4-1x", "l4-4x", "l40s-1x", "a100-80gb-1x", "h100-80gb-1x"], var.gpu_preset)
    error_message = "gpu_preset must be one of: l4-1x, l4-4x, l40s-1x, a100-80gb-1x, h100-80gb-1x."
  }
}

variable "gpu_driver_version" {
  type        = string
  description = "GKE automatic NVIDIA GPU driver installation mode (DEFAULT, LATEST, or INSTALLATION_DISABLED)."
  default     = "DEFAULT"

  validation {
    condition     = contains(["DEFAULT", "LATEST", "INSTALLATION_DISABLED"], var.gpu_driver_version)
    error_message = "gpu_driver_version must be one of: DEFAULT, LATEST, INSTALLATION_DISABLED."
  }
}

variable "gpu_sharing_strategy" {
  type        = string
  description = "GPU sharing strategy for multi-tenant inference (NONE, TIME_SHARING, or MPS)."
  default     = "NONE"

  validation {
    condition     = contains(["NONE", "TIME_SHARING", "MPS"], var.gpu_sharing_strategy)
    error_message = "gpu_sharing_strategy must be one of: NONE, TIME_SHARING, MPS."
  }
}

variable "max_shared_clients_per_gpu" {
  type        = number
  description = "Maximum number of containers sharing a single GPU when gpu_sharing_strategy is TIME_SHARING or MPS."
  default     = 2

  validation {
    condition     = var.max_shared_clients_per_gpu >= 2 && var.max_shared_clients_per_gpu <= 48
    error_message = "max_shared_clients_per_gpu must be between 2 and 48."
  }
}

variable "mig_partition_size" {
  type        = string
  description = "Optional NVIDIA Multi-Instance GPU (MIG) partition profile for A100/H100 GPUs (for example, 1g.10gb, 3g.40gb, or 7g.80gb)."
  default     = null

  validation {
    condition     = var.mig_partition_size == null || can(regex("^[1-7]g\\.[0-9]+gb$", var.mig_partition_size))
    error_message = "mig_partition_size must be null or a valid NVIDIA MIG profile (for example, 1g.10gb or 3g.40gb)."
  }
}

variable "min_node_count" {
  type        = number
  description = "Minimum node count per zone for the primary On-Demand GPU node pool (0 enables scale-to-zero)."
  default     = 0

  validation {
    condition     = var.min_node_count >= 0
    error_message = "min_node_count must be 0 or greater."
  }
}

variable "max_node_count" {
  type        = number
  description = "Maximum node count per zone for the primary On-Demand GPU node pool."
  default     = 4

  validation {
    condition     = var.max_node_count >= 1
    error_message = "max_node_count must be at least 1."
  }
}

variable "disk_size_gb" {
  type        = number
  description = "Boot disk size in GiB for GPU node instances (sized for container runtimes and model layers)."
  default     = 200

  validation {
    condition     = var.disk_size_gb >= 100
    error_message = "disk_size_gb must be at least 100 GiB for GPU workloads."
  }
}

variable "disk_type" {
  type        = string
  description = "Boot disk type for GPU node instances (pd-balanced or pd-ssd)."
  default     = "pd-ssd"

  validation {
    condition     = contains(["pd-balanced", "pd-ssd"], var.disk_type)
    error_message = "disk_type must be pd-balanced or pd-ssd."
  }
}

variable "enable_spot_burst_pool" {
  type        = bool
  description = "Whether to provision an optional scale-to-zero Spot GPU burst node pool for batch inference or elastic overflow."
  default     = false
}

variable "spot_max_node_count" {
  type        = number
  description = "Maximum node count per zone for the optional Spot GPU burst node pool."
  default     = 4

  validation {
    condition     = var.spot_max_node_count >= 1
    error_message = "spot_max_node_count must be at least 1."
  }
}

variable "bucket_location" {
  type        = string
  description = "GCS location (region or multi-region) for the private model weights cache bucket."
  default     = "US"

  validation {
    condition     = length(trimspace(var.bucket_location)) > 0
    error_message = "bucket_location must be non-empty."
  }
}

variable "model_cache_bucket_name" {
  type        = string
  description = "Optional explicit globally unique GCS bucket name for model weights caching. Defaults to <project_id>-<pool_name>-models."
  default     = null

  validation {
    condition     = var.model_cache_bucket_name == null || can(regex("^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]$", var.model_cache_bucket_name))
    error_message = "model_cache_bucket_name must be null or a valid 3-63 character lowercase GCS bucket name."
  }
}

variable "kms_key_name" {
  type        = string
  description = "Optional Cloud KMS CryptoKey resource ID for CMEK encryption on the model cache GCS bucket."
  default     = null

  validation {
    condition     = var.kms_key_name == null || can(regex("^projects/[^/]+/locations/[^/]+/keyRings/[^/]+/cryptoKeys/[^/]+$", var.kms_key_name))
    error_message = "kms_key_name must be null or a valid Cloud KMS CryptoKey resource ID."
  }
}

variable "bucket_force_destroy" {
  type        = bool
  description = "Whether destroying the model cache bucket deletes all stored model artifacts."
  default     = false
}

variable "vllm_kubernetes_namespace" {
  type        = string
  description = "Kubernetes namespace hosting the vLLM inference pods bound to the Workload Identity GSA."
  default     = "ai-serving"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]?$", var.vllm_kubernetes_namespace))
    error_message = "vllm_kubernetes_namespace must be a valid Kubernetes namespace name."
  }
}

variable "vllm_kubernetes_service_account" {
  type        = string
  description = "Kubernetes ServiceAccount name bound via Workload Identity to read model weights from GCS."
  default     = "vllm-server"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]?$", var.vllm_kubernetes_service_account))
    error_message = "vllm_kubernetes_service_account must be a valid Kubernetes ServiceAccount name."
  }
}

variable "environment" {
  type        = string
  description = "Deployment environment label for FinOps attribution (dev, staging, or prod)."

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "team" {
  type        = string
  description = "Owning engineering team label for FinOps chargeback."

  validation {
    condition     = length(trimspace(var.team)) > 0 && can(regex("^[a-z0-9][a-z0-9_-]{0,62}$", var.team))
    error_message = "team must be a non-empty valid GCP label value."
  }
}

variable "cost_center" {
  type        = string
  description = "Mandatory FinOps cost-center identifier applied to GPU node pools and the model cache bucket."

  validation {
    condition     = length(trimspace(var.cost_center)) > 0 && can(regex("^[a-z0-9][a-z0-9_-]{0,62}$", var.cost_center))
    error_message = "cost_center must be a non-empty valid GCP label value."
  }
}

variable "additional_labels" {
  type        = map(string)
  description = "Optional extra GCP labels merged with mandatory FinOps labels."
  default     = {}
}

variable "billing_account_id" {
  type        = string
  description = "Optional GCP Cloud Billing account ID (XXXXXX-XXXXXX-XXXXXX). When set, provisions a monthly GPU spend guardrail budget."
  default     = null

  validation {
    condition     = var.billing_account_id == null || can(regex("^[0-9A-Z]{6}-[0-9A-Z]{6}-[0-9A-Z]{6}$", var.billing_account_id))
    error_message = "billing_account_id must be null or match the GCP billing account ID format (XXXXXX-XXXXXX-XXXXXX)."
  }
}

variable "monthly_budget_usd" {
  type        = number
  description = "Monthly GPU spend guardrail budget in USD when billing_account_id is set."
  default     = 1500

  validation {
    condition     = var.monthly_budget_usd >= 10
    error_message = "monthly_budget_usd must be at least 10 USD."
  }
}

variable "budget_notification_channels" {
  type        = list(string)
  description = "Optional list of Cloud Monitoring notification channel resource names for billing budget alerts."
  default     = []
}
