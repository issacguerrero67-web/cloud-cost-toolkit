output "lambda_function_name" {
  description = "Name of the retention enforcer Lambda"
  value       = aws_lambda_function.enforcer.function_name
}

output "lambda_log_group" {
  description = "Log group where the enforcer reports what it changed (or would change, in dry-run)"
  value       = aws_cloudwatch_log_group.enforcer.name
}

output "retention_in_days" {
  description = "Retention being enforced, in days"
  value       = var.retention_in_days
}

output "dry_run" {
  description = "Whether the enforcer is in dry-run mode"
  value       = var.dry_run
}
