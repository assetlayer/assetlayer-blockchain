# =============================================================================
# AssetLayer L1 — Terraform Variables
# =============================================================================

variable "project_id" {
  description = "GCP Project ID"
  type        = string
}

variable "region" {
  description = "GCP Region"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "GCP Zone"
  type        = string
  default     = "us-central1-a"
}

variable "ssh_user" {
  description = "SSH username for VM access"
  type        = string
  default     = "assetlayer"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "ssh_source_range" {
  description = "CIDR range allowed for SSH access"
  type        = string
  default     = "0.0.0.0/0"
}

# --- Machine Types ---

variable "validator_count" {
  description = "Number of validator nodes"
  type        = number
  default     = 3
}

variable "validator_machine_type" {
  description = "GCP machine type for validator nodes"
  type        = string
  default     = "e2-standard-4"
}

variable "explorer_machine_type" {
  description = "GCP machine type for Blockscout explorer"
  type        = string
  default     = "e2-standard-4"
}

variable "faucet_machine_type" {
  description = "GCP machine type for the faucet service"
  type        = string
  default     = "e2-small"
}
