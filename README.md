# Clearspan Terraform Cloud Modules (`terraform-cloud-modules`)

[![CI](https://github.com/clearspan-engineering/terraform-cloud-modules/actions/workflows/ci.yml/badge.svg)](https://github.com/clearspan-engineering/terraform-cloud-modules/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
![Terraform](https://img.shields.io/badge/Terraform%20%7C%20OpenTofu-%3E%3D1.5.7-7B42BC?logo=terraform&logoColor=white)
![Clouds](https://img.shields.io/badge/GCP%20%2B%20AWS-Zero--Trust%20%7C%20AI%20GPU%20%7C%20FinOps-00ADD8)

> **Security-hardened, FinOps-labeled Terraform & OpenTofu modules for private GKE (Dataplane V2 / Cilium), GKE GPU inference pools, GCP FinOps FOCUS 1.1 landing zones, and AWS EKS (Cilium eBPF + Karpenter v1)—tested in CI with native `terraform test`, `tflint`, and `trivy config`.**

[Architecture (C4)](docs/ARCHITECTURE.md) · [Security Policy](SECURITY.md) · [GCP GKE Zero-Trust](modules/gcp-gke-zero-trust/README.md) · [GCP AI GPU Pool](modules/gcp-ai-gpu-pool/README.md) · [GCP FinOps Foundation](modules/gcp-finops-foundation/README.md) · [AWS EKS Zero-Trust](modules/aws-eks-zero-trust/README.md)

---

## System Context (C4 Level 1)

```mermaid
flowchart LR
    eng(["<b>Platform / Cloud Engineer</b><br/><i>[Person]</i>"])
    ci["<b>GitOps / CI Pipeline</b><br/><i>Terraform / OpenTofu + Trivy + TFLint</i>"]
    mods["<b>terraform-cloud-modules</b><br/><i>[Module Catalog]</i><br/>4 Composable Production Modules"]
    gcp["<b>Google Cloud Platform</b><br/><i>GKE · GPUs · BigQuery FOCUS · GCS</i>"]
    aws["<b>Amazon Web Services</b><br/><i>EKS · Cilium · Karpenter · KMS</i>"]
    suite["<b>Clearspan OSS Runtime Suite</b><br/><i>finops-hub · vllm-queue-scaler ·<br/>llm-cost-router · platform-field-guide</i>"]

    eng -- "PR review &amp; plan" --> ci
    ci -- "Consumes pinned git ref" --> mods
    mods -- "Provisions hardened GCP foundation" --> gcp
    mods -- "Provisions hardened AWS foundation" --> aws
    gcp -- "Workload Identity &amp; FOCUS 1.1" --> suite
    aws -- "Pod Identity &amp; Karpenter Spot" --> suite

    classDef person fill:#08427b,stroke:#052e56,color:#ffffff
    classDef system fill:#1168bd,stroke:#0b4884,color:#ffffff
    classDef external fill:#6b7280,stroke:#4b5563,color:#ffffff
    classDef suite fill:#047857,stroke:#065f46,color:#ffffff
    class eng person
    class mods,ci system
    class gcp,aws external
    class suite suite
```

## Module Catalog & Stack Architecture (C4 Level 2)

```mermaid
flowchart TB
    subgraph gcp_layer ["Google Cloud Modules"]
        gke["<b>modules/gcp-gke-zero-trust</b><br/>Private GKE · Dataplane V2 (Cilium) ·<br/>Workload Identity · Binary Auth · CMEK"]
        gpu["<b>modules/gcp-ai-gpu-pool</b><br/>L4 / L40S / A100 / H100 Spot+OD Pools ·<br/>GCS Model Cache · GPU Budget Guardrail"]
        fin["<b>modules/gcp-finops-foundation</b><br/>BigQuery FOCUS 1.1 View · Read-Only WI SAs ·<br/>Billing Budgets · Hardened State Bucket"]
    end

    subgraph aws_layer ["AWS Module"]
        eks["<b>modules/aws-eks-zero-trust</b><br/>Private EKS · Cilium Kube-Proxy Replacement ·<br/>Karpenter v1 SQS/IAM · KMS + IMDSv2"]
    end

    gke --> gpu
    fin -. "Billing &amp; CAI visibility" .-> gke
    fin -. "GPU spend alerts" .-> gpu

    classDef gcp fill:#2563eb,stroke:#1d4ed8,color:#ffffff
    classDef aws fill:#d97706,stroke:#b45309,color:#ffffff
    class gke,gpu,fin gcp
    class eks aws
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for C4 Level 3 resource topologies, security controls, and Architecture Decision Records.

---

## Modules Included

| Module | Cloud | What It Provisions | Companion Clearspan Tools |
|---|---|---|---|
| [`modules/gcp-gke-zero-trust`](modules/gcp-gke-zero-trust/README.md) | GCP | Private GKE cluster with Dataplane V2 (Cilium eBPF), Workload Identity, Shielded Nodes, Binary Authorization, CMEK etcd encryption, Gateway API, dedicated least-privilege node SA, and On-Demand + Spot pools with mandatory FinOps labels. | `gke-agentic-platform`, `kubernetes-version-tracker`, `supply-chain-reporter`, `kube-upgrade-preflight` |
| [`modules/gcp-ai-gpu-pool`](modules/gcp-ai-gpu-pool/README.md) | GCP | GKE GPU inference node pools (`l4-1x`, `l4-4x`, `l40s-1x`, `a100-80gb-1x`, `h100-80gb-1x`), Spot burst pool, optional GPU time-sharing/MPS, GPU taints, CMEK-ready GCS model-weight bucket with read-only Workload Identity SA, and Cloud Billing Budget guardrail. | `vllm-queue-scaler`, `llm-cost-router`, `inference-slo-bench`, `mcp-guard` |
| [`modules/gcp-finops-foundation`](modules/gcp-finops-foundation/README.md) | GCP | BigQuery dataset + **FinOps FOCUS 1.1 SQL view**, least-privilege read-only Workload Identity SAs for `finops-hub`, `platform-field-guide`, and `gcp-drift-detector`, Cloud Billing Budgets + Pub/Sub alerts, and a hardened GCS Terraform state bucket. | `finops-hub`, `platform-field-guide`, `gcp-drift-detector` |
| [`modules/aws-eks-zero-trust`](modules/aws-eks-zero-trust/README.md) | AWS | Private AWS EKS cluster with rotating KMS secret/log/SQS encryption, all 5 control-plane audit log streams, IMDSv2-only launch template, Cilium eBPF kube-proxy replacement mode, EKS Pod Identity, and Karpenter v1 IAM + EventBridge/SQS interruption queue. | `k8s-finops-xray`, `ebpf-netpol-audit`, `kube-upgrade-preflight` |

---

## Quick Usage (Git Subdirectory Source)

Pin any module to a release tag or commit SHA directly in Terraform (`>= 1.5.7`) or OpenTofu (`>= 1.9`):

```hcl
module "gke_platform" {
  source = "git::https://github.com/clearspan-engineering/terraform-cloud-modules.git//modules/gcp-gke-zero-trust?ref=v0.1.0"

  project_id   = "my-gcp-platform-prod"
  location     = "us-east1"
  cluster_name = "prod-platform-us-east1"
  network      = "projects/my-vpc-host/global/networks/shared-vpc"
  subnetwork   = "projects/my-vpc-host/regions/us-east1/subnetworks/gke-nodes"

  pods_secondary_range_name     = "gke-pods"
  services_secondary_range_name = "gke-services"
  master_authorized_networks = [
    { cidr_block = "10.20.0.0/16", display_name = "corp-vpn" }
  ]

  environment = "prod"
  team        = "platform-engineering"
  cost_center = "cc-platform-001"
}
```

See each module's `examples/` directory for complete copy-paste configurations.

---

## Local Validation & Testing

```bash
# Format check across all modules
make fmt-check

# Validate all 4 modules (no cloud credentials required)
make validate

# Run native Terraform mock provider tests (Terraform >= 1.7 / OpenTofu >= 1.9)
make test
```

CI runs `terraform fmt -check`, `terraform validate`, `terraform test` (mock providers), `tflint`, and `trivy config --severity HIGH,CRITICAL` across all four modules on every push and pull request.

---

## Security & Governance

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — C4 L1–L3 diagrams & ADRs
- [SECURITY.md](SECURITY.md) — Enforced Trivy/CIS baseline & vulnerability disclosure
- [LICENSE](LICENSE) — Apache License 2.0

---

### Maintained by [Clearspan Engineering](https://clearspanengineering.com)

Free to self-host under Apache License 2.0 with zero vendor lock-in. Need custom GCP/AWS Terraform landing zones, GKE/EKS migration engineering, GPU inference infrastructure, or ongoing IaC stewardship? Contact James Greene at [james.greene@clearspanengineering.com](mailto:james.greene@clearspanengineering.com).
