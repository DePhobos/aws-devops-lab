variable "region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-2"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "EC2 instance type for the k3s node"
  type        = string
  default     = "m7i-flex.large"
}

variable "use_spot" {
  description = "Run the node as a Spot instance (blocked on the AWS Free plan)"
  type        = bool
  default     = false
}

variable "k3s_version" {
  description = "Pinned k3s version to install on the node"
  type        = string
  default     = "v1.37.4+k3s1"
}
