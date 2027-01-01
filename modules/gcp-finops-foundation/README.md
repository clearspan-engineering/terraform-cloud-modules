# GCP FinOps Foundation Module (`gcp-finops-foundation`)

Security-hardened Terraform module provisioning the GCP FinOps & read-only platform assessment foundation for Clearspan Engineering's `finops-hub`, `platform-field-guide`, and `gcp-drift-detector` toolchain.

## What This Module Provisions

- **FinOps FOCUS 1.1 BigQuery Dataset & SQL View (`finops_focus.focus_v1_1`)**: Parameterized Standard SQL view over the Cloud Billing detailed usage export projecting `ListCost`, `ContractedCost`, `BilledCost`, amortized `EffectiveCost`, `ChargeCategory`, `ChargeClass`, `PricingCategory`, `CommitmentDiscount*`, `CapacityReservation*`, official `ServiceCategory`, `BillingPeriodStart/End`, `ChargePeriodStart/End`, and JSON-encoded `Tags`.
- **Keyless Workload Identity Service Accounts**: Dedicated Google Service Accounts for `finops-hub`, `platform-field-guide`, and `gcp-drift-detector` bound to their GKE Kubernetes ServiceAccounts via `roles/iam.workloadIdentityUser` — zero static JSON keys, strictly scoped read-only IAM roles (`roles/bigquery.dataViewer`, `roles/bigquery.jobUser`, `roles/cloudasset.viewer`, `roles/recommender.viewer`, `roles/monitoring.viewer`, `roles/container.clusterViewer`, `roles/iam.securityReviewer`, plus an opt-in `grant_legacy_viewer_role` toggle).
- **Hardened GCS Remote State Bucket (optional, default enabled)**: Enforces `uniform_bucket_level_access = true`, `public_access_prevention = "enforced"`, object versioning, 30-day noncurrent version retention, incomplete multipart upload cleanup, and optional Cloud KMS CMEK encryption.
- **FinOps Budget Alerting (optional)**: Cloud Pub/Sub spend-alert topic (with optional CMEK) and Cloud Billing Budget configured with current and forecasted spend thresholds.

## Security & Compliance Posture

| Control | Implementation |
| --- | --- |
| Zero static credentials | Keyless GKE Workload Identity Federation (`roles/iam.workloadIdentityUser`) |
| BigQuery dataset ACLs | Explicit `OWNER` (`projectOwners`) and `READER` bindings; never `allUsers` or `allAuthenticatedUsers` |
| State bucket hardening | UBLA enabled, public access prevention `enforced`, versioning enabled, `force_destroy = false` |
| Encryption at rest | Optional CMEK (`kms_key_name`) applied across BigQuery, GCS, and Pub/Sub |
| FinOps cost attribution | Mandatory validated `environment`, `cost_center`, and `team` labels on all resources |

## Usage

```hcl
module "gcp_finops_foundation" {
  source = "git::https://github.com/clearspan-engineering/terraform-cloud-modules.git//modules/gcp-finops-foundation?ref=v1.0.0"

  project_id                    = "acme-finops-prod"
  region                        = "us-central1"
  dataset_location              = "US"
  environment                   = "prod"
  cost_center                   = "cc-4200-platform"
  team                          = "finops-platform"
  source_detailed_billing_table = "acme-billing.billing_export.gcp_billing_export_resource_v1_01ABCD_23EFGH_45IJKL"
  billing_account_id            = "01ABCD-23EFGH-45IJKL"
  monthly_budget_usd            = 25000
}
```

See [examples/assessment-onboarding/main.tf](examples/assessment-onboarding/main.tf) for a complete example.

## Requirements

| Name | Version |
| --- | --- |
| `terraform` | `>= 1.5.7` |
| `hashicorp/google` | `>= 5.40, < 7.0` |

## Key Inputs

| Name | Description | Type | Default | Required |
| --- | --- | --- | --- | --- |
| `project_id` | Target GCP project ID | `string` | n/a | yes |
| `environment` | Environment (`dev`, `staging`, `prod`, `sandbox`) | `string` | n/a | yes |
| `cost_center` | Mandatory FinOps cost center label | `string` | n/a | yes |
| `team` | Mandatory owning team label | `string` | n/a | yes |
| `source_detailed_billing_table` | Fully-qualified Cloud Billing detailed export table (`project.dataset.table`) | `string` | n/a | yes |
| `dataset_location` | BigQuery dataset location matching source export | `string` | `"US"` | no |
| `kms_key_name` | Optional Cloud KMS CryptoKey ID for CMEK | `string` | `null` | no |
| `organization_id` | Optional GCP Organization ID for org-wide read-only inventory | `string` | `null` | no |
| `grant_legacy_viewer_role` | Opt-in `roles/viewer` for `gcp-drift-detector` | `bool` | `false` | no |
| `create_state_bucket` | Provision hardened GCS Terraform state bucket | `bool` | `true` | no |
| `create_budget_alerts` | Provision Pub/Sub alert topic and optional billing budget | `bool` | `true` | no |
| `billing_account_id` | GCP Billing Account ID (`XXXXXX-XXXXXX-XXXXXX`) | `string` | `null` | no |
| `monthly_budget_usd` | Monthly spend threshold (whole currency units) | `number` | `5000` | no |

## Outputs

| Name | Description |
| --- | --- |
| `focus_dataset_id` | BigQuery dataset ID containing the FOCUS 1.1 view |
| `focus_view_fqdn` | Fully-qualified BigQuery view ID (`project.dataset.view`) |
| `workload_service_account_emails` | Map of Workload Identity SA emails (`finops_hub`, `platform_field_guide`, `gcp_drift_detector`) |
| `state_bucket_name` | Name of the hardened GCS state bucket (or `null`) |
| `budget_alerts_pubsub_topic_id` | Full Pub/Sub topic resource ID for budget alerts (or `null`) |
| `billing_budget_name` | Cloud Billing budget resource name (or `null`) |

## Verification

```bash
terraform init -backend=false
terraform validate
terraform test
```
