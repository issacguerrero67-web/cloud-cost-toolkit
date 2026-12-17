output "bucket_name" {
  description = "Bucket the lifecycle configuration is applied to"
  value       = aws_s3_bucket_lifecycle_configuration.this.bucket
}

output "rule_ids" {
  description = "IDs of the lifecycle rules created"
  value       = [for r in aws_s3_bucket_lifecycle_configuration.this.rule : r.id]
}
