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
data "aws_partition" "current" {}

locals {
  name = "${var.name_prefix}-log-retention-enforcer"

  module_tags = merge(
    {
      ManagedBy = "terraform"
      Module    = "cloud-cost-toolkit/log-retention"
    },
    var.tags
  )

  # Region comes from the module's own log group ARN (arn:partition:logs:REGION:...),
  # which avoids data.aws_region attributes that differ between provider v5 and v6.
  region               = split(":", aws_cloudwatch_log_group.enforcer.arn)[3]
  log_group_arn_prefix = "arn:${data.aws_partition.current.partition}:logs:${local.region}:${data.aws_caller_identity.current.account_id}:log-group"
}

# ─── Lambda package ────────────────────────────────────────────────────────────
data "archive_file" "enforcer" {
  type        = "zip"
  source_file = "${path.module}/lambda/enforce_retention.py"
  output_path = "${path.module}/.build/enforce_retention.zip"
}

# ─── IAM ───────────────────────────────────────────────────────────────────────
resource "aws_iam_role" "enforcer" {
  name = local.name
  tags = local.module_tags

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

resource "aws_iam_role_policy" "enforcer" {
  name = "enforce-log-retention"
  role = aws_iam_role.enforcer.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ManageRetention"
        Effect   = "Allow"
        Action   = ["logs:DescribeLogGroups", "logs:PutRetentionPolicy"]
        Resource = "${local.log_group_arn_prefix}:*"
      },
      {
        Sid      = "OwnLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.enforcer.arn}:*"
      }
    ]
  })
}

# ─── Lambda ────────────────────────────────────────────────────────────────────
resource "aws_cloudwatch_log_group" "enforcer" {
  name              = "/aws/lambda/${local.name}"
  retention_in_days = 30
  tags              = local.module_tags
}

resource "aws_lambda_function" "enforcer" {
  function_name    = local.name
  role             = aws_iam_role.enforcer.arn
  runtime          = "python3.12"
  handler          = "enforce_retention.handler"
  filename         = data.archive_file.enforcer.output_path
  source_code_hash = data.archive_file.enforcer.output_base64sha256
  timeout          = 300
  tags             = local.module_tags

  environment {
    variables = {
      RETENTION_DAYS    = tostring(var.retention_in_days)
      OVERRIDE_EXISTING = tostring(var.override_existing)
      EXCLUDE_PREFIXES  = join(",", var.exclude_prefixes)
      DRY_RUN           = tostring(var.dry_run)
    }
  }

  depends_on = [aws_cloudwatch_log_group.enforcer]
}

# ─── Schedule ──────────────────────────────────────────────────────────────────
resource "aws_cloudwatch_event_rule" "schedule" {
  name                = local.name
  description         = "Sets CloudWatch Logs retention on log groups that have none"
  schedule_expression = var.schedule_expression
  tags                = local.module_tags
}

resource "aws_cloudwatch_event_target" "enforcer" {
  rule = aws_cloudwatch_event_rule.schedule.name
  arn  = aws_lambda_function.enforcer.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.enforcer.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.schedule.arn
}
