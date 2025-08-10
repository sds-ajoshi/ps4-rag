terraform {
  required_version = ">= 1.6.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.43"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}

# Enable required APIs (first run only)
resource "google_project_service" "services" {
  for_each = toset([
    "compute.googleapis.com",
    "iam.googleapis.com"
  ])
  project = var.project_id
  service = each.key
  disable_on_destroy = false
}

# Optional: create a minimal service account for the VM
resource "google_service_account" "vm" {
  count        = var.service_account_email == null ? 1 : 0
  account_id   = "ps4rag-sa"
  display_name = "PS4 RAG VM Service Account"
}

locals {
  sa_email = var.service_account_email != null ? var.service_account_email : google_service_account.vm[0].email
}

# GPU VM with CUDA image
resource "google_compute_instance" "ps4rag" {
  name         = var.instance_name
  machine_type = var.machine_type
  zone         = var.zone
  tags         = ["http-server","ssh-server","qdrant","opensearch"]

  boot_disk {
    initialize_params {
      image = "projects/deeplearning-platform-release/global/images/family/common-cu128-ubuntu-2204-nvidia-570"
      size  = var.boot_disk_gb
      type  = "pd-balanced"
    }
    auto_delete = true
  }

  guest_accelerator {
    type  = var.gpu_type
    count = var.gpu_count
  }

  scheduling {
    on_host_maintenance = "TERMINATE"
    automatic_restart   = true
    preemptible         = false
  }

  network_interface {
    network = "default"
    access_config {} # ephemeral public IP
  }

  service_account {
    email  = local.sa_email
    scopes = ["cloud-platform"]
  }

  metadata_startup_script = templatefile("${path.module}/startup-script.sh.tftpl", {
    rag_repo_url = var.rag_repo_url
    dataset_url  = var.dataset_url
  })

  depends_on = [google_project_service.services]
}

# --- Firewalls ---
# App (HTTP) – for any demo service you expose on 8000 (adjust as needed)
resource "google_compute_firewall" "allow_http_8000" {
  name    = "allow-ps4rag-http-8000"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["8000"]
  }

  target_tags   = ["http-server"]
  source_ranges = var.allow_cidr_http
}

# SSH
resource "google_compute_firewall" "allow_ssh" {
  name    = "allow-ps4rag-ssh"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  target_tags   = ["ssh-server"]
  source_ranges = var.allow_cidr_ssh
}

# Qdrant (6333) – restrict to your IP/CIDR, or leave empty to keep closed
resource "google_compute_firewall" "allow_qdrant" {
  count   = length(var.allow_cidr_qdrant) > 0 ? 1 : 0
  name    = "allow-ps4rag-qdrant-6333"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["6333"]
  }

  target_tags   = ["qdrant"]
  source_ranges = var.allow_cidr_qdrant
}

# OpenSearch (9200) – restrict to your IP/CIDR, or leave empty to keep closed
resource "google_compute_firewall" "allow_opensearch" {
  count   = length(var.allow_cidr_opensearch) > 0 ? 1 : 0
  name    = "allow-ps4rag-os-9200"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["9200"]
  }

  target_tags   = ["opensearch"]
  source_ranges = var.allow_cidr_opensearch
}

output "instance_ip" {
  value = google_compute_instance.ps4rag.network_interface[0].access_config[0].nat_ip
}