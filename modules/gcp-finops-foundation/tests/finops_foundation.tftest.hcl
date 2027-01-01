mock_provider "google" {}

variables {
  project_id                    = "clearspan-finops-prod"
  region                        = "us-central1"
  dataset_location              = "US"
  name_prefix                   = "clearspan"
  environment                   = "prod"
  cost_center                   = "cc-1000-finops"
  team                          = "platform-finops"
  source_detailed_billing_table = "clearspan-billing.billing_export.gcp_billing_export_resource_v1_01ABCD_23EFGH_45IJKL"
  organization_id               = "123456789012"
  billing_account_id            = "01ABCD-23EFGH-45IJKL"
  monthly_budget_usd            = 10000
}

run "plan_default_finops_foundation" {
  command = plan

  assert {
    condition     = google_bigquery_dataset.finops_focus.dataset_id == "finops_focus"
    error_message = "Expected BigQuery dataset_id to default to finops_focus."
  }

  assert {
    condition     = google_bigquery_dataset.finops_focus.labels["cost_center"] == "cc-1000-finops"
    error_message = "Expected FinOps cost_center label to be applied to BigQuery dataset."
  }

  assert {
    condition     = google_bigquery_table.focus_v1_1.view[0].use_legacy_sql == false
    error_message = "FOCUS 1.1 BigQuery view must use Standard SQL (use_legacy_sql = false)."
  }

  assert {
    condition     = strcontains(google_bigquery_table.focus_v1_1.view[0].query, "EffectiveCost") && strcontains(google_bigquery_table.focus_v1_1.view[0].query, "CapacityReservationStatus")
    error_message = "FOCUS 1.1 BigQuery view SQL must project EffectiveCost and CapacityReservationStatus."
  }

  assert {
    condition     = strcontains(google_bigquery_table.focus_v1_1.view[0].query, var.source_detailed_billing_table)
    error_message = "FOCUS 1.1 BigQuery view SQL must interpolate source_detailed_billing_table."
  }

  assert {
    condition     = length(google_service_account.workload) == 3
    error_message = "Expected 3 dedicated Workload Identity service accounts (finops_hub, platform_field_guide, gcp_drift_detector)."
  }

  assert {
    condition     = google_service_account_iam_member.workload_identity["finops_hub"].role == "roles/iam.workloadIdentityUser"
    error_message = "Expected Workload Identity binding for finops_hub service account."
  }

  assert {
    condition     = !contains(keys(google_project_iam_member.workload_roles), "gcp_drift_detector:roles/viewer")
    error_message = "roles/viewer must not be granted when grant_legacy_viewer_role is false."
  }

  assert {
    condition     = google_storage_bucket.tfstate[0].uniform_bucket_level_access == true
    error_message = "Terraform state bucket must enforce uniform_bucket_level_access."
  }

  assert {
    condition     = google_storage_bucket.tfstate[0].public_access_prevention == "enforced"
    error_message = "Terraform state bucket must enforce public_access_prevention."
  }

  assert {
    condition     = google_storage_bucket.tfstate[0].versioning[0].enabled == true
    error_message = "Terraform state bucket must enable object versioning."
  }

  assert {
    condition     = length(google_pubsub_topic.budget_alerts) == 1 && length(google_billing_budget.finops) == 1
    error_message = "Expected Pub/Sub budget alert topic and Cloud Billing budget to be planned."
  }
}

run "plan_optional_toggles" {
  command = plan

  variables {
    create_state_bucket      = false
    create_budget_alerts     = false
    grant_legacy_viewer_role = true
    organization_id          = null
  }

  assert {
    condition     = length(google_storage_bucket.tfstate) == 0
    error_message = "State bucket should not be created when create_state_bucket is false."
  }

  assert {
    condition     = length(google_pubsub_topic.budget_alerts) == 0 && length(google_billing_budget.finops) == 0
    error_message = "Budget alert resources should not be created when create_budget_alerts is false."
  }

  assert {
    condition     = contains(keys(google_project_iam_member.workload_roles), "gcp_drift_detector:roles/viewer")
    error_message = "Expected roles/viewer binding when grant_legacy_viewer_role is true."
  }

  assert {
    condition     = length(google_organization_iam_member.workload_org_roles) == 0
    error_message = "Expected no org-level IAM bindings when organization_id is null."
  }
}

run "reject_invalid_environment" {
  command = plan

  variables {
    environment = "production"
  }

  expect_failures = [
    var.environment,
  ]
}

run "reject_invalid_billing_table" {
  command = plan

  variables {
    source_detailed_billing_table = "invalid-table-id; DROP TABLE billing"
  }

  expect_failures = [
    var.source_detailed_billing_table,
  ]
}

run "reject_invalid_monthly_budget" {
  command = plan

  variables {
    monthly_budget_usd = 0
  }

  expect_failures = [
    var.monthly_budget_usd,
  ]
}
