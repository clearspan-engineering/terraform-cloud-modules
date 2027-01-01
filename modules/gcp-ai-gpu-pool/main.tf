locals {
  gpu_presets = {
    "l4-1x" = {
      machine_type      = "g2-standard-8"
      accelerator_type  = "nvidia-l4"
      accelerator_count = 1
      vram_gb           = 24
    }
    "l4-4x" = {
      machine_type      = "g2-standard-48"
      accelerator_type  = "nvidia-l4"
      accelerator_count = 4
      vram_gb           = 96
    }
    # GCP does not offer a discrete L40S SKU; maps to dual-L4 Ada Lovelace (48 GB total VRAM) on g2-standard-24.
    "l40s-1x" = {
      machine_type      = "g2-standard-24"
      accelerator_type  = "nvidia-l4"
      accelerator_count = 2
      vram_gb           = 48
    }
    "a100-80gb-1x" = {
      machine_type      = "a2-ultragpu-1g"
      accelerator_type  = "nvidia-a100-80gb"
      accelerator_count = 1
      vram_gb           = 80
    }
    "h100-80gb-1x" = {
      machine_type      = "a3-highgpu-1g"
      accelerator_type  = "nvidia-h100-80gb"
      accelerator_count = 1
      vram_gb           = 80
    }
  }

  selected_gpu = local.gpu_presets[var.gpu_preset]

  finops_labels = merge(
    var.additional_labels,
    {
      team        = var.team
      cost-center = var.cost_center
      environment = var.environment
      managed-by  = "terraform"
    }
  )

  gpu_node_sa_account_id = "${trimsuffix(substr(var.pool_name, 0, 19), "-")}-gpu-nodes"
  vllm_wi_sa_account_id  = "${trimsuffix(substr(var.pool_name, 0, 21), "-")}-vllm-wi"

  model_cache_bucket_name = var.model_cache_bucket_name != null ? var.model_cache_bucket_name : trimsuffix(
    substr("${var.project_id}-${var.pool_name}-models", 0, 63),
    "-"
  )

  node_oauth_scopes = [
    "https://www.googleapis.com/auth/logging.write",
    "https://www.googleapis.com/auth/monitoring",
    "https://www.googleapis.com/auth/devstorage.read_only",
    "https://www.googleapis.com/auth/artifactregistry.reader",
  ]

  gpu_node_iam_roles = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ])
}

resource "google_service_account" "gpu_node_sa" {
  project      = var.project_id
  account_id   = local.gpu_node_sa_account_id
  display_name = "GKE GPU node service account for ${var.pool_name}"
  description  = "Least-privilege dedicated service account for GPU nodes in pool ${var.pool_name}."
}

resource "google_project_iam_member" "gpu_node_sa_roles" {
  for_each = local.gpu_node_iam_roles

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.gpu_node_sa.email}"
}

