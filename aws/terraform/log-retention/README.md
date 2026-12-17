# Terraform Module: log-retention
> **Cloud Cost Toolkit** | aws/terraform/log-retention
> Stop paying to store logs forever.

---

## The Problem
Every CloudWatch log group is created with retention set to **Never expire**. Lambda, ECS, API Gateway, RDS and VPC Flow Logs all create log groups automatically, so storage ($0.03/GB-month in us-east-1) grows quietly every month and never comes back down.

## What This Does
- Deploys a small Lambda that runs on a schedule (default: daily)
- Finds every log group with **no retention policy** and sets one (default: 30 days)
- Catches new log groups automatically on the next run, with no per-service setup
- Ships in **dry-run mode** so you can see what it would change before it changes anything
- Lets you exclude prefixes you must keep for compliance (CloudTrail, audit logs)

It runs in the region of your AWS provider. Deploy it once per region you use.

---

## Requirements
- Terraform >= 1.3
- AWS Provider >= 5.0
- Archive Provider >= 2.4

---

## Quick Start

```hcl
provider "aws" {
  region = "us-east-1"
}

module "log_retention" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/log-retention"

  retention_in_days = 30
  dry_run           = true # see what would change first
}
```

```bash
terraform init
terraform apply
```

### Then: review, and turn it on

1. Run the Lambda once by hand (or wait for the schedule):
   ```bash
   aws lambda invoke --function-name cost-toolkit-log-retention-enforcer /dev/stdout
   ```
2. Read what it would change:
   ```bash
   aws logs tail /aws/lambda/cost-toolkit-log-retention-enforcer --since 10m
   ```
3. Happy with the list? Set `dry_run = false` and `terraform apply` again.

---

## ⚠️ Read Before Setting `override_existing = true`

By default the module **only touches log groups that have no retention set**. With `override_existing = true` it forces *every* non-excluded log group to `retention_in_days`. If a group currently keeps 365 days and you enforce 30, **the older logs are permanently deleted**. Use `exclude_prefixes` for anything with a compliance or audit requirement.

---

## Advanced Usage

```hcl
module "log_retention" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/log-retention"

  name_prefix       = "my-startup-prod"
  retention_in_days = 90
  dry_run           = false

  exclude_prefixes = [
    "/aws/cloudtrail/",
    "/audit/",
  ]
}
```

---

## Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `name_prefix` | string | `cost-toolkit` | Prefix for resource names |
| `retention_in_days` | number | `30` | Retention to apply (must be a CloudWatch-supported value) |
| `dry_run` | bool | `true` | Only log what would change |
| `override_existing` | bool | `false` | Also change groups that already have a retention set |
| `exclude_prefixes` | list(string) | `[]` | Log group name prefixes to skip |
| `schedule_expression` | string | `rate(1 day)` | How often to run |
| `tags` | map(string) | `{}` | Tags for all resources |

## Outputs

| Output | Description |
|--------|-------------|
| `lambda_function_name` | Name of the enforcer Lambda |
| `lambda_log_group` | Where the enforcer reports what it changed |
| `retention_in_days` | Retention being enforced |
| `dry_run` | Whether dry-run is on |

---

## Cost
Effectively $0: one short Lambda run per day is well inside the free tier.

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
