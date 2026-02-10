# =============================================================================
# AssetLayer L1 Blockchain — GCP Infrastructure
# =============================================================================

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}

# -----------------------------------------------------------------------------
# Network
# -----------------------------------------------------------------------------
resource "google_compute_network" "assetlayer" {
  name                    = "assetlayer-network"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "assetlayer" {
  name          = "assetlayer-subnet"
  ip_cidr_range = "10.0.0.0/24"
  region        = var.region
  network       = google_compute_network.assetlayer.id
}

# -----------------------------------------------------------------------------
# Firewall Rules
# -----------------------------------------------------------------------------

# Avalanche P2P / Staking port
resource "google_compute_firewall" "avalanche_staking" {
  name    = "assetlayer-avalanche-staking"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["9651"]
  }

  allow {
    protocol = "udp"
    ports    = ["9651"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["avalanche-validator"]
}

# Avalanche HTTP API port
resource "google_compute_firewall" "avalanche_api" {
  name    = "assetlayer-avalanche-api"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["9650"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["avalanche-validator"]
}

# HTTP/HTTPS for explorer and faucet
resource "google_compute_firewall" "web" {
  name    = "assetlayer-web"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]
}

# SSH
resource "google_compute_firewall" "ssh" {
  name    = "assetlayer-ssh"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = [var.ssh_source_range]
  target_tags   = ["ssh"]
}

# Faucet port
resource "google_compute_firewall" "faucet" {
  name    = "assetlayer-faucet"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["3000"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["faucet"]
}

# Internal communication between all VMs
resource "google_compute_firewall" "internal" {
  name    = "assetlayer-internal"
  network = google_compute_network.assetlayer.name

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = ["10.0.0.0/24"]
  target_tags   = ["assetlayer"]
}

# -----------------------------------------------------------------------------
# Static IPs
# -----------------------------------------------------------------------------
resource "google_compute_address" "validator" {
  count = var.validator_count
  name  = "assetlayer-validator-${count.index + 1}-ip"
}

resource "google_compute_address" "explorer" {
  name = "assetlayer-explorer-ip"
}

resource "google_compute_address" "faucet" {
  name = "assetlayer-faucet-ip"
}

# -----------------------------------------------------------------------------
# Validator Instances
# -----------------------------------------------------------------------------
resource "google_compute_instance" "validator" {
  count        = var.validator_count
  name         = "assetlayer-validator-${count.index + 1}"
  machine_type = var.validator_machine_type
  zone         = var.zone
  tags         = ["avalanche-validator", "ssh", "assetlayer"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 100
      type  = "pd-ssd"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.assetlayer.id
    access_config {
      nat_ip = google_compute_address.validator[count.index].address
    }
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${file(var.ssh_public_key_path)}"
  }

  metadata_startup_script = file("${path.module}/../../scripts/setup-validator.sh")

  service_account {
    scopes = ["cloud-platform"]
  }
}

# -----------------------------------------------------------------------------
# Explorer Instance
# -----------------------------------------------------------------------------
resource "google_compute_instance" "explorer" {
  name         = "assetlayer-explorer"
  machine_type = var.explorer_machine_type
  zone         = var.zone
  tags         = ["web-server", "ssh", "assetlayer"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 50
      type  = "pd-ssd"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.assetlayer.id
    access_config {
      nat_ip = google_compute_address.explorer.address
    }
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${file(var.ssh_public_key_path)}"
  }

  service_account {
    scopes = ["cloud-platform"]
  }
}

# -----------------------------------------------------------------------------
# Faucet Instance
# -----------------------------------------------------------------------------
resource "google_compute_instance" "faucet" {
  name         = "assetlayer-faucet"
  machine_type = var.faucet_machine_type
  zone         = var.zone
  tags         = ["web-server", "faucet", "ssh", "assetlayer"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 20
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.assetlayer.id
    access_config {
      nat_ip = google_compute_address.faucet.address
    }
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${file(var.ssh_public_key_path)}"
  }

  service_account {
    scopes = ["cloud-platform"]
  }
}
