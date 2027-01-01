# GCP Zero-Trust GKE Cluster (`gcp-gke-zero-trust`)

Production-grade, security-hardened Google Kubernetes Engine (GKE) Terraform module designed for zero-trust enterprise and AI workloads.

## Security & Platform Defaults

- **Dataplane V2 (`ADVANCED_DATAPATH`)**: Cilium eBPF-native network policy enforcement and observability without legacy `network_policy` conflicts.
- **Private Control Plane & Nodes**: Private nodes (`enable_private_nodes = true`), private control plane endpoint enabled by default, VPC-native IP aliasing, and explicit `master_authorized_networks` validation rejecting `0.0.0.0/0` and `::/0`.
- **Workload Identity & Node Hardening**: Workload Identity Federation (`<project_id>.svc.id.goog`), `GKE_METADATA`, Shielded GKE Nodes with Secure Boot & Integrity Monitoring, `COS_CONTAINERD`, disabled legacy metadata endpoints (`disable-legacy-endpoints = "true"`), disabled legacy ABAC, and disabled client certificates.
- **Supply Chain & Runtime Posture**: Binary Authorization (`PROJECT_SINGLETON_POLICY_ENFORCE`), GKE Security Posture (`BASIC` + `VULNERABILITY_BASIC`), optional Cloud KMS etcd encryption, and GKE Gateway API (`CHANNEL_STANDARD`).
- **Least-Privilege Dedicated Node SA**: Dedicated `google_service_account` with scoped IAM roles and minimal OAuth scopes (no default Compute SA, no `cloud-platform` scope).
- **Observability & FinOps**: Cloud Logging (`SYSTEM_COMPONENTS`, `WORKLOADS`), Managed Prometheus, and mandatory FinOps attribution labels (`team`, `cost-center`, `environment`, `managed-by`).

## Usage

```hcl
module "gke_zero_trust" {
  source = "git::https://github.com/clearspan-engineering/terraform-cloud-modules.git//modules/gcp-gke-zero-trust?ref=v1.0.0"

  project_id                    = "my-gcp-project-prod"
  cluster_name                  = "platform-prod-gke"
  location                      = "us-central1"
  network                       = "projects/my-gcp-project-prod/global/networks/prod-vpc"
  subnetwork                    = "projects/my-gcp-project-prod/regions/us-central1/subnetworks/gke-nodes"
  pods_secondary_range_name     = "gke-pods"
  services_secondary_range_name = "gke-services"

  master_authorized_networks = [
    {
      cidr_block   = "10.10.0.0/24"
      display_name = "corp-bastion-subnet"
    }
  ]

  environment = "prod"
  team        = "platform-engineering"
  cost_center = "cc-1042"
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
| `project_id` | GCP project ID where the cluster and node SA are created | `string` | n/a | yes |
| `cluster_name` | Name of the GKE cluster | `string` | n/a | yes |
| `location` | GCP region (HA) or zone where the cluster is deployed | `string` | n/a | yes |
| `network` | VPC network name or `self_link` | `string` | n/a | yes |
| `subnetwork` | Subnetwork name or `self_link` with secondary IP ranges | `string` | n/a | yes |
| `pods_secondary_range_name` | Secondary IP range name for pods | `string` | n/a | yes |
| `services_secondary_range_name` | Secondary IP range name for services | `string` | n/a | yes |
| `environment` | Deployment environment (`dev`, `staging`, `prod`) | `string` | n/a | yes |
| `team` | Owning team label for FinOps chargeback | `string` | n/a | yes |
| `cost_center` | Mandatory FinOps cost-center label | `string` | n/a | yes |
| `master_ipv4_cidr_block` | Private `/28` CIDR for the GKE control plane | `string` | `"172.16.0.0/28"` | no |
| `enable_private_endpoint` | Restrict Kubernetes API endpoint to private IPs only | `bool` | `true` | no |
| `master_authorized_networks` | Trusted CIDR blocks allowed to reach the control plane (rejects `0.0.0.0/0`) | `list(object)` | `[{"cidr_block": "10.0.0.0/8", "display_name": "rfc1918-internal-network"}]` | no |
| `additional_labels` | Extra labels merged with mandatory FinOps labels | `map(string)` | `{}` | no |
| `release_channel` | GKE release channel (`RAPID`, `REGULAR`, `STABLE`) | `string` | `"REGULAR"` | no |
| `binary_authorization_mode` | Binary Authorization mode (`PROJECT_SINGLETON_POLICY_ENFORCE` or `DISABLED`) | `string` | `"PROJECT_SINGLETON_POLICY_ENFORCE"` | no |
| `etcd_kms_key_name` | Optional Cloud KMS CryptoKey ID for application-layer etcd encryption | `string` | `null` | no |
| `deletion_protection` | Prevent accidental cluster destruction via Terraform | `bool` | `true` | no |
| `enable_gcs_fuse_csi_driver` | Enable Cloud Storage FUSE CSI driver addon | `bool` | `true` | no |
| `system_node_machine_type` | Machine type for the On-Demand system node pool | `string` | `"e2-standard-4"` | no |
| `system_node_min_count` | Minimum nodes per zone for the system node pool | `number` | `1` | no |
| `system_node_max_count` | Maximum nodes per zone for the system node pool | `number` | `3` | no |
| `system_node_disk_size_gb` | Boot disk size in GiB for system nodes | `number` | `100` | no |
| `system_node_disk_type` | Boot disk type for system nodes (`pd-standard`, `pd-balanced`, `pd-ssd`) | `string` | `"pd-balanced"` | no |
| `enable_workload_pool` | Provision an optional general-purpose workload node pool | `bool` | `true` | no |
| `workload_node_spot` | Use Spot VMs for the optional workload node pool | `bool` | `false` | no |
| `workload_node_machine_type` | Machine type for the optional workload node pool | `string` | `"n2-standard-4"` | no |
| `workload_node_min_count` | Minimum nodes per zone for the workload pool (supports `0`) | `number` | `0` | no |
| `workload_node_max_count` | Maximum nodes per zone for the workload pool | `number` | `10` | no |
| `workload_node_disk_size_gb` | Boot disk size in GiB for workload nodes | `number` | `100` | no |
| `workload_node_disk_type` | Boot disk type for workload nodes | `string` | `"pd-balanced"` | no |

## Outputs

| Name | Description |
|------|-------------|
| `cluster_id` | Full resource ID of the GKE cluster |
| `cluster_name` | Name of the GKE cluster |
| `cluster_endpoint` | IP address of the Kubernetes API control plane endpoint |
| `cluster_ca_certificate` | Base64-encoded public CA certificate (sensitive) |
| `cluster_location` | GCP region or zone of the cluster |
| `node_service_account_email` | Email of the dedicated least-privilege GKE node service account |
| `workload_identity_pool` | GKE Workload Identity Federation pool (`<project_id>.svc.id.goog`) |
| `finops_labels` | Standardized FinOps attribution labels applied to all resources |
| `system_node_pool_name` | Name of the On-Demand system node pool |
| `workload_node_pool_name` | Name of the optional workload node pool (`null` if disabled) |
