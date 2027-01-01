# Security Policy

## Supported Versions

All modules on the `main` branch and latest tagged releases receive security updates.

## Security Baseline Enforced Across All Modules

Every module in `terraform-cloud-modules` is validated on every pull request with `terraform validate`, native `terraform test`, `tflint`, and `trivy config` (blocking on `HIGH` and `CRITICAL` misconfigurations):

- **Zero Public Control Planes or Open CIDRs:** Private cluster endpoints and explicit `master_authorized_networks` / `public_access_cidrs` validation rejecting `0.0.0.0/0`.
- **Workload Identity & Pod Identity Only:** No static cloud service account JSON keys or long-lived IAM access keys; legacy instance metadata endpoints disabled (`disable-legacy-endpoints = "true"` on GKE, IMDSv2 `http_tokens = "required"` on EKS).
- **Encryption at Rest:** KMS envelope encryption for Kubernetes Secrets / etcd, rotating KMS keys (`enable_key_rotation = true`), CMEK-ready GCS buckets with `uniform_bucket_level_access` and `public_access_prevention = "enforced"`.
- **FinOps & Audit Guardrails:** Mandatory `team`, `cost-center`, and `environment` attribution labels/tags and built-in Cloud Billing Budgets where spend can spike (GPU pools and FinOps landing zones).

## Reporting a Vulnerability

If you discover a security misconfiguration or vulnerability in any module, please report it responsibly to:

- **Email:** [james.greene@clearspanengineering.com](mailto:james.greene@clearspanengineering.com)
- **Expected Response:** Within 48 hours

Please do not open public GitHub issues for undisclosed security vulnerabilities.
