variable "project_id" {
  description = "GCP project ID where the FinOps FOCUS dataset, Workload Identity service accounts, state bucket, and budget alert topic are provisioned."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 lowercase letters, digits, or hyphens)."
  }
}

variable "region" {
  description = "Primary GCP region or BigQuery multi-region location for FinOps datasets and storage (e.g. us-central1, US, EU)."
  type        = string
  default     = "us-central1"

  validation {
    condition     = length(trimspace(var.region)) >= 2
    error_message = "region must be a non-empty GCP region or multi-region location."
  }
}

variable "dataset_location" {
  description = "BigQuery dataset location (must match the location of the source Cloud Billing export dataset, e.g. US, EU, or a specific region)."
  type        = string
  default     = "US"

  validation {
    condition     = length(trimspace(var.dataset_location)) >= 2
    error_message = "dataset_location must be a non-empty BigQuery location."
  }
}

variable "name_prefix" {
  description = "Short lowercase prefix applied to service accounts, storage buckets, and Pub/Sub resources."
  type        = string
  default     = "clearspan"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix must be 3-16 lowercase letters, digits, or hyphens starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment used for FinOps cost allocation labels and resource naming."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod", "sandbox"], var.environment)
    error_message = "environment must be one of: dev, staging, prod, sandbox."
  }
}

variable "cost_center" {
  description = "FinOps cost center identifier applied as a mandatory label across all resources."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,62}$", var.cost_center))
    error_message = "cost_center must be 2-63 lowercase alphanumeric characters, hyphens, or underscores."
  }
}

variable "team" {
  description = "Owning engineering or FinOps team label applied across all resources."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]{1,62}$", var.team))
    error_message = "team must be 2-63 lowercase alphanumeric characters, hyphens, or underscores."
  }
}

variable "additional_labels" {
  description = "Additional GCP labels merged onto all label-supporting resources."
  type        = map(string)
  default     = {}
}

variable "source_detailed_billing_table" {
  description = "Fully-qualified BigQuery Cloud Billing detailed usage export table ID (project.dataset.gcp_billing_export_resource_v1_XXXXXX) backing the FinOps FOCUS 1.1 SQL view."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_-]{1,128}\\.[a-zA-Z0-9_]{1,128}\\.[a-zA-Z0-9_$-]{1,256}$", var.source_detailed_billing_table))
    error_message = "source_detailed_billing_table must be a valid fully-qualified BigQuery table ID in the format project.dataset.table."
  }
}

variable "focus_dataset_id" {
  description = "BigQuery dataset ID to create for FinOps FOCUS 1.1 views."
  type        = string
  default     = "finops_focus"

  validation {
    condition     = length(var.focus_dataset_id) <= 1024 && can(regex("^[a-zA-Z0-9_]+$", var.focus_dataset_id))
    error_message = "focus_dataset_id may contain only letters, numbers, and underscores."
  }
}

variable "focus_view_id" {
  description = "BigQuery view table ID created inside the FinOps FOCUS dataset."
  type        = string
  default     = "focus_v1_1"

  validation {
    condition     = length(var.focus_view_id) <= 1024 && can(regex("^[a-zA-Z0-9_]+$", var.focus_view_id))
    error_message = "focus_view_id may contain only letters, numbers, and underscores."
  }
}

variable "focus_view_deletion_protection" {
  description = "Prevent accidental Terraform destruction of the BigQuery FOCUS 1.1 view."
  type        = bool
  default     = true
}

variable "dataset_reader_groups" {
  description = "Optional list of Google Group emails granted BigQuery READER access on the FinOps FOCUS dataset."
  type        = list(string)
  default     = []
}

variable "kms_key_name" {
  description = "Optional Cloud KMS CryptoKey resource ID used for CMEK encryption on the BigQuery dataset, Terraform state bucket, and budget alert Pub/Sub topic."
  type        = string
  default     = null
}

variable "workload_identity_pool_project_id" {
  description = "GCP project ID hosting the GKE Workload Identity Federation pool (<project>.svc.id.goog). Defaults to var.project_id when null."
  type        = string
  default     = null
}

variable "organization_id" {
  description = "Optional numeric GCP Organization ID. When provided, grants org-wide read-only Cloud Asset and Recommender viewer roles to the FinOps & assessment service accounts."
  type        = string
  default     = null

  validation {
    condition     = var.organization_id == null || can(regex("^[0-9]{6,20}$", var.organization_id))
    error_message = "organization_id must be null or a numeric GCP Organization ID."
  }
}

variable "grant_legacy_viewer_role" {
  description = "Optional toggle to also grant roles/viewer to gcp-drift-detector for broad read-only resource inspection. Defaults to false in favor of fine-grained Cloud Asset and Recommender roles."
  type        = bool
  default     = false
}

variable "finops_hub_k8s_namespace" {
  description = "Kubernetes namespace for the finops-hub cluster-agent Workload Identity binding."
  type        = string
  default     = "finops-hub"
}

