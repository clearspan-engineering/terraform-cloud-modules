mock_provider "google" {}

variables {
  project_id                    = "clearspan-test-proj"
  cluster_name                  = "zt-prod-gke"
  location                      = "us-central1"
  network                       = "projects/clearspan-test-proj/global/networks/prod-vpc"
  subnetwork                    = "projects/clearspan-test-proj/regions/us-central1/subnetworks/gke-nodes"
  pods_secondary_range_name     = "gke-pods"
  services_secondary_range_name = "gke-services"
  environment                   = "prod"
  team                          = "platform-eng"
  cost_center                   = "cc-1042"

  master_authorized_networks = [
    {
      cidr_block   = "10.10.0.0/24"
      display_name = "corp-bastion"
    }
  ]
}

run "zero_trust_defaults" {
  command = plan

  assert {
    condition     = google_container_cluster.this.datapath_provider == "ADVANCED_DATAPATH"
    error_message = "Cluster must enforce Dataplane V2 (ADVANCED_DATAPATH)."
  }

  assert {
    condition     = google_container_cluster.this.enable_shielded_nodes == true
    error_message = "Cluster must enable Shielded GKE Nodes."
  }

  assert {
    condition     = google_container_cluster.this.enable_legacy_abac == false
    error_message = "Cluster must disable legacy ABAC."
  }

  assert {
    condition     = google_container_cluster.this.workload_identity_config[0].workload_pool == "clearspan-test-proj.svc.id.goog"
    error_message = "Cluster must enable Workload Identity Federation on the project pool."
  }

  assert {
    condition     = google_container_cluster.this.private_cluster_config[0].enable_private_nodes == true
    error_message = "Cluster must enable private nodes."
  }

  assert {
    condition     = google_container_cluster.this.private_cluster_config[0].enable_private_endpoint == true
    error_message = "Cluster must enable private control plane endpoint by default."
  }

  assert {
    condition     = google_container_cluster.this.binary_authorization[0].evaluation_mode == "PROJECT_SINGLETON_POLICY_ENFORCE"
    error_message = "Cluster must enforce Binary Authorization by default."
  }

  assert {
    condition     = google_container_cluster.this.gateway_api_config[0].channel == "CHANNEL_STANDARD"
    error_message = "Cluster must enable GKE Gateway API CHANNEL_STANDARD."
  }

  assert {
    condition     = google_container_cluster.this.security_posture_config[0].mode == "BASIC" && google_container_cluster.this.security_posture_config[0].vulnerability_mode == "VULNERABILITY_BASIC"
    error_message = "Cluster must enable Security Posture BASIC and VULNERABILITY_BASIC."
  }

  assert {
    condition     = google_container_cluster.this.resource_labels["team"] == "platform-eng" && google_container_cluster.this.resource_labels["cost-center"] == "cc-1042" && google_container_cluster.this.resource_labels["environment"] == "prod" && google_container_cluster.this.resource_labels["managed-by"] == "terraform"
    error_message = "Cluster must apply mandatory FinOps labels."
  }

  assert {
    condition     = google_container_node_pool.system.node_config[0].image_type == "COS_CONTAINERD"
    error_message = "System node pool must use COS_CONTAINERD."
  }

  assert {
    condition     = google_container_node_pool.system.node_config[0].metadata["disable-legacy-endpoints"] == "true"
    error_message = "System node pool must disable legacy metadata endpoints."
  }

  assert {
    condition     = google_container_node_pool.system.node_config[0].shielded_instance_config[0].enable_secure_boot == true && google_container_node_pool.system.node_config[0].shielded_instance_config[0].enable_integrity_monitoring == true
    error_message = "System node pool must enable Secure Boot and Integrity Monitoring."
  }

  assert {
    condition     = google_container_node_pool.system.node_config[0].workload_metadata_config[0].mode == "GKE_METADATA"
    error_message = "System node pool must enforce GKE_METADATA."
  }

  assert {
    condition     = !contains(google_container_node_pool.system.node_config[0].oauth_scopes, "https://www.googleapis.com/auth/cloud-platform")
    error_message = "System node pool must not grant the overly broad cloud-platform OAuth scope."
  }

  assert {
    condition     = length(google_container_node_pool.workload) == 1
    error_message = "Workload node pool should be created when enable_workload_pool is true."
  }
}

run "optional_etcd_cmek_and_disabled_workload_pool" {
  command = plan

  variables {
    etcd_kms_key_name    = "projects/clearspan-test-proj/locations/us-central1/keyRings/gke-kr/cryptoKeys/etcd-key"
    enable_workload_pool = false
  }

  assert {
    condition     = length(google_container_cluster.this.database_encryption) == 1 && google_container_cluster.this.database_encryption[0].state == "ENCRYPTED"
    error_message = "Cluster must enable etcd CMEK encryption when etcd_kms_key_name is provided."
  }

  assert {
    condition     = length(google_container_node_pool.workload) == 0
    error_message = "Workload node pool must not be created when enable_workload_pool is false."
  }
}

run "reject_open_master_authorized_cidr" {
  command = plan

  variables {
    master_authorized_networks = [
      {
        cidr_block   = "0.0.0.0/0"
        display_name = "public-internet"
      }
    ]
  }

  expect_failures = [
    var.master_authorized_networks,
  ]
}

run "reject_invalid_environment" {
  command = plan

  variables {
    environment = "sandbox"
  }

  expect_failures = [
    var.environment,
  ]
}

run "reject_invalid_release_channel" {
  command = plan

  variables {
    release_channel = "UNSPECIFIED"
  }

  expect_failures = [
    var.release_channel,
  ]
}
