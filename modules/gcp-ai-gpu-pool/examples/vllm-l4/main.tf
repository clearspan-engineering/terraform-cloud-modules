terraform {
  required_version = ">= 1.5.7"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.40, < 7.0"
    }
  }
}

provider "google" {
  project = "clearspan-ai-prod"
  region  = "us-central1"
}

module "vllm_l4_pool" {
  source = "../../"

  project_id   = "clearspan-ai-prod"
  cluster_name = "zero-trust-prod"
  location     = "us-central1"
  pool_name    = "vllm-l4"
  gpu_preset   = "l4-1x"

  min_node_count         = 0
  max_node_count         = 4
  enable_spot_burst_pool = true
  spot_max_node_count    = 4
  bucket_location        = "us-central1"

  vllm_kubernetes_namespace       = "ai-serving"
  vllm_kubernetes_service_account = "vllm-server"

  environment        = "prod"
  team               = "ml-platform"
  cost_center        = "cc-2088"
  billing_account_id = "012345-6789AB-CDEF01"
  monthly_budget_usd = 2000
}
