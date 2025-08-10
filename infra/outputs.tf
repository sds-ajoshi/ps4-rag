output "instance_public_ip" {
  description = "Public IP of the PS-4 RAG VM"
  value       = google_compute_instance.ps4rag.network_interface[0].access_config[0].nat_ip
}