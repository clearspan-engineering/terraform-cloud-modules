output "cluster_id" {
  description = "Full resource ID of the GKE cluster."
  value       = google_container_cluster.this.id
}

output "cluster_name" {
  description = "Name of the GKE cluster."
  value       = google_container_cluster.this.name
}

output "cluster_endpoint" {
  description = "IP address of the GKE Kubernetes API control plane endpoint."
  value       = google_container_cluster.this.endpoint
}

output "cluster_ca_certificate" {
  description = "Base64-encoded public CA certificate of the GKE cluster."
  value       = google_container_cluster.this.master_auth[0].cluster_ca_certificate
  sensitive   = true
}

output "cluster_location" {
  description = "GCP region or zone where the GKE cluster is located."
  value       = google_container_cluster.this.location
}

output "node_service_account_email" {
  description = "Email address of the dedicated least-privilege GKE node service account."
  value       = google_service_account.node_sa.email
}

output "workload_identity_pool" {
  description = "GKE Workload Identity Federation pool identifier (<project_id>.svc.id.goog)."
  value       = "${var.project_id}.svc.id.goog"
}

output "finops_labels" {
  description = "Standardized FinOps attribution labels applied to the cluster and node pools."
  value       = local.finops_labels
}

output "system_node_pool_name" {
  description = "Name of the On-Demand system node pool."
  value       = google_container_node_pool.system.name
}

output "workload_node_pool_name" {
  description = "Name of the optional workload node pool, or null if disabled."
  value       = var.enable_workload_pool ? google_container_node_pool.workload[0].name : null
}
