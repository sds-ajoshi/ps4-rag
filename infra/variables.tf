variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "zone" {
  type    = string
  default = "us-central1-a"
}

variable "instance_name" {
  type    = string
  default = "ps4-rag-vm"
}

variable "machine_type" { # bumpable
  type    = string
  default = "n1-standard-8"
}

variable "boot_disk_gb" {
  type    = number
  default = 200
}

variable "gpu_type" {
  type    = string
  default = "nvidia-tesla-t4"
}

variable "gpu_count" {
  type    = number
  default = 1
}

variable "allow_cidr_http" {
  type    = list(string)
  default = ["0.0.0.0/0"] # tighten later
}

variable "allow_cidr_ssh" {
  type    = list(string)
  default = ["0.0.0.0/0"] # tighten later
}

variable "allow_cidr_qdrant" {
  type    = list(string)
  default = [] # e.g., ["YOUR.IP.ADDR.0/24"]
}

variable "allow_cidr_opensearch" {
  type    = list(string)
  default = []
}

variable "repo_url" {
  type    = string
  default = "https://github.com/sds-ajoshi/ps4-rag" # replace with ps4 repo if separate
}

variable "rag_repo_url" {
  type    = string
  default = "https://github.com/sds-ajoshi/ps4-rag" # create this repo
}

variable "dataset_url" {
  type    = string
  default = "https://api-legacy.accubate.app/document/ai-grand-challenge/bcbe5a84-7734-4045-bc9d-658715eb6f91"
}

variable "service_account_email" {
  type    = string
  default = null # if null, Terraform will create one
}