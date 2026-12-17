# Terraform Module: tagging-policy
> **Cloud Cost Toolkit** | aws/terraform/tagging-policy
> You can't cut costs you can't attribute. Find untagged resources and standardize your tags.

---

## The Problem
Without consistent tags, Cost Explorer can only tell you *what* you spent, not *who* spent it or *why*. And "consistent" matters: `Environment=prod`, `environment=Prod` and `Env=production` are three different tags to AWS billing.

## What This Does

Two independent pieces. Use either or both.

| Piece | What it's for | Where it runs |
|-------|---------------|---------------|
| **AWS Config rule** (`REQUIRED_TAGS`) | Finds resources that are **missing** required tags | Any account with AWS Config recording |
| **Organizations tag policy** | Standardizes tag key **capitalization** and **allowed values** across accounts; can optionally reject non-compliant tagging | Organization management account |

> 💡 **These solve different problems.** A tag policy does *not* force a tag to exist; it only checks tags that are applied. The Config rule is what finds *missing* tags. To hard-block creating untagged resources you need a Service Control Policy, which is deliberately not included here: it's easy to break deployments with one.

Default required tags (matching the checklists in this toolkit): `Environment`, `Owner`, `Project`, `CostCenter`.

---

## Requirements
- Terraform >= 1.3
- AWS Provider >= 5.0
- **For the Config rule:** AWS Config already recording in the account and region
- **For the tag policy:** AWS Organizations, applied from the management account, with tag policies enabled:
  ```bash
  aws organizations enable-policy-type --root-id r-xxxx --policy-type TAG_POLICY
  ```

---

## Quick Start: single account

```hcl
provider "aws" {
  region = "us-east-1"
}

module "tagging" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/tagging-policy"
}
```

```bash
terraform init && terraform apply
```

Then open **AWS Config → Rules → `cost-toolkit-required-tags`** to see every non-compliant resource. That list is your tagging to-do list.

## Organization-wide

Run from the management account:

```hcl
module "tagging" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/tagging-policy"

  required_tags = {
    Environment = ["prod", "staging", "dev"]
    Owner       = []
    Project     = []
    CostCenter  = ["platform", "backend", "data"]
  }

  create_config_rule             = false # deploy the rule per account instead
  create_organization_tag_policy = true
  organization_target_ids        = ["r-ab12"] # root, OU or account IDs
}
```

### Turning on enforcement (carefully)

`enforced_for` makes AWS **reject** tagging requests that use a non-allowed value on those resource types. Start with it empty (report-only), fix what the compliance report shows, then add types one at a time:

```hcl
  enforced_for = ["ec2:instance", "rds:db"]
```

Check effective compliance any time under **Resource Groups & Tag Editor → Tag policies**.

---

## Don't Forget: Activate Cost Allocation Tags

Tags don't show up in Cost Explorer until you activate them:
**Billing → Cost allocation tags → select your tags → Activate.**
They only apply to spend from that point forward, so do this early.

---

## Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `required_tags` | map(list(string)) | Environment, Owner, Project, CostCenter | Tag key => allowed values (empty list = any value) |
| `name_prefix` | string | `cost-toolkit` | Prefix for resource names |
| `create_config_rule` | bool | `true` | Create the missing-tags Config rule |
| `config_resource_types` | list(string) | EC2, EBS, RDS, S3, ALB/NLB, DynamoDB, Redshift | Resource types the rule checks |
| `create_organization_tag_policy` | bool | `false` | Create the Organizations tag policy |
| `organization_target_ids` | list(string) | `[]` | Roots/OUs/accounts to attach it to |
| `enforced_for` | list(string) | `[]` | Resource types where bad values are rejected |
| `tags` | map(string) | `{}` | Tags for resources this module creates |

The Config rule supports **at most 6** tag keys (an AWS limit).

## Outputs

| Output | Description |
|--------|-------------|
| `required_tag_keys` | Tag keys being checked |
| `config_rule_name` | Name of the Config rule |
| `tag_policy_id` | ID of the tag policy |
| `tag_policy_json` | Generated tag policy document |

---

## Cost
- Tag policies: free.
- AWS Config: you pay per configuration item recorded and per rule evaluation. One rule over a handful of resource types is typically cents to a few dollars a month, but if Config isn't on yet, read its pricing first: recording *everything* in a busy account adds up.

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
