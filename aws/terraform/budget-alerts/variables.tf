variable "account_name" {
  description = "Short name for this AWS account, used to name the SNS topic, budget and (optional) Lambda. Letters, numbers, hyphens and underscores only."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,40}$", var.account_name))
    error_message = "account_name must be 1-40 characters of letters, numbers, hyphens or underscores (it becomes part of AWS resource names)."
  }
}

variable "monthly_budget_amount" {
  description = "Monthly budget limit, in var.currency"
  type        = number

  validation {
    condition     = var.monthly_budget_amount > 0
    error_message = "monthly_budget_amount must be greater than 0."
  }
}

variable "alert_email" {
  description = "Email address to receive budget alerts (AWS sends a confirmation email that must be clicked)"
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must be a valid email address."
  }
}

variable "currency" {
  description = "Currency for the budget limit (default: USD)"
  type        = string
  default     = "USD"
}

variable "alert_thresholds" {
  description = "Percentages of the budget at which to alert on ACTUAL spend"
  type        = list(number)
  default     = [50, 80, 100, 120]

  validation {
    condition     = length(var.alert_thresholds) == length(distinct(var.alert_thresholds))
    error_message = "alert_thresholds must not contain duplicates."
  }

  validation {
    condition     = alltrue([for t in var.alert_thresholds : t > 0])
    error_message = "Every alert threshold must be greater than 0."
  }
}

variable "forecast_threshold" {
  description = "Percentage at which to alert on FORECASTED spend (early warning that you are on track to exceed it). Set to null to disable."
  type        = number
  default     = 100

  validation {
    condition     = var.forecast_threshold == null ? true : var.forecast_threshold > 0
    error_message = "forecast_threshold must be greater than 0, or null to disable."
  }
}

variable "services" {
  description = "Optional list of AWS services to scope the budget to, using exact Cost Explorer service names (e.g. \"Amazon Elastic Compute Cloud - Compute\"). Empty = all services."
  type        = list(string)
  default     = []
}

variable "cost_center_tag_key" {
  description = "Tag key used with cost_center_tag. The tag must be activated as a cost allocation tag in Billing."
  type        = string
  default     = "CostCenter"
}

variable "cost_center_tag" {
  description = "Optional tag value to scope the budget to a specific team/project (e.g. \"backend\" for CostCenter=backend)"
  type        = string
  default     = ""
}

variable "slack_webhook_url" {
  description = "Optional Slack incoming webhook URL. When set, a small Lambda forwards alerts to Slack. Leave empty to disable."
  type        = string
  default     = ""
  sensitive   = true
}

variable "tags" {
  description = "Tags to apply to all resources created by this module"
  type        = map(string)
  default     = {}
}
