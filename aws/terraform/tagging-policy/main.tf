terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }
}

locals {
  module_tags = merge(
    {
      ManagedBy = "terraform"
      Module    = "cloud-cost-toolkit/tagging-policy"
    },
    var.tags
  )

  tag_keys = sort(keys(var.required_tags))

  # ── Organizations tag policy document ──
  # Policy keys must be lowercase; "@@assign" sets the exact capitalization
  # that is considered compliant, the allowed values, and (optionally) the
  # resource types where non-compliant tagging requests are rejected.
  tag_policy = {
    tags = {
      for key in local.tag_keys : lower(key) => merge(
        { tag_key = { "@@assign" = key } },
        { for k, v in { tag_value = { "@@assign" = var.required_tags[key] } } : k => v if length(var.required_tags[key]) > 0 },
        { for k, v in { enforced_for = { "@@assign" = var.enforced_for } } : k => v if length(var.enforced_for) > 0 }
      )
    }
  }

  # ── AWS Config REQUIRED_TAGS parameters: tag1Key, tag1Value, tag2Key, ... ──
  config_rule_parameters = merge([
    for i, key in local.tag_keys : merge(
      { "tag${i + 1}Key" = key },
      { for k, v in { "tag${i + 1}Value" = join(",", var.required_tags[key]) } : k => v if length(var.required_tags[key]) > 0 }
    )
  ]...)
}

# ─── Organizations tag policy (standardizes keys, case and allowed values) ─────
resource "aws_organizations_policy" "tags" {
  count       = var.create_organization_tag_policy ? 1 : 0
  name        = "${var.name_prefix}-tag-policy"
  description = "Standard cost allocation tags (Cloud Cost Toolkit)"
  type        = "TAG_POLICY"
  content     = jsonencode(local.tag_policy)
  tags        = local.module_tags
}

resource "aws_organizations_policy_attachment" "tags" {
  for_each  = var.create_organization_tag_policy ? toset(var.organization_target_ids) : toset([])
  policy_id = aws_organizations_policy.tags[0].id
  target_id = each.value
}

# ─── AWS Config rule (finds resources that are MISSING the tags) ───────────────
resource "aws_config_config_rule" "required_tags" {
  count       = var.create_config_rule ? 1 : 0
  name        = "${var.name_prefix}-required-tags"
  description = "Flags resources missing required cost allocation tags: ${join(", ", local.tag_keys)}"
  tags        = local.module_tags

  source {
    owner             = "AWS"
    source_identifier = "REQUIRED_TAGS"
  }

  input_parameters = jsonencode(local.config_rule_parameters)

  scope {
    compliance_resource_types = var.config_resource_types
  }

  lifecycle {
    precondition {
      condition     = length(local.tag_keys) <= 6
      error_message = "The AWS Config REQUIRED_TAGS rule supports at most 6 tag keys. Reduce required_tags or set create_config_rule = false."
    }
  }
}
