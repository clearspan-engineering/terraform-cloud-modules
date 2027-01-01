variable "project_id" {
  type        = string
  description = "GCP project ID where the zero-trust GKE cluster and dedicated node service account are created."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "project_id must be a valid GCP project ID (6-30 lowercase letters, digits, or hyphens, starting with a letter)."
  }
}

variable "cluster_name" {
  type        = string
  description = "Name of the GKE cluster."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,38}[a-z0-9]$", var.cluster_name))
    error_message = "cluster_name must be 3-40 lowercase alphanumeric characters or hyphens, starting with a letter and ending with an alphanumeric character."
  }
}

variable "location" {
  type        = string
  description = "GCP region (for regional HA clusters) or zone (for zonal clusters) where the GKE cluster is deployed."

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must be a non-empty GCP region or zone (for example, us-central1)."
  }
}

variable "network" {
  type        = string
  description = "VPC network name or self_link in which to deploy the VPC-native GKE cluster."

  validation {
    condition     = length(trimspace(var.network)) > 0
    error_message = "network must be a non-empty VPC network name or self_link."
  }
}

variable "subnetwork" {
  type        = string
  description = "Subnetwork name or self_link with secondary IP ranges configured for pods and services."

  validation {
    condition     = length(trimspace(var.subnetwork)) > 0
    error_message = "subnetwork must be a non-empty subnetwork name or self_link."
  }
}

variable "pods_secondary_range_name" {
  type        = string
  description = "Name of the secondary IP range on the subnetwork reserved for GKE pod IPs."

  validation {
    condition     = length(trimspace(var.pods_secondary_range_name)) > 0
    error_message = "pods_secondary_range_name must be non-empty."
  }
}

variable "services_secondary_range_name" {
  type        = string
  description = "Name of the secondary IP range on the subnetwork reserved for GKE service IPs."

  validation {
    condition     = length(trimspace(var.services_secondary_range_name)) > 0
    error_message = "services_secondary_range_name must be non-empty."
  }
}

variable "master_ipv4_cidr_block" {
  type        = string
  description = "Private /28 IPv4 CIDR block for the GKE control plane VPC peering range."
  default     = "172.16.0.0/28"

  validation {
    condition     = can(cidrnetmask(var.master_ipv4_cidr_block)) && endswith(var.master_ipv4_cidr_block, "/28")
    error_message = "master_ipv4_cidr_block must be a valid /28 IPv4 CIDR block (for example, 172.16.0.0/28)."
  }
}

variable "enable_private_endpoint" {
  type        = bool
  description = "Whether the GKE control plane endpoint is accessible exclusively via private RFC1918 IP addresses."
  default     = true
}

variable "master_authorized_networks" {
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  description = "Explicit list of trusted CIDR blocks permitted to reach the Kubernetes API control plane. 0.0.0.0/0 is rejected."
  default = [
    {
      cidr_block   = "10.0.0.0/8"
      display_name = "rfc1918-internal-network"
    }
  ]

  validation {
    condition     = length(var.master_authorized_networks) > 0
    error_message = "master_authorized_networks must contain at least one explicit CIDR block."
  }

  validation {
    condition = alltrue([
      for net in var.master_authorized_networks :
      can(cidrnetmask(net.cidr_block)) && net.cidr_block != "0.0.0.0/0" && net.cidr_block != "::/0"
    ])
    error_message = "Every entry in master_authorized_networks must be a valid CIDR block and must not be 0.0.0.0/0 or ::/0."
  }
}

variable "environment" {
  type        = string
  description = "Deployment environment label for FinOps attribution and governance (dev, staging, or prod)."

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "team" {
  type        = string
  description = "Owning engineering team label for FinOps chargeback (lowercase alphanumeric, hyphens, or underscores)."

  validation {
    condition     = length(trimspace(var.team)) > 0 && can(regex("^[a-z0-9][a-z0-9_-]{0,62}$", var.team))
    error_message = "team must be a non-empty valid GCP label value (1-63 lowercase letters, digits, hyphens, or underscores)."
  }
}

variable "cost_center" {
  type        = string
  description = "FinOps cost-center identifier applied as a mandatory label on the cluster and node pools."

  validation {
    condition     = length(trimspace(var.cost_center)) > 0 && can(regex("^[a-z0-9][a-z0-9_-]{0,62}$", var.cost_center))
    error_message = "cost_center must be a non-empty valid GCP label value (1-63 lowercase letters, digits, hyphens, or underscores)."
  }
}

variable "additional_labels" {
  type        = map(string)
  description = "Optional additional GCP labels merged with mandatory FinOps labels."
  default     = {}
}

variable "release_channel" {
  type        = string
  description = "GKE release channel controlling automated control plane and node upgrades (RAPID, REGULAR, or STABLE)."
  default     = "REGULAR"

  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be one of: RAPID, REGULAR, STABLE."
  }
}

