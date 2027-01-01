# GCP AI GPU Node Pool & Model Cache (`gcp-ai-gpu-pool`)

Production-grade Terraform module for attaching security-hardened NVIDIA GPU node pools, a private GCS model weights cache, Workload Identity bindings for vLLM, and optional Cloud Billing spend guardrails to an existing GKE cluster.

## Supported GPU Presets

| Preset | Compute Engine Machine Type | Accelerator Type | GPUs / Node | Total VRAM |
|--------|-----------------------------|------------------|-------------|------------|
| `l4-1x` | `g2-standard-8` | `nvidia-l4` | 1 | 24 GiB |
| `l4-4x` | `g2-standard-48` | `nvidia-l4` | 4 | 96 GiB |
| `l40s-1x` | `g2-standard-24` *(dual-L4 Ada Lovelace 48 GiB equivalent)* | `nvidia-l4` | 2 | 48 GiB |
| `a100-80gb-1x` | `a2-ultragpu-1g` | `nvidia-a100-80gb` | 1 | 80 GiB |
| `h100-80gb-1x` | `a3-highgpu-1g` | `nvidia-h100-80gb` | 1 | 80 GiB |

## Security & FinOps Defaults

- **Hardened GPU Nodes**: Dedicated least-privilege node SA (no default Compute SA, no `cloud-platform` OAuth scope), Shielded VMs (Secure Boot + Integrity Monitoring), `GKE_METADATA`, `COS_CONTAINERD`, disabled legacy metadata endpoints, automatic driver installation, and `nvidia.com/gpu=present:NO_SCHEDULE` taints.
- **Scale-to-Zero & Spot Burst**: Primary On-Demand pool supports `min_node_count = 0` with `location_policy = "ANY"`; optional Spot GPU burst pool scales from `0` to `spot_max_node_count`.
- **Private Model Weights Bucket**: Enforces `uniform_bucket_level_access = true`, `public_access_prevention = "enforced"`, object versioning, optional CMEK encryption, lifecycle cleanup of incomplete uploads and old versions, and read-only (`roles/storage.objectViewer`) access bound via Workload Identity to the vLLM Kubernetes ServiceAccount.
- **GPU Spend Guardrail**: Optional `google_billing_budget` alerting at 50%, 80%, and 100% actual spend plus 100% forecasted monthly spend.

## Usage

```hcl
module "vllm_l4_pool" {
  source = "git::https://github.com/clearspan-engineering/terraform-cloud-modules.git//modules/gcp-ai-gpu-pool?ref=v1.0.0"

  project_id   = "my-gcp-project-prod"
  cluster_name = "platform-prod-gke"
  location     = "us-central1"
  pool_name    = "vllm-l4"
  gpu_preset   = "l4-1x"

  min_node_count         = 0
  max_node_count         = 4
  enable_spot_burst_pool = true
  spot_max_node_count    = 4

  environment        = "prod"
  team               = "ml-platform"
  cost_center        = "cc-2088"
  billing_account_id = "012345-6789AB-CDEF01"
  monthly_budget_usd = 2000
}
```

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.5.7 |
| google | >= 5.40, < 7.0 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| `project_id` | GCP project ID hosting the GKE cluster and GPU resources | `string` | n/a | yes |
| `cluster_name` | Name of the existing GKE cluster | `string` | n/a | yes |
| `location` | GCP region or zone of the target GKE cluster | `string` | n/a | yes |
| `environment` | Deployment environment (`dev`, `staging`, `prod`) | `string` | n/a | yes |
| `team` | Owning team label for FinOps chargeback | `string` | n/a | yes |
| `cost_center` | Mandatory FinOps cost-center label | `string` | n/a | yes |
| `project_number` | Optional GCP project number for billing budget filters | `string` | `null` | no |
| `pool_name` | Base name for the GPU node pool and related resources | `string` | `"ai-gpu"` | no |
| `gpu_preset` | Hardware preset (`l4-1x`, `l4-4x`, `l40s-1x`, `a100-80gb-1x`, `h100-80gb-1x`) | `string` | `"l4-1x"` | no |
| `gpu_driver_version` | GKE GPU driver auto-install mode (`DEFAULT`, `LATEST`, `INSTALLATION_DISABLED`) | `string` | `"DEFAULT"` | no |
| `gpu_sharing_strategy` | GPU sharing mode (`NONE`, `TIME_SHARING`, `MPS`) | `string` | `"NONE"` | no |
| `max_shared_clients_per_gpu` | Max containers sharing one GPU when sharing is enabled (`2`-`48`) | `number` | `2` | no |
| `mig_partition_size` | Optional NVIDIA MIG partition profile (for example, `3g.40gb`) | `string` | `null` | no |
| `min_node_count` | Minimum nodes per zone for the primary On-Demand pool (`0` = scale-to-zero) | `number` | `0` | no |
| `max_node_count` | Maximum nodes per zone for the primary On-Demand pool | `number` | `4` | no |
| `disk_size_gb` | Boot disk size in GiB for GPU nodes | `number` | `200` | no |
| `disk_type` | Boot disk type (`pd-balanced` or `pd-ssd`) | `string` | `"pd-ssd"` | no |
| `enable_spot_burst_pool` | Provision an optional scale-to-zero Spot GPU burst node pool | `bool` | `false` | no |
| `spot_max_node_count` | Maximum nodes per zone for the Spot burst pool | `number` | `4` | no |
| `bucket_location` | GCS location for the private model cache bucket | `string` | `"US"` | no |
| `model_cache_bucket_name` | Explicit GCS bucket name (defaults to `<project_id>-<pool_name>-models`) | `string` | `null` | no |
| `kms_key_name` | Optional Cloud KMS CryptoKey ID for CMEK encryption on the model cache bucket | `string` | `null` | no |
| `bucket_force_destroy` | Delete stored objects when destroying the model cache bucket | `bool` | `false` | no |
| `vllm_kubernetes_namespace` | Kubernetes namespace hosting vLLM pods | `string` | `"ai-serving"` | no |
| `vllm_kubernetes_service_account` | Kubernetes ServiceAccount name bound to the vLLM GSA | `string` | `"vllm-server"` | no |
| `additional_labels` | Extra labels merged with mandatory FinOps labels | `map(string)` | `{}` | no |
| `billing_account_id` | Optional GCP billing account ID (`XXXXXX-XXXXXX-XXXXXX`) for GPU spend alerts | `string` | `null` | no |
| `monthly_budget_usd` | Monthly GPU spend budget threshold in USD | `number` | `1500` | no |
| `budget_notification_channels` | Optional Cloud Monitoring notification channel IDs for budget alerts | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| `primary_node_pool_name` | Name of the primary On-Demand GPU node pool |
| `spot_burst_node_pool_name` | Name of the optional Spot GPU burst pool (`null` if disabled) |
| `selected_gpu_spec` | Resolved `machine_type`, `accelerator_type`, `accelerator_count`, and `vram_gb` |
| `gpu_node_service_account_email` | Email of the dedicated GPU node service account |
| `model_cache_bucket_name` | Name of the hardened private GCS model weights cache bucket |
| `model_cache_bucket_url` | GCS URL (`gs://<bucket>`) of the model cache bucket |
| `vllm_service_account_email` | Email of the vLLM Workload Identity GSA |
| `billing_budget_id` | Resource ID of the optional GPU billing budget (`null` if disabled) |
| `finops_labels` | Standardized FinOps attribution labels applied to all resources |
