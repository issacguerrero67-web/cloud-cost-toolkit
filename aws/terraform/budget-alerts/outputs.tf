output "sns_topic_arn" {
  description = "ARN of the SNS topic receiving budget alerts"
  value       = aws_sns_topic.budget_alerts.arn
}

output "sns_topic_name" {
  description = "Name of the SNS topic"
  value       = aws_sns_topic.budget_alerts.name
}

output "budget_name" {
  description = "Name of the AWS Budget created"
  value       = aws_budgets_budget.monthly.name
}

output "budget_limit" {
  description = "Monthly budget limit and currency"
  value       = "${var.monthly_budget_amount} ${var.currency}"
}

output "alert_thresholds" {
  description = "Configured ACTUAL-spend alert thresholds (percent)"
  value       = var.alert_thresholds
}

output "forecast_threshold" {
  description = "Configured FORECASTED-spend alert threshold (percent), or null if disabled"
  value       = var.forecast_threshold
}

output "slack_forwarder_function_name" {
  description = "Name of the Slack forwarder Lambda, or null if Slack is not configured"
  value       = local.has_slack ? aws_lambda_function.slack_forwarder[0].function_name : null
}
