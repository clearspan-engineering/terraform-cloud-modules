locals {
  finops_labels = merge(
    var.additional_labels,
    {
      team        = var.team
      cost-center = var.cost_center
      environment = var.environment
      managed-by  = "terraform"
    }
  )

  node_sa_account_id = "${trimsuffix(substr(var.cluster_name, 0, 22), "-")}-nodes"

  node_oauth_scopes = [
    "https://www.googleapis.com/auth/logging.write",
    "https://www.googleapis.com/auth/monitoring",
    "https://www.googleapis.com/auth/devstorage.read_only",
    "https://www.googleapis.com/auth/artifactregistry.reader",
  ]

  node_iam_roles = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ])
}

resource "google_service_account" "node_sa" {
  project      = var.project_id
  account_id   = local.node_sa_account_id
  display_name = "GKE node service account for ${var.cluster_name}"
  description  = "Least-privilege dedicated service account for GKE nodes in cluster ${var.cluster_name}."
}

resource "google_project_iam_member" "node_sa_roles" {
  for_each = local.node_iam_roles

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.node_sa.email}"
}

resource "google_container_cluster" "this" {
  name     = var.cluster_name
  project  = var.project_id
  location = var.location

  network    = var.network
  subnetwork = var.subnetwork

  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = var.deletion_protection

  datapath_provider     = "ADVANCED_DATAPATH"
  enable_shielded_nodes = true
  enable_legacy_abac    = false

  resource_labels = local.finops_labels

  ip_allocation_policy {
    cluster_secondary_range_name  = var.pods_secondary_range_name
    services_secondary_range_name = var.services_secondary_range_name
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = var.enable_private_endpoint
    master_ipv4_cidr_block  = var.master_ipv4_cidr_block
  }

  master_authorized_networks_config {
    dynamic "cidr_blocks" {
      for_each = var.master_authorized_networks
      content {
        cidr_block   = cidr_blocks.value.cidr_block
        display_name = cidr_blocks.value.display_name
      }
    }
  }

  master_auth {
    client_certificate_config {
      issue_client_certificate = false
    }
  }

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  dynamic "database_encryption" {
    for_each = var.etcd_kms_key_name != null ? [var.etcd_kms_key_name] : []
    content {
      state    = "ENCRYPTED"
      key_name = database_encryption.value
    }
  }

  binary_authorization {
    evaluation_mode = var.binary_authorization_mode
  }

  release_channel {
    channel = var.release_channel
  }

  logging_config {
    enable_components = [
      "SYSTEM_COMPONENTS",
      "WORKLOADS",
    ]
  }

  monitoring_config {
    enable_components = [
      "SYSTEM_COMPONENTS",
      "APISERVER",
      "SCHEDULER",
      "CONTROLLER_MANAGER",
    ]

    managed_prometheus {
      enabled = true
    }
  }

  gateway_api_config {
    channel = "CHANNEL_STANDARD"
  }

  security_posture_config {
    mode               = "BASIC"
    vulnerability_mode = "VULNERABILITY_BASIC"
  }

  addons_config {
    gcs_fuse_csi_driver_config {
      enabled = var.enable_gcs_fuse_csi_driver
    }

    gce_persistent_disk_csi_driver_config {
      enabled = true
    }

    horizontal_pod_autoscaling {
      disabled = false
    }

    http_load_balancing {
      disabled = false
    }
  }

  # Hardened bootstrap node_config applied to the transient default pool before removal.
  node_config {
    image_type      = "COS_CONTAINERD"
    service_account = google_service_account.node_sa.email
    oauth_scopes    = local.node_oauth_scopes
    labels          = local.finops_labels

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
  }

  lifecycle {
    ignore_changes = [node_config]
  }

  depends_on = [google_project_iam_member.node_sa_roles]
}

resource "google_container_node_pool" "system" {
  name     = "${var.cluster_name}-system"
  project  = var.project_id
  location = var.location
  cluster  = google_container_cluster.this.name

  autoscaling {
    min_node_count  = var.system_node_min_count
    max_node_count  = var.system_node_max_count
    location_policy = "BALANCED"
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
    machine_type    = var.system_node_machine_type
    disk_size_gb    = var.system_node_disk_size_gb
    disk_type       = var.system_node_disk_type
    image_type      = "COS_CONTAINERD"
    service_account = google_service_account.node_sa.email
    oauth_scopes    = local.node_oauth_scopes

    labels = merge(
      local.finops_labels,
      {
        node-pool     = "system"
        capacity-type = "on-demand"
      }
    )

    tags = [
      "gke-node",
      "${var.cluster_name}-node",
      "system-pool",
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
  }
}

resource "google_container_node_pool" "workload" {
  count = var.enable_workload_pool ? 1 : 0

  name     = "${var.cluster_name}-workload"
  project  = var.project_id
  location = var.location
  cluster  = google_container_cluster.this.name

  autoscaling {
    min_node_count  = var.workload_node_min_count
    max_node_count  = var.workload_node_max_count
    location_policy = var.workload_node_spot ? "ANY" : "BALANCED"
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
    machine_type    = var.workload_node_machine_type
    disk_size_gb    = var.workload_node_disk_size_gb
    disk_type       = var.workload_node_disk_type
    image_type      = "COS_CONTAINERD"
    spot            = var.workload_node_spot
    service_account = google_service_account.node_sa.email
    oauth_scopes    = local.node_oauth_scopes

    labels = merge(
      local.finops_labels,
      {
        node-pool     = "workload"
        capacity-type = var.workload_node_spot ? "spot" : "on-demand"
      }
    )

    tags = [
      "gke-node",
      "${var.cluster_name}-node",
      "workload-pool",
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
  }
}
