terraform {
  required_version = ">= 1.10" # needed for S3-native state locking (use_lockfile)
  required_providers {
    aws  = { source = "hashicorp/aws", version = "~> 6.0" }
    http = { source = "hashicorp/http", version = "~> 3.4" }
  }
  # Remote state in S3. Bucket and key come from backend.hcl (backends cannot use variables).
  backend "s3" {}
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform" }
  }
}
