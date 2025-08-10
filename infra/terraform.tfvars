project_id  = "hpe-managed-services"
region      = "us-central1"
zone        = "us-central1-a"

# Optional: restrict infra ports to your IP
allow_cidr_http       = ["0.0.0.0/0"]     # Demo app, if any
allow_cidr_ssh        = ["0.0.0.0/0"]
allow_cidr_qdrant     = ["0.0.0.0/0"]
allow_cidr_opensearch = ["0.0.0.0/0"]

# Repos
rag_repo_url = "https://github.com/sds-ajoshi/ps4-rag"
dataset_url  = "https://api-legacy.accubate.app/document/ai-grand-challenge/bcbe5a84-7734-4045-bc9d-658715eb6f91"