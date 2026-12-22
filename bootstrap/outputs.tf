output "state_bucket_name" {
  description = "Name of the S3 bucket that stores Terraform state"
  value       = aws_s3_bucket.tfstate.id
}

output "ecr_repository_url" {
  value = aws_ecr_repository.podinfo.repository_url
}

output "github_push_role_arn" {
  value = aws_iam_role.github_push.arn
}
