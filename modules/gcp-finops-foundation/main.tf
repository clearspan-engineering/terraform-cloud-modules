locals {
  common_labels = merge(
    var.additional_labels,
    {
      environment = var.environment
      cost_center = var.cost_center
      team        = var.team
      managed_by  = "terraform"
      module      = "gcp-finops-foundation"
    }
  )

  workload_identity_pool_project = coalesce(var.workload_identity_pool_project_id, var.project_id)
  state_bucket_name              = coalesce(var.state_bucket_name, "${var.project_id}-${var.name_prefix}-tfstate-${var.environment}")

  workloads = {
    finops_hub = {
      account_id          = "${var.name_prefix}-finops-hub"
      display_name        = "FinOps Hub Read-Only Collector"
      description         = "Workload Identity service account for Clearspan FinOps Hub BigQuery FOCUS 1.1 and recommender collection."
      k8s_namespace       = var.finops_hub_k8s_namespace
      k8s_service_account = var.finops_hub_k8s_service_account
      bigquery_reader     = true
      project_roles = [
        "roles/bigquery.dataViewer",
        "roles/bigquery.jobUser",
        "roles/cloudasset.viewer",
        "roles/recommender.viewer",
        "roles/monitoring.viewer",
      ]
      org_roles = [
        "roles/cloudasset.viewer",
        "roles/recommender.viewer",
      ]
    }
    platform_field_guide = {
      account_id          = "${var.name_prefix}-field-guide"
      display_name        = "Platform Field Guide Read-Only Assessor"
      description         = "Workload Identity service account for Clearspan Platform Field Guide architecture and FinOps assessments."
      k8s_namespace       = var.platform_field_guide_k8s_namespace
      k8s_service_account = var.platform_field_guide_k8s_service_account
      bigquery_reader     = true
      project_roles = [
        "roles/cloudasset.viewer",
        "roles/recommender.viewer",
        "roles/container.clusterViewer",
        "roles/monitoring.viewer",
      ]
      org_roles = [
        "roles/cloudasset.viewer",
        "roles/recommender.viewer",
      ]
    }
    gcp_drift_detector = {
      account_id          = "${var.name_prefix}-drift-detect"
      display_name        = "GCP Drift Detector Read-Only Auditor"
      description         = "Workload Identity service account for Clearspan GCP Drift Detector read-only configuration drift auditing."
      k8s_namespace       = var.gcp_drift_detector_k8s_namespace
      k8s_service_account = var.gcp_drift_detector_k8s_service_account
      bigquery_reader     = false
      project_roles = concat(
        [
          "roles/cloudasset.viewer",
          "roles/recommender.viewer",
          "roles/iam.securityReviewer",
        ],
        var.grant_legacy_viewer_role ? ["roles/viewer"] : []
      )
      org_roles = [
        "roles/cloudasset.viewer",
      ]
    }
  }

  bigquery_reader_workloads = {
    for k, v in local.workloads : k => v if v.bigquery_reader
  }

  workload_project_role_bindings = merge([
    for workload_key, cfg in local.workloads : {
      for role in cfg.project_roles :
      "${workload_key}:${role}" => {
        workload_key = workload_key
        role         = role
      }
    }
  ]...)

  workload_org_role_bindings = var.organization_id == null ? {} : merge([
    for workload_key, cfg in local.workloads : {
      for role in cfg.org_roles :
      "${workload_key}:${role}" => {
        workload_key = workload_key
        role         = role
      }
    }
  ]...)
}

# ------------------------------------------------------------------------------
# Dedicated Keyless Workload Identity Service Accounts
# ------------------------------------------------------------------------------

resource "google_service_account" "workload" {
  for_each = local.workloads

  project      = var.project_id
  account_id   = each.value.account_id
  display_name = each.value.display_name
  description  = each.value.description
}

resource "google_project_iam_member" "workload_roles" {
  for_each = local.workload_project_role_bindings

  project = var.project_id
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.workload[each.value.workload_key].email}"
}

