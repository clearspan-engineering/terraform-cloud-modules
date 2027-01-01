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
  project = "acme-finops-prod"
  region  = "us-central1"
}

module "gcp_finops_foundation" {
  source = "../../"

  project_id                    = "acme-finops-prod"
  region                        = "us-central1"
  dataset_location              = "US"
  name_prefix                   = "acme"
  environment                   = "prod"
  cost_center                   = "cc-4200-platform"
  team                          = "finops-platform"
  source_detailed_billing_table = "acme-billing-export.billing_export.gcp_billing_export_resource_v1_01ABCD_23EFGH_45IJKL"
  dataset_reader_groups         = ["finops-analysts@example.com"]
  organization_id               = "123456789012"
  billing_account_id            = "01ABCD-23EFGH-45IJKL"
  monthly_budget_usd            = 25000
  create_state_bucket           = true
  create_budget_alerts          = true
}

output "focus_view_fqdn" {
  description = "Fully-qualified FOCUS 1.1 BigQuery view ID."
  value       = module.gcp_finops_foundation.focus_view_fqdn
}

output "workload_service_accounts" {
  description = "Workload Identity service accounts provisioned for assessment and FinOps tools."
  value       = module.gcp_finops_foundation.workload_service_account_emails
}
