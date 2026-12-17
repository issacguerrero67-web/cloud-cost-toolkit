terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = ">= 2.4, < 3.0"
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  module_tags = merge(
    {
      ManagedBy   = "terraform"
      Module      = "cloud-cost-toolkit/budget-alerts"
      AccountName = var.account_name
    },
    var.tags
  )

  has_service_filter     = length(var.services) > 0
  has_cost_center_filter = var.cost_center_tag != ""
  # Whether Slack is enabled is not secret (the URL is), so drop sensitivity
  # from the boolean; otherwise it taints counts and outputs that use it.
  has_slack = nonsensitive(var.slack_webhook_url != "")

  # Budgets expects user-defined tag filters as "user:<TagKey>$<TagValue>".
  # Note: a literal "$${" in HCL is an escape for "${", so format() is used here
  # to avoid accidentally emitting an un-interpolated string.
  cost_center_filter_value = format("user:%s$%s", var.cost_center_tag_key, var.cost_center_tag)

  # One ACTUAL notification per threshold, plus an optional FORECASTED one.
  notifications = concat(
    [for t in var.alert_thresholds : { threshold = t, type = "ACTUAL" }],
    var.forecast_threshold == null ? [] : [{ threshold = var.forecast_threshold, type = "FORECASTED" }]
  )
}

# ─── SNS topic for budget alerts ───────────────────────────────────────────────
resource "aws_sns_topic" "budget_alerts" {
  name = "${var.account_name}-budget-alerts"
  tags = local.module_tags
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.budget_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ─── SNS topic policy ──────────────────────────────────────────────────────────
resource "aws_sns_topic_policy" "budget_alerts" {
  arn = aws_sns_topic.budget_alerts.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowBudgetsToPublish"
        Effect = "Allow"
        Principal = {
          Service = "budgets.amazonaws.com"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.budget_alerts.arn
        # Prevent the confused-deputy problem: only this account's budgets may publish.
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# ─── AWS Budget ────────────────────────────────────────────────────────────────
resource "aws_budgets_budget" "monthly" {
  name         = "${var.account_name}-monthly-budget"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = tostring(var.monthly_budget_amount)
  limit_unit   = var.currency

  # Optional: scope to specific services (exact Cost Explorer service names)
  dynamic "cost_filter" {
    for_each = local.has_service_filter ? [1] : []
    content {
      name   = "Service"
      values = var.services
    }
  }

  # Optional: scope to a cost allocation tag (e.g. CostCenter=backend)
  dynamic "cost_filter" {
    for_each = local.has_cost_center_filter ? [1] : []
    content {
      name   = "TagKeyValue"
      values = [local.cost_center_filter_value]
    }
  }

  dynamic "notification" {
    for_each = local.notifications
    content {
      comparison_operator       = "GREATER_THAN"
      threshold                 = notification.value.threshold
      threshold_type            = "PERCENTAGE"
      notification_type         = notification.value.type
      subscriber_sns_topic_arns = [aws_sns_topic.budget_alerts.arn]
    }
  }

  depends_on = [aws_sns_topic_policy.budget_alerts]
}

# ─── Optional Slack forwarder ──────────────────────────────────────────────────
# SNS cannot post to a Slack incoming webhook directly: Slack never confirms the
# SNS subscription, and it rejects the SNS JSON envelope. A tiny Lambda bridges
# the two by reformatting the message as {"text": ...}.

data "archive_file" "slack_forwarder" {
  count       = local.has_slack ? 1 : 0
  type        = "zip"
  source_file = "${path.module}/lambda/slack_forwarder.py"
  output_path = "${path.module}/.build/slack_forwarder.zip"
}

resource "aws_iam_role" "slack_forwarder" {
  count = local.has_slack ? 1 : 0
  name  = "${var.account_name}-budget-slack-forwarder"
  tags  = local.module_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "lambda.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "slack_forwarder_logs" {
  count      = local.has_slack ? 1 : 0
  role       = aws_iam_role.slack_forwarder[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_cloudwatch_log_group" "slack_forwarder" {
  count             = local.has_slack ? 1 : 0
  name              = "/aws/lambda/${var.account_name}-budget-slack-forwarder"
  retention_in_days = 30
  tags              = local.module_tags
}

resource "aws_lambda_function" "slack_forwarder" {
  count            = local.has_slack ? 1 : 0
  function_name    = "${var.account_name}-budget-slack-forwarder"
  role             = aws_iam_role.slack_forwarder[0].arn
  runtime          = "python3.12"
  handler          = "slack_forwarder.handler"
  filename         = data.archive_file.slack_forwarder[0].output_path
  source_code_hash = data.archive_file.slack_forwarder[0].output_base64sha256
  timeout          = 10
  tags             = local.module_tags

  environment {
    variables = {
      SLACK_WEBHOOK_URL = var.slack_webhook_url
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.slack_forwarder_logs,
    aws_cloudwatch_log_group.slack_forwarder,
  ]
}

resource "aws_lambda_permission" "allow_sns" {
  count         = local.has_slack ? 1 : 0
  statement_id  = "AllowExecutionFromSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.slack_forwarder[0].function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.budget_alerts.arn
}

resource "aws_sns_topic_subscription" "slack" {
  count     = local.has_slack ? 1 : 0
  topic_arn = aws_sns_topic.budget_alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.slack_forwarder[0].arn

  depends_on = [aws_lambda_permission.allow_sns]
}
