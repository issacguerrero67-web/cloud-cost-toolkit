# Terraform Module: budget-alerts
> **Cloud Cost Toolkit** | aws/terraform/budget-alerts
> Deploy AWS Budget alerts in under 5 minutes.

---

## What This Does
- Creates a monthly AWS Budget for your account
- Fires SNS email alerts when **actual** spend crosses configurable thresholds (default: 50%, 80%, 100%, 120%)
- Fires an early-warning alert when **forecasted** spend is on track to exceed 100% (configurable)
- Optionally scopes to specific services or a cost allocation tag
- Optional Slack alerts via a tiny Lambda forwarder (SNS can't post to Slack webhooks directly)
- 100% Terraform managed, no console clicking required

---

## Requirements
- Terraform >= 1.3
- AWS Provider >= 5.0
- Archive Provider >= 2.4 (used to package the optional Slack Lambda)
- IAM permissions: see [IAM Policy Required](#iam-policy-required)

---

## Quick Start

```hcl
provider "aws" {
  region = "us-east-1"
}

module "budget_alerts" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts"
  # Tip: pin to a release tag so upstream changes can't surprise you, e.g.
  # source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts?ref=v1.1.0"

  account_name          = "my-startup-prod"
  monthly_budget_amount = 500
  alert_email           = "team@mycompany.com"
}
```

Deploy:
```bash
terraform init
terraform plan
terraform apply
```

**Done. You'll receive a confirmation email from AWS SNS — click confirm to activate alerts.**

---

## Advanced Usage

### Scope to specific services

Use the **exact service names from Cost Explorer** (Cost Explorer → Group by: Service). Short names like `"Amazon EC2"` match nothing, so the budget would stay at $0 and never alert.

```hcl
module "budget_alerts" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts"

  account_name          = "my-startup-prod"
  monthly_budget_amount = 500
  alert_email           = "team@mycompany.com"

  services = [
    "Amazon Elastic Compute Cloud - Compute",
    "Amazon Relational Database Service",
    "Amazon Simple Storage Service",
  ]
}
```

### Scope to a cost center tag

The tag must first be **activated as a cost allocation tag** (Billing → Cost allocation tags). It can take up to 24 hours to show up after activation.

```hcl
module "budget_alerts" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts"

  account_name          = "my-startup-prod"
  monthly_budget_amount = 200
  alert_email           = "backend-team@mycompany.com"
  cost_center_tag_key   = "CostCenter" # default
  cost_center_tag       = "backend"
}
```

### Custom thresholds + Slack

Create a Slack [incoming webhook](https://api.slack.com/messaging/webhooks) first. The module deploys a small Python Lambda that reformats the SNS message for Slack.

```hcl
module "budget_alerts" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts"

  account_name          = "my-startup-prod"
  monthly_budget_amount = 1000
  alert_email           = "team@mycompany.com"
  alert_thresholds      = [75, 90, 100, 110] # actual spend
  forecast_threshold    = 90                 # forecasted spend; null disables
  slack_webhook_url     = "https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
}
```

---

## Inputs

| Variable | Type | Required | Default | Description |
|----------|------|----------|---------|-------------|
| `account_name` | string | ✅ | — | Human-readable account name |
| `monthly_budget_amount` | number | ✅ | — | Budget limit (in `currency`) |
| `alert_email` | string | ✅ | — | Email for notifications |
| `currency` | string | ❌ | `USD` | Budget currency |
| `alert_thresholds` | list(number) | ❌ | `[50,80,100,120]` | Actual-spend alert percentages |
| `forecast_threshold` | number | ❌ | `100` | Forecasted-spend alert percentage (`null` disables) |
| `services` | list(string) | ❌ | `[]` | Scope to services (exact Cost Explorer names) |
| `cost_center_tag_key` | string | ❌ | `CostCenter` | Tag key for `cost_center_tag` |
| `cost_center_tag` | string | ❌ | `""` | Scope to this tag value |
| `slack_webhook_url` | string | ❌ | `""` | Slack incoming webhook (sensitive); enables Lambda forwarder |
| `tags` | map(string) | ❌ | `{}` | Tags for all resources |

## Outputs

| Output | Description |
|--------|-------------|
| `sns_topic_arn` | ARN of the alert SNS topic |
| `sns_topic_name` | Name of the SNS topic |
| `budget_name` | Name of the AWS Budget |
| `budget_limit` | Configured monthly limit |
| `alert_thresholds` | Actual-spend alert thresholds |
| `forecast_threshold` | Forecasted-spend alert threshold |
| `slack_forwarder_function_name` | Slack Lambda name (if enabled) |

---

## IAM Policy Required

Least-privilege permissions for whoever runs `terraform apply`. The IAM and Lambda
statements are only needed if you set `slack_webhook_url`.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Budgets",
      "Effect": "Allow",
      "Action": [
        "budgets:ViewBudget",
        "budgets:ModifyBudget",
        "budgets:ListTagsForResource",
        "budgets:TagResource",
        "budgets:UntagResource"
      ],
      "Resource": "*"
    },
    {
      "Sid": "SNS",
      "Effect": "Allow",
      "Action": [
        "sns:CreateTopic",
        "sns:DeleteTopic",
        "sns:GetTopicAttributes",
        "sns:SetTopicAttributes",
        "sns:Subscribe",
        "sns:Unsubscribe",
        "sns:GetSubscriptionAttributes",
        "sns:ListSubscriptionsByTopic",
        "sns:ListTagsForResource",
        "sns:TagResource",
        "sns:UntagResource"
      ],
      "Resource": "*"
    },
    {
      "Sid": "SlackForwarderOptional",
      "Effect": "Allow",
      "Action": [
        "iam:CreateRole",
        "iam:DeleteRole",
        "iam:GetRole",
        "iam:PassRole",
        "iam:TagRole",
        "iam:ListRolePolicies",
        "iam:ListAttachedRolePolicies",
        "iam:ListInstanceProfilesForRole",
        "iam:AttachRolePolicy",
        "iam:DetachRolePolicy",
        "lambda:*Function*",
        "lambda:AddPermission",
        "lambda:RemovePermission",
        "lambda:GetPolicy",
        "lambda:TagResource",
        "lambda:ListVersionsByFunction",
        "logs:CreateLogGroup",
        "logs:DeleteLogGroup",
        "logs:DescribeLogGroups",
        "logs:PutRetentionPolicy",
        "logs:ListTagsForResource",
        "logs:TagResource"
      ],
      "Resource": "*"
    }
  ]
}
```

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
