provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "aws-devops-lab"
      ManagedBy = "terraform"
    }
  }
}
