mock_provider "google" {}

variables {
  project_id   = "clearspan-ai-test"
  cluster_name = "zt-ai-gke"
  location     = "us-central1"
  pool_name    = "vllm-gpu"
  environment  = "prod"
  team         = "ml-platform"
  cost_center  = "cc-2088"
}

run "default_l4_preset_and_hardened_bucket" {
  command = plan

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].machine_type == "g2-standard-8"
    error_message = "Default l4-1x preset must resolve to g2-standard-8."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].type == "nvidia-l4" && google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].count == 1
    error_message = "Default l4-1x preset must attach 1x nvidia-l4 GPU."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].gpu_driver_installation_config[0].gpu_driver_version == "DEFAULT"
    error_message = "GPU node pool must configure GKE automatic DEFAULT GPU driver installation."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].taint[0].key == "nvidia.com/gpu" && google_container_node_pool.gpu_primary.node_config[0].taint[0].value == "present" && google_container_node_pool.gpu_primary.node_config[0].taint[0].effect == "NO_SCHEDULE"
    error_message = "GPU node pool must apply the nvidia.com/gpu=present:NO_SCHEDULE taint."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.autoscaling[0].min_node_count == 0
    error_message = "Primary GPU pool must support scale-to-zero by default."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].image_type == "COS_CONTAINERD" && google_container_node_pool.gpu_primary.node_config[0].metadata["disable-legacy-endpoints"] == "true"
    error_message = "GPU nodes must use COS_CONTAINERD and disable legacy metadata endpoints."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].shielded_instance_config[0].enable_secure_boot == true && google_container_node_pool.gpu_primary.node_config[0].shielded_instance_config[0].enable_integrity_monitoring == true
    error_message = "GPU nodes must enable Secure Boot and Integrity Monitoring."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].workload_metadata_config[0].mode == "GKE_METADATA"
    error_message = "GPU nodes must enforce GKE_METADATA."
  }

  assert {
    condition     = !contains(google_container_node_pool.gpu_primary.node_config[0].oauth_scopes, "https://www.googleapis.com/auth/cloud-platform")
    error_message = "GPU nodes must not grant the overly broad cloud-platform OAuth scope."
  }

  assert {
    condition     = google_storage_bucket.model_cache.uniform_bucket_level_access == true && google_storage_bucket.model_cache.public_access_prevention == "enforced" && google_storage_bucket.model_cache.versioning[0].enabled == true
    error_message = "Model cache bucket must enforce UBLA, public access prevention, and object versioning."
  }

  assert {
    condition     = google_storage_bucket_iam_member.vllm_model_reader.role == "roles/storage.objectViewer" && google_service_account_iam_member.vllm_workload_identity.role == "roles/iam.workloadIdentityUser"
    error_message = "vLLM Workload Identity bindings must grant least-privilege objectViewer and workloadIdentityUser roles."
  }

  assert {
    condition     = length(google_container_node_pool.gpu_spot) == 0
    error_message = "Spot burst pool must be disabled by default."
  }

  assert {
    condition     = length(google_billing_budget.gpu_guardrail) == 0
    error_message = "Billing budget must not be created when billing_account_id is null."
  }
}

run "h100_spot_burst_sharing_cmek_and_budget" {
  command = plan

  variables {
    gpu_preset                 = "h100-80gb-1x"
    gpu_sharing_strategy       = "TIME_SHARING"
    max_shared_clients_per_gpu = 4
    enable_spot_burst_pool     = true
    spot_max_node_count        = 2
    kms_key_name               = "projects/clearspan-ai-test/locations/us-central1/keyRings/ai-kr/cryptoKeys/models-key"
    billing_account_id         = "012345-6789AB-CDEF01"
    monthly_budget_usd         = 2500
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].machine_type == "a3-highgpu-1g" && google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].type == "nvidia-h100-80gb"
    error_message = "h100-80gb-1x preset must resolve to a3-highgpu-1g with nvidia-h100-80gb."
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].gpu_sharing_config[0].gpu_sharing_strategy == "TIME_SHARING" && google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].gpu_sharing_config[0].max_shared_clients_per_gpu == 4
    error_message = "GPU sharing config must propagate TIME_SHARING and max_shared_clients_per_gpu."
  }

  assert {
    condition     = length(google_container_node_pool.gpu_spot) == 1 && google_container_node_pool.gpu_spot[0].node_config[0].spot == true && google_container_node_pool.gpu_spot[0].autoscaling[0].min_node_count == 0
    error_message = "Spot burst GPU pool must be enabled with spot = true and scale-to-zero."
  }

  assert {
    condition     = length(google_storage_bucket.model_cache.encryption) == 1 && google_storage_bucket.model_cache.encryption[0].default_kms_key_name == "projects/clearspan-ai-test/locations/us-central1/keyRings/ai-kr/cryptoKeys/models-key"
    error_message = "Model cache bucket must apply CMEK encryption when kms_key_name is set."
  }

  assert {
    condition     = length(google_billing_budget.gpu_guardrail) == 1 && google_billing_budget.gpu_guardrail[0].amount[0].specified_amount[0].units == "2500"
    error_message = "Billing budget guardrail must be created with the configured USD threshold."
  }
}

run "a100_with_mig_partition" {
  command = plan

  variables {
    gpu_preset         = "a100-80gb-1x"
    mig_partition_size = "3g.40gb"
  }

  assert {
    condition     = google_container_node_pool.gpu_primary.node_config[0].machine_type == "a2-ultragpu-1g" && google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].type == "nvidia-a100-80gb" && google_container_node_pool.gpu_primary.node_config[0].guest_accelerator[0].gpu_partition_size == "3g.40gb"
    error_message = "a100-80gb-1x preset with MIG must configure a2-ultragpu-1g, nvidia-a100-80gb, and 3g.40gb partition."
  }
}

run "reject_invalid_gpu_preset" {
  command = plan

  variables {
    gpu_preset = "rtx-4090-1x"
  }

  expect_failures = [
    var.gpu_preset,
  ]
}

run "reject_invalid_gpu_sharing_strategy" {
  command = plan

  variables {
    gpu_sharing_strategy = "INVALID_MODE"
  }

  expect_failures = [
    var.gpu_sharing_strategy,
  ]
}
