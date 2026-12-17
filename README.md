# Cloud Cost Toolkit

> Practitioner-built cost optimization templates, checklists, and Terraform modules for AWS. Built by a working cloud infrastructure engineer.

---

## What's Inside

### Checklists


| File                                          | What It Covers                                                              |
| --------------------------------------------- | --------------------------------------------------------------------------- |
| `aws/checklists/ec2-rightsizing-checklist.md` | CPU/memory analysis, purchase model audit, Spot opportunities, tagging      |
| `aws/checklists/unused-resource-cleanup.md`   | NAT Gateways, idle LBs, unassociated EIPs, orphaned EBS/snapshots, idle RDS |
| `aws/checklists/rds-rightsizing-checklist.md` | Idle databases, storage, Extended Support charges, Graviton, purchase model  |


### Terraform Modules


| Module                         | What It Does                                                                   |
| ------------------------------ | ------------------------------------------------------------------------------ |
| `aws/terraform/budget-alerts/` | Monthly budget with email (and optional Slack) alerts at 50/80/100/120% of actual spend, plus a forecast early warning. Deployable in 5 minutes |
| `aws/terraform/log-retention/` | Sets a retention policy on every CloudWatch log group that has none (logs default to "never expire"). Ships in dry-run mode |
| `aws/terraform/s3-lifecycle/` | S3 lifecycle rules: cleans up failed multipart uploads and old versions, tiers and expires aging data. Includes ready-to-use JSON templates |
| `aws/terraform/tagging-policy/` | Finds resources missing cost allocation tags (AWS Config) and standardizes tag keys and values (Organizations tag policy) |


### Report Templates


| File                                 | What It Covers                                                                            |
| ------------------------------------ | ----------------------------------------------------------------------------------------- |
| `aws/reports/monthly-cost-review.md` | Full audit report template: spend overview, findings, 90-day action plan, savings summary |


### Guides


| File                             | What It Covers                                        |
| -------------------------------- | ----------------------------------------------------- |
| `guides/audit-prompt-library.md` | Copy-paste AI prompts for every audit step: spend overview, rightsizing, cleanup, commitments, report writing and a QA pass |


---

## Who This Is For

- Startups and small teams on AWS with no dedicated FinOps engineer
- Developers and engineers who own their own cloud bill
- Anyone who just got hit with an unexpected AWS invoice
- Consultants and freelancers who want to deliver faster, better audits

---

## Quick Start

### Run your first audit in 30 minutes

1. Pull `aws/checklists/ec2-rightsizing-checklist.md`: identify your biggest EC2 waste
2. Pull `aws/checklists/unused-resource-cleanup.md`: kill idle resources immediately
3. Deploy `aws/terraform/budget-alerts/`: never get surprised by your bill again
4. Fill out `aws/reports/monthly-cost-review.md`: document findings and track savings

Want to move faster? `guides/audit-prompt-library.md` has a prompt for each of these steps.

### Deploy budget alerts in 5 minutes

```hcl
provider "aws" {
  region = "us-east-1"
}

module "budget_alerts" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/budget-alerts"

  account_name          = "my-account"
  monthly_budget_amount = 500
  alert_email           = "you@yourcompany.com"
}
```

```bash
terraform init && terraform apply
```

Then click the confirmation link AWS SNS emails you; alerts don't start until you do.
See the [module README](aws/terraform/budget-alerts/README.md) for service/tag scoping and Slack.

---

## Roadmap

- [x] EC2 rightsizing checklist
- [x] Unused resource cleanup tracker
- [x] Budget alerts Terraform module
- [x] Monthly cost review report template
- [x] AI audit prompt library
- [x] S3 lifecycle policy templates
- [x] Log retention Terraform module
- [x] Tagging policy Terraform module
- [x] RDS rightsizing checklist
- [ ] Case study library

---

## Need a Full Audit?

Don't have time to run this yourself?

I offer **AI-assisted AWS cost audits** delivered in 24-48 hours:

- Full account analysis using these templates
- Custom findings report with your actual numbers
- 90-day action plan with projected savings
- Terraform modules configured for your environment

**Starting at $300 per audit.**  
Book your audit: [https://bit.ly/aws-cost-audit](https://bit.ly/aws-cost-audit)  
Direct email: [issacguerrero67@gmail.com](mailto:issacguerrero67@gmail.com)

15-min discovery call: [https://calendly.com/issacguerrero67/aws-audit-call](https://calendly.com/issacguerrero67/aws-audit-call)

---

## License

[MIT](LICENSE): use freely, attribution appreciated.

---

*Built with real-world AWS migration experience.*  
*© 2026 Issac Guerrero, Cloud Cost Toolkit*
