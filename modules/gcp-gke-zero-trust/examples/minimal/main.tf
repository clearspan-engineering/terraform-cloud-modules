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
  project = "clearspan-platform-prod"
  region  = "us-central1"
}

module "gke_zero_trust" {
  source = "../../"

  project_id                    = "clearspan-platform-prod"
  cluster_name                  = "zero-trust-prod"
  location                      = "us-central1"
  network                       = "projects/clearspan-platform-prod/global/networks/prod-vpc"
  subnetwork                    = "projects/clearspan-platform-prod/regions/us-central1/subnetworks/gke-subnet"
  pods_secondary_range_name     = "gke-pods"
  services_secondary_range_name = "gke-services"

  master_authorized_networks = [
    {
      cidr_block   = "10.20.0.0/24"
      display_name = "platform-bastion-cidr"
    }
  ]

  environment = "prod"
  team        = "platform-engineering"
  cost_center = "cc-1042"
}
