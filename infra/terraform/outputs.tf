# =============================================================================
# AssetLayer L1 — Terraform Outputs
# =============================================================================

output "validator_ips" {
  description = "External IP addresses of validator nodes"
  value       = google_compute_address.validator[*].address
}

output "explorer_ip" {
  description = "External IP address of the Blockscout explorer"
  value       = google_compute_address.explorer.address
}

output "faucet_ip" {
  description = "External IP address of the faucet service"
  value       = google_compute_address.faucet.address
}

output "rpc_urls" {
  description = "RPC URLs for each validator"
  value = [
    for ip in google_compute_address.validator[*].address :
    "http://${ip}:9650/ext/bc/AssetLayer/rpc"
  ]
}

output "validator_instance_names" {
  description = "Names of the validator instances"
  value       = google_compute_instance.validator[*].name
}
