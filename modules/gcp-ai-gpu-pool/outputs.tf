output "primary_node_pool_name" {
  description = "Name of the primary On-Demand GPU node pool."
  value       = google_container_node_pool.gpu_primary.name
}

output "spot_burst_node_pool_name" {
  description = "Name of the optional Spot GPU burst node pool, or null if disabled."
  value       = var.enable_spot_burst_pool ? google_container_node_pool.gpu_spot[0].name : null
}

output "selected_gpu_spec" {
  description = "Resolved Compute Engine machine type, accelerator type, GPU count, and total VRAM (GiB) for the chosen gpu_preset."
  value       = local.selected_gpu
}

output "gpu_node_service_account_email" {
  description = "Email address of the dedicated least-privilege GPU node service account."
  value       = google_service_account.gpu_node_sa.email
}

output "model_cache_bucket_name" {
  description = "Name of the hardened private GCS bucket for caching AI model weights."
  value       = google_storage_bucket.model_cache.name
}

output "model_cache_bucket_url" {
  description = "GCS URL (gs://<bucket>) of the private model weights cache bucket."
  value       = google_storage_bucket.model_cache.url
}

output "vllm_service_account_email" {
  description = "Email address of the dedicated vLLM Workload Identity GSA with read-only model bucket access."
  value       = google_service_account.vllm_wi_sa.email
}

output "billing_budget_id" {
  description = "Resource ID of the optional Cloud Billing GPU spend guardrail budget, or null if disabled."
  value       = var.billing_account_id != null ? google_billing_budget.gpu_guardrail[0].id : null
}

output "finops_labels" {
  description = "Standardized FinOps attribution labels applied to GPU node pools and the model cache bucket."
  value       = local.finops_labels
}
