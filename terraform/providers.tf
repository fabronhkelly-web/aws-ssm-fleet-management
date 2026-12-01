terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Credentials come from the AWS_PROFILE environment variable (aws-lab SSO profile).
provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = "aws-ssm-fleet-management"
      ManagedBy = "terraform"
    }
  }
}