resource "google_container_node_pool" "gpu_primary" {
  name     = var.pool_name
  project  = var.project_id
  location = var.location
  cluster  = var.cluster_name

  autoscaling {
    min_node_count  = var.min_node_count
    max_node_count  = var.max_node_count
    location_policy = "ANY"
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }

  node_config {
    machine_type    = local.selected_gpu.machine_type
    disk_size_gb    = var.disk_size_gb
    disk_type       = var.disk_type
    image_type      = "COS_CONTAINERD"
    service_account = google_service_account.gpu_node_sa.email
    oauth_scopes    = local.node_oauth_scopes

    labels = merge(
      local.finops_labels,
      {
        workload-type = "ai-gpu"
        gpu-preset    = var.gpu_preset
        capacity-type = "on-demand"
      }
    )

    tags = [
      "gke-node",
      "${var.cluster_name}-gpu",
      var.pool_name,
    ]

    metadata = {
      disable-legacy-endpoints = "true"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    guest_accelerator {
      type               = local.selected_gpu.accelerator_type
      count              = local.selected_gpu.accelerator_count
      gpu_partition_size = var.mig_partition_size

      gpu_driver_installation_config {
        gpu_driver_version = var.gpu_driver_version
      }

      dynamic "gpu_sharing_config" {
        for_each = var.gpu_sharing_strategy != "NONE" ? [1] : []
        content {
          gpu_sharing_strategy       = var.gpu_sharing_strategy
          max_shared_clients_per_gpu = var.max_shared_clients_per_gpu
        }
      }
    }

    taint {
      key    = "nvidia.com/gpu"
      value  = "present"
      effect = "NO_SCHEDULE"
    }
  }

  depends_on = [google_project_iam_member.gpu_node_sa_roles]
}

resource "google_container_node_pool" "gpu_spot" {
  count = var.enable_spot_burst_pool ? 1 : 0

  name     = "${var.pool_name}-spot"
  project  = var.project_id
  location = var.location
  cluster  = var.cluster_name

  autoscaling {
    min_node_count  = 0
    max_node_count  = var.spot_max_node_count
    location_policy = "ANY"
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
  }

  node_config {
    machine_type    = local.selected_gpu.machine_type
    disk_size_gb    = var.disk_size_gb
    disk_type       = var.disk_type
    image_type      = "COS_CONTAINERD"
    spot            = true
    service_account = google_service_account.gpu_node_sa.email
    oauth_scopes    = local.node_oauth_scopes

    labels = merge(
      local.finops_labels,
      {
        workload-type = "ai-gpu"
        gpu-preset    = var.gpu_preset
        capacity-type = "spot"
      }
    )

    tags = [
      "gke-node",
      "${var.cluster_name}-gpu",
      "${var.pool_name}-spot",
    ]

    metadata = {
      disable-legacy-endpoints = "true"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    guest_accelerator {
      type               = local.selected_gpu.accelerator_type
      count              = local.selected_gpu.accelerator_count
      gpu_partition_size = var.mig_partition_size

      gpu_driver_installation_config {
        gpu_driver_version = var.gpu_driver_version
      }

      dynamic "gpu_sharing_config" {
        for_each = var.gpu_sharing_strategy != "NONE" ? [1] : []
        content {
          gpu_sharing_strategy       = var.gpu_sharing_strategy
          max_shared_clients_per_gpu = var.max_shared_clients_per_gpu
        }
      }
    }

    taint {
      key    = "nvidia.com/gpu"
      value  = "present"
      effect = "NO_SCHEDULE"
    }
  }

  depends_on = [google_project_iam_member.gpu_node_sa_roles]
}

resource "google_storage_bucket" "model_cache" {
  name                        = local.model_cache_bucket_name
  project                     = var.project_id
  location                    = var.bucket_location
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.bucket_force_destroy
  labels                      = local.finops_labels

  versioning {
    enabled = true
  }

  dynamic "encryption" {
    for_each = var.kms_key_name != null ? [var.kms_key_name] : []
    content {
      default_kms_key_name = encryption.value
    }
  }

  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "AbortIncompleteMultipartUpload"
    }
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 30
      num_newer_versions         = 3
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_service_account" "vllm_wi_sa" {
  project      = var.project_id
  account_id   = local.vllm_wi_sa_account_id
  display_name = "vLLM Workload Identity SA for ${var.pool_name}"
  description  = "Least-privilege Workload Identity GSA granting vLLM pods read-only access to the model cache bucket."
}

resource "google_storage_bucket_iam_member" "vllm_model_reader" {
  bucket = google_storage_bucket.model_cache.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.vllm_wi_sa.email}"
}

resource "google_service_account_iam_member" "vllm_workload_identity" {
  service_account_id = google_service_account.vllm_wi_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${var.vllm_kubernetes_namespace}/${var.vllm_kubernetes_service_account}]"
}

resource "google_billing_budget" "gpu_guardrail" {
  count = var.billing_account_id != null ? 1 : 0

  billing_account = var.billing_account_id
  display_name    = "${var.project_id}-${var.pool_name}-gpu-budget"

  budget_filter {
    projects               = ["projects/${coalesce(var.project_number, var.project_id)}"]
    calendar_period        = "MONTH"
    credit_types_treatment = "INCLUDE_ALL_CREDITS"
  }

  amount {
    specified_amount {
      currency_code = "USD"
      units         = tostring(var.monthly_budget_usd)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 0.8
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "CURRENT_SPEND"
  }

  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  dynamic "all_updates_rule" {
    for_each = length(var.budget_notification_channels) > 0 ? [1] : []
    content {
      monitoring_notification_channels = var.budget_notification_channels
      disable_default_iam_recipients   = false
    }
  }
}
