variable "name_prefix" {
  description = "Prefix for the Lambda, IAM role and schedule names (letters, numbers, hyphens, underscores)"
  type        = string
  default     = "cost-toolkit"

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,30}$", var.name_prefix))
    error_message = "name_prefix must be 1-30 characters of letters, numbers, hyphens or underscores."
  }
}

variable "retention_in_days" {
  description = "Retention to apply to log groups, in days. Must be a value CloudWatch Logs accepts."
  type        = number
  default     = 30

  validation {
    condition = contains(
      [1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653],
      var.retention_in_days
    )
    error_message = "retention_in_days must be one of: 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653."
  }
}

variable "override_existing" {
  description = "If false (default), only log groups with NO retention are changed. If true, every non-excluded log group is forced to retention_in_days. This can shorten retention and permanently delete older logs."
  type        = bool
  default     = false
}

variable "exclude_prefixes" {
  description = "Log group name prefixes to leave alone (e.g. [\"/aws/cloudtrail/\", \"/audit/\"] for logs you must keep for compliance)"
  type        = list(string)
  default     = []
}

variable "dry_run" {
  description = "If true, the Lambda only logs what it would change. Start with true, read the Lambda's logs, then set to false."
  type        = bool
  default     = true
}

variable "schedule_expression" {
  description = "EventBridge schedule for the enforcer"
  type        = string
  default     = "rate(1 day)"
}

variable "tags" {
  description = "Tags to apply to all resources created by this module"
  type        = map(string)
  default     = {}
}