resource "google_organization_iam_member" "workload_org_roles" {
  for_each = local.workload_org_role_bindings

  org_id = var.organization_id
  role   = each.value.role
  member = "serviceAccount:${google_service_account.workload[each.value.workload_key].email}"
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each = local.workloads

  service_account_id = google_service_account.workload[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${local.workload_identity_pool_project}.svc.id.goog[${each.value.k8s_namespace}/${each.value.k8s_service_account}]"
}

# ------------------------------------------------------------------------------
# BigQuery FinOps FOCUS 1.1 Dataset & Parameterized SQL View
# ------------------------------------------------------------------------------

resource "google_bigquery_dataset" "finops_focus" {
  project       = var.project_id
  dataset_id    = var.focus_dataset_id
  friendly_name = "FinOps FOCUS 1.1 (${var.environment})"
  description   = "Standardized FinOps FOCUS 1.1 cost reconciliation dataset managed by Terraform."
  location      = var.dataset_location
  labels        = local.common_labels

  access {
    role          = "OWNER"
    special_group = "projectOwners"
  }

  dynamic "access" {
    for_each = local.bigquery_reader_workloads
    content {
      role          = "READER"
      user_by_email = google_service_account.workload[access.key].email
    }
  }

  dynamic "access" {
    for_each = toset(var.dataset_reader_groups)
    content {
      role           = "READER"
      group_by_email = access.value
    }
  }

  dynamic "default_encryption_configuration" {
    for_each = var.kms_key_name != null ? [var.kms_key_name] : []
    content {
      kms_key_name = default_encryption_configuration.value
    }
  }
}

resource "google_bigquery_table" "focus_v1_1" {
  project             = var.project_id
  dataset_id          = google_bigquery_dataset.finops_focus.dataset_id
  table_id            = var.focus_view_id
  description         = "FinOps FOCUS 1.1 standardized billing view over Cloud Billing detailed usage export."
  deletion_protection = var.focus_view_deletion_protection
  labels              = local.common_labels

  view {
    query = templatefile("${path.module}/templates/focus_v1_1_view.sql.tftpl", {
      source_detailed_billing_table = var.source_detailed_billing_table
    })
    use_legacy_sql = false
  }
}

# ------------------------------------------------------------------------------
# Optional Hardened GCS Remote State Bucket
# ------------------------------------------------------------------------------

resource "google_storage_bucket" "tfstate" {
  count = var.create_state_bucket ? 1 : 0

  project                     = var.project_id
  name                        = local.state_bucket_name
  location                    = var.region
  storage_class               = "STANDARD"
  force_destroy               = false
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  labels                      = local.common_labels

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = var.state_bucket_noncurrent_retention_days
      num_newer_versions         = var.state_bucket_num_newer_versions
      with_state                 = "ARCHIVED"
    }
    action {
      type = "Delete"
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

  dynamic "encryption" {
    for_each = var.kms_key_name != null ? [var.kms_key_name] : []
    content {
      default_kms_key_name = encryption.value
    }
  }

  dynamic "logging" {
    for_each = var.state_bucket_log_bucket != null ? [var.state_bucket_log_bucket] : []
    content {
      log_bucket        = logging.value
      log_object_prefix = "gcs-access-logs/${local.state_bucket_name}/"
    }
  }
}

# ------------------------------------------------------------------------------
# Optional Pub/Sub Spend Alert Topic & Cloud Billing Budget
# ------------------------------------------------------------------------------

resource "google_pubsub_topic" "budget_alerts" {
  count = var.create_budget_alerts ? 1 : 0

  project                    = var.project_id
  name                       = "${var.name_prefix}-finops-budget-alerts-${var.environment}"
  kms_key_name               = var.kms_key_name
  message_retention_duration = "604800s"
  labels                     = local.common_labels
}

resource "google_billing_budget" "finops" {
  count = var.create_budget_alerts && var.billing_account_id != null ? 1 : 0

  billing_account = var.billing_account_id
  display_name    = "${var.name_prefix}-finops-budget-${var.environment}"

  budget_filter {
    projects               = length(var.budget_scope_projects) > 0 ? var.budget_scope_projects : null
    credit_types_treatment = "INCLUDE_ALL_CREDITS"
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency_code
      units         = tostring(var.monthly_budget_usd)
    }
  }

  dynamic "threshold_rules" {
    for_each = var.budget_threshold_percents
    content {
      threshold_percent = threshold_rules.value
      spend_basis       = "CURRENT_SPEND"
    }
  }

  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  all_updates_rule {
    pubsub_topic                   = google_pubsub_topic.budget_alerts[0].id
    schema_version                 = "1.0"
    disable_default_iam_recipients = var.disable_default_budget_iam_recipients
  }
}