variable "finops_hub_k8s_service_account" {
  description = "Kubernetes ServiceAccount name for the finops-hub cluster-agent Workload Identity binding."
  type        = string
  default     = "finops-hub-agent"
}

variable "platform_field_guide_k8s_namespace" {
  description = "Kubernetes namespace for the platform-field-guide Workload Identity binding."
  type        = string
  default     = "platform-ops"
}

variable "platform_field_guide_k8s_service_account" {
  description = "Kubernetes ServiceAccount name for the platform-field-guide Workload Identity binding."
  type        = string
  default     = "platform-field-guide"
}

variable "gcp_drift_detector_k8s_namespace" {
  description = "Kubernetes namespace for the gcp-drift-detector Workload Identity binding."
  type        = string
  default     = "platform-ops"
}

variable "gcp_drift_detector_k8s_service_account" {
  description = "Kubernetes ServiceAccount name for the gcp-drift-detector Workload Identity binding."
  type        = string
  default     = "gcp-drift-detector"
}

variable "create_state_bucket" {
  description = "Whether to provision a hardened GCS bucket for Terraform remote state with versioning, UBLA, public access prevention, and noncurrent version retention."
  type        = bool
  default     = true
}

variable "state_bucket_name" {
  description = "Optional explicit globally-unique GCS bucket name for Terraform state. Defaults to <project_id>-<name_prefix>-tfstate-<environment>."
  type        = string
  default     = null
}

variable "state_bucket_noncurrent_retention_days" {
  description = "Number of days to retain noncurrent Terraform state object versions before automatic deletion."
  type        = number
  default     = 30

  validation {
    condition     = var.state_bucket_noncurrent_retention_days >= 7 && var.state_bucket_noncurrent_retention_days <= 365
    error_message = "state_bucket_noncurrent_retention_days must be between 7 and 365 days."
  }
}

variable "state_bucket_num_newer_versions" {
  description = "Minimum number of newer object versions to keep before deleting noncurrent Terraform state versions."
  type        = number
  default     = 10

  validation {
    condition     = var.state_bucket_num_newer_versions >= 3 && var.state_bucket_num_newer_versions <= 100
    error_message = "state_bucket_num_newer_versions must be between 3 and 100."
  }
}

variable "state_bucket_log_bucket" {
  description = "Optional GCS bucket name for storing access logs of the Terraform state bucket."
  type        = string
  default     = null
}

variable "create_budget_alerts" {
  description = "Whether to provision a Cloud Pub/Sub topic (and Cloud Billing budget when billing_account_id is provided) for FinOps spend alerting."
  type        = bool
  default     = true
}

variable "billing_account_id" {
  description = "Optional GCP Cloud Billing Account ID (format XXXXXX-XXXXXX-XXXXXX). Required to create the google_billing_budget resource when create_budget_alerts is true."
  type        = string
  default     = null

  validation {
    condition     = var.billing_account_id == null || can(regex("^[A-Z0-9]{6}-[A-Z0-9]{6}-[A-Z0-9]{6}$", var.billing_account_id))
    error_message = "billing_account_id must be null or match XXXXXX-XXXXXX-XXXXXX."
  }
}

variable "monthly_budget_usd" {
  description = "Monthly FinOps spend budget threshold amount (integer currency units) for Cloud Billing budget alerts."
  type        = number
  default     = 5000

  validation {
    condition     = var.monthly_budget_usd >= 1 && var.monthly_budget_usd == floor(var.monthly_budget_usd)
    error_message = "monthly_budget_usd must be a positive whole number (>= 1)."
  }
}

variable "budget_currency_code" {
  description = "ISO-4217 currency code for the Cloud Billing budget."
  type        = string
  default     = "USD"

  validation {
    condition     = can(regex("^[A-Z]{3}$", var.budget_currency_code))
    error_message = "budget_currency_code must be a 3-letter uppercase ISO-4217 currency code (e.g. USD, EUR)."
  }
}

variable "budget_threshold_percents" {
  description = "List of current-spend threshold ratios (e.g. 0.5, 0.8, 1.0) that trigger FinOps budget alerts."
  type        = list(number)
  default     = [0.5, 0.8, 1.0]

  validation {
    condition     = length(var.budget_threshold_percents) > 0 && alltrue([for p in var.budget_threshold_percents : p > 0 && p <= 5.0])
    error_message = "budget_threshold_percents must contain at least one positive ratio <= 5.0."
  }
}

variable "budget_scope_projects" {
  description = "Optional list of project resource names (projects/<project_number>) to scope the Cloud Billing budget. When empty, scopes to the entire billing account."
  type        = list(string)
  default     = []
}

variable "disable_default_budget_iam_recipients" {
  description = "Disable default email notifications to billing account admins and route all alerts strictly through Pub/Sub."
  type        = bool
  default     = false
}
