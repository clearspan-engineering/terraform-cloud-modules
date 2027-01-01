output "focus_dataset_id" {
  description = "BigQuery dataset ID containing the FinOps FOCUS 1.1 view."
  value       = google_bigquery_dataset.finops_focus.dataset_id
}

output "focus_view_fqdn" {
  description = "Fully-qualified BigQuery view identifier (project.dataset.view) for FinOps Hub configuration."
  value       = "${var.project_id}.${google_bigquery_dataset.finops_focus.dataset_id}.${google_bigquery_table.focus_v1_1.table_id}"
}

output "workload_service_account_emails" {
  description = "Map of Workload Identity Google Service Account emails keyed by workload name (finops_hub, platform_field_guide, gcp_drift_detector)."
  value = {
    for k, sa in google_service_account.workload : k => sa.email
  }
}

output "state_bucket_name" {
  description = "Name of the hardened GCS Terraform remote state bucket, or null if create_state_bucket is false."
  value       = var.create_state_bucket ? google_storage_bucket.tfstate[0].name : null
}

output "budget_alerts_pubsub_topic_id" {
  description = "Full resource ID of the FinOps budget alerts Pub/Sub topic, or null if create_budget_alerts is false."
  value       = var.create_budget_alerts ? google_pubsub_topic.budget_alerts[0].id : null
}

output "billing_budget_name" {
  description = "Resource name of the provisioned Cloud Billing budget, or null if billing_account_id was not supplied."
  value       = var.create_budget_alerts && var.billing_account_id != null ? google_billing_budget.finops[0].name : null
}
