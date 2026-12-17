variable "required_tags" {
  description = "Tags every resource should carry. Map of tag key => list of allowed values (empty list = any value)."
  type        = map(list(string))

  default = {
    Environment = ["prod", "staging", "dev"]
    Owner       = []
    Project     = []
    CostCenter  = []
  }

  validation {
    condition     = length(var.required_tags) > 0
    error_message = "required_tags must contain at least one tag key."
  }

  validation {
    condition     = length(distinct([for k in keys(var.required_tags) : lower(k)])) == length(var.required_tags)
    error_message = "required_tags keys must be unique ignoring case (e.g. don't list both \"Owner\" and \"owner\")."
  }
}

variable "name_prefix" {
  description = "Prefix for the policy and Config rule names"
  type        = string
  default     = "cost-toolkit"

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,40}$", var.name_prefix))
    error_message = "name_prefix must be 1-40 characters of letters, numbers, hyphens or underscores."
  }
}

# ── AWS Config rule ──

variable "create_config_rule" {
  description = "Create an AWS Config rule that flags resources missing the required tags. Requires AWS Config to already be recording in this account/region."
  type        = bool
  default     = true
}

variable "config_resource_types" {
  description = "Resource types the Config rule checks. Defaults to the usual big-ticket items."
  type        = list(string)

  default = [
    "AWS::EC2::Instance",
    "AWS::EC2::Volume",
    "AWS::RDS::DBInstance",
    "AWS::RDS::DBCluster",
    "AWS::S3::Bucket",
    "AWS::ElasticLoadBalancingV2::LoadBalancer",
    "AWS::DynamoDB::Table",
    "AWS::Redshift::Cluster",
  ]
}

# ── Organizations tag policy ──

variable "create_organization_tag_policy" {
  description = "Create an AWS Organizations tag policy. Must be applied from the organization's management account (or a delegated administrator), with the TAG_POLICY policy type enabled."
  type        = bool
  default     = false
}

variable "organization_target_ids" {
  description = "Root, OU or account IDs to attach the tag policy to (e.g. [\"r-ab12\"], [\"ou-ab12-11111111\"])"
  type        = list(string)
  default     = []
}

variable "enforced_for" {
  description = "Resource types where tagging requests with a non-compliant value are REJECTED (e.g. [\"ec2:instance\", \"rds:db\"]). Empty = report-only. Start empty: enforcement can break deployments."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to resources created by this module"
  type        = map(string)
  default     = {}
}
