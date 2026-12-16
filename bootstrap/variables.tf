variable "region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-2"
}

variable "state_bucket_name" {
  description = "Globally unique name of the S3 bucket for Terraform state"
  type        = string
  default     = "gleb-aws-devops-lab-tfstate"
}
