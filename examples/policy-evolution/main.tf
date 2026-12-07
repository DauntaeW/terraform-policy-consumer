terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.73.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "testing"
  secret_key                  = "testing"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

resource "aws_efs_file_system" "policy_evolution" {
  creation_token = "policy-evolution-efs"
  encrypted      = false

  tags = {
    Name        = "policy-evolution-efs"
    Environment = "dev"
    Owner       = "platform"
    Project     = "cloud-platform"
  }
}