variable "binary_authorization_mode" {
  type        = string
  description = "Binary Authorization evaluation mode enforcing signed container images (PROJECT_SINGLETON_POLICY_ENFORCE or DISABLED)."
  default     = "PROJECT_SINGLETON_POLICY_ENFORCE"

  validation {
    condition     = contains(["PROJECT_SINGLETON_POLICY_ENFORCE", "DISABLED"], var.binary_authorization_mode)
    error_message = "binary_authorization_mode must be PROJECT_SINGLETON_POLICY_ENFORCE or DISABLED."
  }
}

variable "etcd_kms_key_name" {
  type        = string
  description = "Optional Cloud KMS CryptoKey resource ID for application-layer etcd secret encryption (projects/<p>/locations/<l>/keyRings/<kr>/cryptoKeys/<k>)."
  default     = null

  validation {
    condition     = var.etcd_kms_key_name == null || can(regex("^projects/[^/]+/locations/[^/]+/keyRings/[^/]+/cryptoKeys/[^/]+$", var.etcd_kms_key_name))
    error_message = "etcd_kms_key_name must be null or a valid Cloud KMS CryptoKey resource ID."
  }
}

variable "deletion_protection" {
  type        = bool
  description = "Whether Terraform prevents accidental destruction of the GKE cluster."
  default     = true
}

variable "enable_gcs_fuse_csi_driver" {
  type        = bool
  description = "Whether to enable the Cloud Storage FUSE CSI driver addon for mounting GCS buckets inside pods."
  default     = true
}

variable "system_node_machine_type" {
  type        = string
  description = "Compute Engine machine type for the On-Demand system node pool."
  default     = "e2-standard-4"
}

variable "system_node_min_count" {
  type        = number
  description = "Minimum node count per zone for the system node pool."
  default     = 1

  validation {
    condition     = var.system_node_min_count >= 1
    error_message = "system_node_min_count must be at least 1 to keep cluster system components available."
  }
}

variable "system_node_max_count" {
  type        = number
  description = "Maximum node count per zone for the system node pool."
  default     = 3

  validation {
    condition     = var.system_node_max_count >= 1
    error_message = "system_node_max_count must be at least 1."
  }
}

variable "system_node_disk_size_gb" {
  type        = number
  description = "Boot disk size in GiB for system node pool instances."
  default     = 100

  validation {
    condition     = var.system_node_disk_size_gb >= 50
    error_message = "system_node_disk_size_gb must be at least 50 GiB."
  }
}

variable "system_node_disk_type" {
  type        = string
  description = "Boot disk type for system node pool instances (pd-standard, pd-balanced, or pd-ssd)."
  default     = "pd-balanced"

  validation {
    condition     = contains(["pd-standard", "pd-balanced", "pd-ssd"], var.system_node_disk_type)
    error_message = "system_node_disk_type must be one of: pd-standard, pd-balanced, pd-ssd."
  }
}

variable "enable_workload_pool" {
  type        = bool
  description = "Whether to provision a dedicated general-purpose workload node pool alongside the system pool."
  default     = true
}

variable "workload_node_spot" {
  type        = bool
  description = "Whether the optional workload node pool uses Spot VMs for cost optimization."
  default     = false
}

variable "workload_node_machine_type" {
  type        = string
  description = "Compute Engine machine type for the optional workload node pool."
  default     = "n2-standard-4"
}

variable "workload_node_min_count" {
  type        = number
  description = "Minimum node count per zone for the optional workload node pool (supports 0 for scale-to-zero)."
  default     = 0

  validation {
    condition     = var.workload_node_min_count >= 0
    error_message = "workload_node_min_count must be 0 or greater."
  }
}

variable "workload_node_max_count" {
  type        = number
  description = "Maximum node count per zone for the optional workload node pool."
  default     = 10

  validation {
    condition     = var.workload_node_max_count >= 1
    error_message = "workload_node_max_count must be at least 1."
  }
}

variable "workload_node_disk_size_gb" {
  type        = number
  description = "Boot disk size in GiB for workload node pool instances."
  default     = 100

  validation {
    condition     = var.workload_node_disk_size_gb >= 50
    error_message = "workload_node_disk_size_gb must be at least 50 GiB."
  }
}

variable "workload_node_disk_type" {
  type        = string
  description = "Boot disk type for workload node pool instances (pd-standard, pd-balanced, or pd-ssd)."
  default     = "pd-balanced"

  validation {
    condition     = contains(["pd-standard", "pd-balanced", "pd-ssd"], var.workload_node_disk_type)
    error_message = "workload_node_disk_type must be one of: pd-standard, pd-balanced, pd-ssd."
  }
}
