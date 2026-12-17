output "required_tag_keys" {
  description = "Tag keys this module checks for"
  value       = local.tag_keys
}

output "config_rule_name" {
  description = "Name of the AWS Config rule, or null if not created"
  value       = var.create_config_rule ? aws_config_config_rule.required_tags[0].name : null
}

output "tag_policy_id" {
  description = "ID of the Organizations tag policy, or null if not created"
  value       = var.create_organization_tag_policy ? aws_organizations_policy.tags[0].id : null
}

output "tag_policy_json" {
  description = "The generated tag policy document (handy for review, or to paste into the console)"
  value       = jsonencode(local.tag_policy)
}
