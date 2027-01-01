# Clearspan Terraform Cloud Modules — C4 Architecture & ADRs

## C4 Level 1 — System Context

`terraform-cloud-modules` provides Layer 1 cloud infrastructure building blocks for organizations adopting Kubernetes, self-hosted AI inference, and FinOps governance across GCP and AWS. Every module is designed to be consumed independently via Git subdirectory references and verified offline in CI using native Terraform mock provider tests (`*.tftest.hcl`), `tflint`, and `trivy config`.

```mermaid
flowchart LR
    ops(["<b>Platform / SRE Team</b><br/><i>[Person]</i>"])
    repo["<b>terraform-cloud-modules</b><br/><i>[IaC Monorepo]</i><br/>4 Hardened Modules + Mock Tests"]
    ci["<b>GitHub Actions CI</b><br/><i>fmt · validate · test · tflint · trivy</i>"]
    gcp["<b>Google Cloud Platform</b><br/><i>GKE · GPUs · BigQuery · GCS · IAM</i>"]
    aws["<b>Amazon Web Services</b><br/><i>EKS · KMS · SQS · EventBridge · IAM</i>"]

    ops -- "Opens PRs &amp; pins module tags" --> repo
    repo -- "Runs offline policy &amp; mock checks" --> ci
    ops -- "Applies via Terraform / OpenTofu" --> gcp
    ops -- "Applies via Terraform / OpenTofu" --> aws

    classDef person fill:#08427b,stroke:#052e56,color:#ffffff
    classDef sys fill:#1168bd,stroke:#0b4884,color:#ffffff
    classDef ext fill:#6b7280,stroke:#4b5563,color:#ffffff
    class ops person
    class repo,ci sys
    class gcp,aws ext
```

---

## C4 Level 2 — Multi-Cloud Module Composition

```mermaid
flowchart TB
    subgraph gcp ["Google Cloud Platform"]
        subgraph gke_mod ["modules/gcp-gke-zero-trust"]
            gke["Private GKE Cluster<br/>Dataplane V2 (Cilium) · WI · Binary Auth"]
            syspool["System Node Pool (On-Demand)<br/>Shielded + GKE_METADATA"]
            wkpool["Workload Node Pool (Spot/OD)<br/>FinOps Labels"]
        end

        subgraph gpu_mod ["modules/gcp-ai-gpu-pool"]
            gpupool["GPU Inference Node Pool<br/>L4 / L40S / A100 / H100 + Taints"]
            modelbkt[("GCS Model Cache Bucket<br/>CMEK + Public Access Prevented")]
            vllmsa["vLLM Workload Identity SA<br/>storage.objectViewer only"]
            gpubudget["Cloud Billing Budget Alert<br/>50% / 80% / 100% + Forecast"]
        end

        subgraph fin_mod ["modules/gcp-finops-foundation"]
            bqfocus[("BigQuery FOCUS 1.1 View<br/>List / Contracted / Billed / Effective")]
            wisa["Read-Only Workload Identity SAs<br/>finops-hub · field-guide · drift-detector"]
            statebkt[("Hardened GCS State Bucket<br/>Versioned + Uniform Access")]
            finbudget["Org FinOps Budget + Pub/Sub"]
        end

        gke --> syspool & wkpool & gpupool
        gpupool --> vllmsa --> modelbkt
        wisa --> bqfocus
    end

    subgraph aws ["Amazon Web Services"]
        subgraph eks_mod ["modules/aws-eks-zero-trust"]
            eks["Private EKS Cluster<br/>Cilium Kube-Proxy Replacement · 5 Audit Logs"]
            kms["Rotating KMS Key<br/>Secrets · CW Logs · SQS"]
            lt["IMDSv2-Only Launch Template<br/>System Managed Node Group"]
            karp["Karpenter v1 IAM + Pod Identity<br/>Encrypted SQS + EventBridge Spot Rules"]
        end
        eks --> lt & karp
        kms --> eks & karp
    end
```

---

## C4 Level 3 — Security & FinOps Guardrail Pipeline

```mermaid
flowchart LR
    var["<b>variables.tf</b><br/>Strict CIDR, env, preset &amp;<br/>cost_center validation blocks"]
    res["<b>main.tf</b><br/>Private endpoints, rotating KMS,<br/>least-privilege WI / Pod Identity"]
    test["<b>tests/*.tftest.hcl</b><br/>Native mock_provider plan tests<br/>(positive + expect_failures)"]
    scan["<b>CI Security Gate</b><br/>tflint + trivy config<br/>(fail on HIGH / CRITICAL)"]

    var --> res --> test --> scan

    classDef step fill:#1e40af,stroke:#1e3a8a,color:#ffffff
    class var,res,test,scan step
```

---

## Key Architecture Decision Records (ADRs)

### ADR-0001: Single Monorepo with Independently Versionable Subdirectory Modules
- **Decision:** Keep all four modules inside `modules/<name>` in one repository rather than four tiny repos.
- **Rationale:** Enterprise teams consume Terraform/OpenTofu modules via `git::https://...//modules/<name>?ref=vX.Y.Z`. A monorepo enforces one uniform CI security bar (`tflint`, `trivy config`, `terraform test`) and shared documentation without duplicating workflows.

### ADR-0002: Fail-Closed Validation at Plan Time (No `0.0.0.0/0`, Mandatory FinOps Attribution)
- **Decision:** Reject `0.0.0.0/0` in Kubernetes control-plane allowlists and require explicit `team`, `cost_center`, and `environment` inputs via Terraform `validation {}` blocks.
- **Rationale:** Catching exposed control planes and unattributed cloud spend during `terraform plan` prevents security drift and eliminates unallocated "Other" spend before resources ever exist.

### ADR-0003: Private-First Defaults with Explicit Workload Identity / Pod Identity
- **Decision:** Default GKE and EKS modules to private node/control-plane posture, disable legacy instance metadata endpoints (`disable-legacy-endpoints = "true"` / IMDSv2 `http_tokens = "required"`), and provision dedicated least-privilege service accounts/roles bound via GKE Workload Identity or EKS Pod Identity.
- **Rationale:** Eliminates static cloud credential sprawl and matches Trivy/CIS Kubernetes benchmarks out of the box.
