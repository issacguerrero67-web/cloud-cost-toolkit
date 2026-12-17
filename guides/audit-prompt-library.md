# AI Audit Prompt Library

> **Cloud Cost Toolkit** | guides/
> Copy-paste prompts that turn raw AWS exports into audit findings, in the order you'd run a real audit.
> Works with any capable AI assistant (Claude, ChatGPT, Gemini).

---

## How to Use This

1. **Collect the data** with the read-only commands in each section (or console exports).
2. **Start one conversation per audit** and paste the [Setup Prompt](#0-setup-prompt-paste-this-first) first.
3. **Run the prompts in order.** Each one names the checklist or report section it feeds.
4. **Verify before you ship.** Run the [QA prompt](#10-qa-make-the-ai-check-its-own-work) and spot-check numbers yourself.

Text in `[BRACKETS]` is yours to fill in.

### ⚠️ Three Rules

| Rule | Why |
|------|-----|
| **Never paste secrets.** No access keys, passwords, connection strings or `.env` contents | Cost data doesn't need them. If a file might contain one, don't paste it |
| **Sanitize client data** unless your agreement allows sharing it. Replace account IDs, company names and hostnames | Billing data is confidential. Check your AI provider's data-retention settings too |
| **AI math and AI prices are drafts.** Recalculate every number that goes in a report | Models misadd columns and quote out-of-date prices. The AI finds patterns; you own the numbers |

> 💡 Cost Explorer **API** calls cost $0.01 each. The handful below is pennies; just don't loop them in a script.

---

## 0. Setup Prompt (paste this first)

```text
You are helping me run an AWS cost optimization audit. Act as a senior FinOps
engineer: skeptical, specific, and focused on dollars.

Context:
- Client type: [startup / SaaS / agency / internal]
- Approx. monthly AWS spend: $[AMOUNT]
- Main workloads: [e.g. web app on ECS, Postgres on RDS, nightly batch jobs]
- Regions: [e.g. us-east-1, eu-west-1]
- Constraints: [e.g. no downtime in prod, no commitments over 1 year]

Rules for this whole conversation:
1. Only use data I paste. If something is missing, ask for it. Never invent
   resources, usage or prices.
2. Show your arithmetic for every dollar figure so I can check it.
3. If you quote an AWS price from memory, label it "(verify price)".
4. Rate each finding: savings ($/mo), effort (Low/Med/High) and risk
   (Low/Med/High), and say what could go wrong.
5. Prefer the boring, safe fix. Flag anything that could cause downtime or
   data loss.
6. Be concise. Tables over paragraphs.

Reply "Ready" and list the data you'd like first.
```

---

## 1. Spend Overview

**Feeds:** `aws/reports/monthly-cost-review.md` → Section 2

**Get the data:**
```bash
# Last 3 full months by service. Set Start/End to the first of each month.
aws ce get-cost-and-usage \
  --time-period Start=2026-09-01,End=2026-12-01 \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=SERVICE
```
Or: Cost Explorer → Group by Service → Monthly → Download CSV.

**Prompt:**
```text
Here is AWS spend by service for the last [3] months.

[PASTE DATA]

1. Build a table: Service | each month | $ change vs prior month | % change |
   % of latest month's bill. Sort by latest month, top 10, then "Other".
2. Total per month, with month-over-month change.
3. Name the 3 services driving the most change (up or down) and give the
   most likely reasons for each.
4. Flag anything unusual for a [CLIENT TYPE] at this spend level, for example
   data transfer or NAT costs that look high relative to compute.
5. Tell me which 3 areas to dig into first, and exactly what data to pull
   for each.
```

---

## 2. Explain a Spike

**Feeds:** Report → Sections 1 and 3

**Get the data:** Cost Explorer → filter to the service that jumped → Group by **Usage Type** → Daily → CSV.

**Prompt:**
```text
[SERVICE] spend went from $[X] to $[Y] between [MONTH 1] and [MONTH 2].
Here is its daily cost by usage type:

[PASTE DATA]

1. Which usage types account for the increase? Show each one's share.
2. When did it start: a step change on one day, or gradual growth?
3. Translate each usage type into plain English (for example
   "NatGateway-Bytes = data processed through NAT Gateways").
4. Give the 3 most likely root causes, most likely first, and how I'd
   confirm each (which console page or CLI command).
5. One-off, or the new normal? Project next month if nothing changes.
```

---

## 3. EC2 Rightsizing

**Feeds:** `aws/checklists/ec2-rightsizing-checklist.md` → Findings Tracker; Report → Section 4

**Get the data:**
```bash
# Inventory
aws ec2 describe-instances \
  --filters Name=instance-state-name,Values=running,stopped \
  --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name,LaunchTime,Tags[?Key==`Name`]|[0].Value,Tags[?Key==`Environment`]|[0].Value]' \
  --output table

# Recommendations (needs Compute Optimizer turned on; it's free)
aws compute-optimizer get-ec2-instance-recommendations \
  --query 'instanceRecommendations[].[instanceName,currentInstanceType,finding,recommendationOptions[0].instanceType]' \
  --output table
```
Add average and max CPU (and memory if the CloudWatch agent is installed) per instance for the last 30 days.

**Prompt:**
```text
Here are this account's EC2 instances with 30-day utilization, plus Compute
Optimizer recommendations where available.

[PASTE DATA]

Apply these rules:
- Avg CPU < 20%: candidate to downsize one size.
- Avg CPU < 10% and max CPU < 40%: candidate to downsize two sizes.
- No memory data: say so and mark the recommendation "confirm memory first".
- Burstable (t-family) with steady load: suggest a fixed-performance type.
- x86 where Graviton is an option: note it as a separate, optional step.
- Stopped for a long time: flag for snapshot + terminate.
- Never recommend downsizing below what max CPU or memory can support.

Output:
1. A table: Instance | Name | Env | Current type | Avg/Max CPU | Issue |
   Recommended action | Est. monthly savings | Risk.
2. Order by savings. Put non-prod first within each tier: lower risk, so it
   goes first.
3. Total estimated savings, as a range.
4. Instances you could NOT assess, and the data you'd need.
```

---

## 4. Unused Resource Triage

**Feeds:** `aws/checklists/unused-resource-cleanup.md`; Report → Sections 3 and 4

**Get the data:** Run the CLI shortcuts in the cleanup checklist (Elastic IPs, unattached volumes, snapshots, log groups) and paste all the outputs together.

**Prompt:**
```text
Below are raw outputs from an unused-resource sweep: unassociated Elastic
IPs, unattached EBS volumes, snapshots, NAT Gateways with traffic metrics,
load balancers with request counts, and CloudWatch log groups without
retention.

[PASTE DATA]

1. For each resource type: count, and estimated monthly cost with the
   arithmetic shown. Mark any price from memory "(verify price)".
2. Sort every item into one bucket:
   - SAFE TO REMOVE: clearly orphaned, low risk
   - CONFIRM WITH OWNER: probably unused, could be intentional
   - KEEP: in use, or too risky to judge from this data
3. For each "safe to remove" item, the exact check to run first (for
   example confirming a snapshot isn't backing an AMI).
4. Flag snapshots older than 12 months whose source volume no longer exists.
5. A summary table: Resource type | Count | Monthly cost | Recommended action.

Do not recommend deleting anything in a way that skips a backup or an
owner confirmation.
```

---

## 5. Savings Plans & Reserved Instances

**Feeds:** EC2 checklist → Phase 3; `aws/checklists/rds-rightsizing-checklist.md` → Phase 5; Report → Section 4

**Get the data:** Cost Explorer → **Savings Plans → Utilization report**, **Coverage report** and **Recommendations**; same under **Reservations**. Export each as CSV.

**Prompt:**
```text
Here are this account's Savings Plans and Reserved Instance utilization,
coverage and AWS purchase recommendations.

[PASTE DATA]

Context: planned rightsizing will cut compute usage by roughly [X]%, and
the client's limits on commitments are [e.g. 1-year max, no upfront].

1. Current state: coverage %, utilization %, and what both numbers mean in
   plain English.
2. Any commitment under 90% utilized? Quantify what's wasted per month.
3. Anything expiring in the next 90 days?
4. How much steady, always-on usage is still On-Demand?
5. Recommend a commitment sized for usage AFTER rightsizing, never before.
   Start conservative (cover about 70-80% of the steady baseline). Show the
   hourly commitment, monthly cost, expected savings and break-even point.
6. The risks: what happens if usage drops, or they change instance family
   or region.
```

---

## 6. Data Transfer & NAT Gateways

**Feeds:** Cleanup checklist → NAT Gateways; Report → Section 4 (Networking)

**Get the data:** Cost Explorer → filter Service to **EC2-Other** (plus **VPC**) → Group by **Usage Type** → CSV. Look for `NatGateway-Bytes`, `NatGateway-Hours`, `DataTransfer-Regional-Bytes`, `DataTransfer-Out-Bytes`.

**Prompt:**
```text
Here is this account's networking and data transfer cost by usage type.

[PASTE DATA]

Architecture notes: [e.g. 3 VPCs, one NAT Gateway per AZ in each, ECS tasks
in private subnets pulling images from ECR and writing to S3].

1. Split the cost into: NAT hourly, NAT data processing, cross-AZ transfer,
   internet egress, cross-region, other.
2. NAT: how much is fixed hourly cost and how much is per-GB processing?
   Given the architecture, what is probably flowing through it (S3, ECR,
   DynamoDB, package downloads)?
3. Recommend fixes with estimated savings: gateway endpoints for S3 and
   DynamoDB (free), interface endpoints where the volume justifies their
   hourly cost, fewer NAT Gateways in non-prod, keeping chatty services in
   one AZ, a CDN for egress.
4. For each interface endpoint you suggest, show the break-even: monthly
   endpoint cost vs. NAT processing saved.
5. What should I measure to confirm? (For example, which VPC Flow Logs
   query.)
```

---

## 7. S3 Storage

**Feeds:** `aws/terraform/s3-lifecycle/`; Report → Section 4 (Storage)

**Get the data:** S3 console → **Storage Lens** default dashboard → export the per-bucket view (total storage, storage class breakdown, noncurrent version bytes, incomplete multipart upload bytes). Add a sentence on what each large bucket is for.

**Prompt:**
```text
Here are this account's S3 buckets with size, storage class breakdown,
noncurrent version bytes and incomplete multipart upload bytes.

[PASTE DATA]

Bucket purposes: [e.g. app-logs = ALB and application logs; uploads = user
files, read often when new, rarely after 60 days; db-backups = nightly dumps]

1. Rank buckets by estimated monthly cost.
2. For each of the top buckets, recommend a lifecycle policy:
   - Incomplete multipart uploads: always clean up after 7 days.
   - Lots of noncurrent versions: expire them after N days.
   - Logs: tier down, then expire.
   - Unknown access pattern: Intelligent-Tiering.
   - Rarely read: Standard-IA or Glacier Instant Retrieval.
3. Warn me where tiering would NOT pay off: many objects under 128 KB,
   data deleted before minimum storage durations, frequent reads.
4. Estimate savings per bucket with the arithmetic shown, prices marked
   "(verify price)".
5. Give each recommendation as inputs for the toolkit's s3-lifecycle
   Terraform module (bucket_name, standard_ia_days, glacier_ir_days,
   expiration_days, noncurrent_version_expiration_days, ...).
```

---

## 8. RDS & Databases

**Feeds:** `aws/checklists/rds-rightsizing-checklist.md`; Report → Section 4 (Database)

**Get the data:** The `describe-db-instances` command from the RDS checklist, plus 30-day average/max `CPUUtilization`, `FreeableMemory` and `DatabaseConnections` per instance, plus RDS cost grouped by Usage Type.

**Prompt:**
```text
Here are this account's RDS/Aurora instances with engine versions, 30-day
utilization, and RDS cost by usage type.

[PASTE DATA]

Check each database for:
1. Idle: zero or near-zero connections.
2. Oversized: low CPU AND plenty of free memory. Don't recommend
   downsizing if memory is tight.
3. Multi-AZ on non-production.
4. gp2 or Provisioned IOPS storage that could be gp3.
5. Engine versions past end of standard support (Extended Support
   charges). Look for ExtendedSupport usage types in the cost data.
6. Aurora clusters where I/O is over ~25% of the cluster's cost (candidate
   for I/O-Optimized).
7. Intel instance classes that could move to Graviton.
8. Non-prod running 24/7 that could be scheduled.

Output a table: DB | Engine/Version | Class | Avg CPU | Issue |
Recommended action | Est. savings | Risk | Needs downtime? (Y/N)
Then list the changes that need a maintenance window, in a sensible order.
```

---

## 9. Tagging Gaps

**Feeds:** EC2 checklist → Phase 5; Report → Section 6; `aws/terraform/tagging-policy/`

**Get the data:**
```bash
# Spend by a tag. Untagged spend appears under an empty key such as "Environment$".
aws ce get-cost-and-usage \
  --time-period Start=2026-11-01,End=2026-12-01 \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=TAG,Key=Environment
```
Repeat for `Owner`, `Project` and `CostCenter`. Tags must be activated as cost allocation tags to show up.

**Prompt:**
```text
Here is last month's spend grouped by each of our cost allocation tags.
Empty tag values mean untagged spend.

[PASTE DATA]

Total spend for the month: $[AMOUNT]

1. For each tag key: % of spend covered and $ untagged.
2. List inconsistent values that should be merged (prod / Prod /
   production) and propose one standard set of allowed values per key.
3. Untagged spend is usually concentrated. Which services should I look at
   first, and how do I find the untagged resources there?
4. Propose a required_tags map for the toolkit's tagging-policy Terraform
   module based on what is actually in use.
5. A 4-week plan to reach 90%+ tagged spend, quick wins first.
```

---

## 10. Write the Report

**Feeds:** `aws/reports/monthly-cost-review.md`

Run these in the same conversation as the analysis above, so the AI has all the findings.

### 10a. Findings table

```text
Consolidate every finding from this conversation into one table:
# | Finding | Service | Monthly waste/savings | Effort | Risk | Evidence

- Merge duplicates. Drop anything under $[5]/month unless it's a risk.
- Split into three groups by urgency: Critical (act this week), Important
  (this month), Optimization (next quarter). High savings + low
  effort + low risk goes first.
- Keep each savings figure exactly as calculated earlier. Don't re-estimate.
- End with total savings as a range (conservative to optimistic) and say
  what separates the two ends.
```

### 10b. 90-day action plan

```text
Turn those findings into a 90-day action plan:
- Month 1: quick wins. Low risk, no downtime, no commitments.
- Month 2: structural fixes (rightsizing prod, scheduling, lifecycle
  policies), then commitments sized for the reduced footprint.
- Month 3: longer-term work (Graviton, architecture, governance).

For each action: what to do, who should own it (role), expected savings,
and what it depends on. Nothing that needs downtime in Month 1. Never
schedule a Savings Plan or RI purchase before the rightsizing it depends on.
```

### 10c. Executive summary

```text
Write the executive summary for this audit: 3-4 sentences, for a
non-technical founder or finance lead.

Cover: current monthly spend and trend, the single biggest problem found,
total projected savings as a range (monthly and annualized), and the first
thing they should approve.

Plain English. No AWS jargon without a short explanation. No hype, and no
numbers that aren't in the findings table.
```

### 10d. Client email

```text
Draft a short email to send with the report. Tone: direct and friendly,
peer to peer, not salesy.

Include: the headline number, the 3 actions I recommend doing this week
(one line each), what I need from them (approvals, a point of contact), and
an offer of a 20-minute walkthrough. Under 150 words. No exclamation marks.
```

---

## 11. QA: Make the AI Check Its Own Work

Run this last, every time, before anything goes to a client.

```text
Act as a skeptical reviewer of this audit. Go back through everything
above and:

1. Re-add every total and subtotal. List any arithmetic that doesn't match.
2. List every AWS price that came from your memory rather than my data, so
   I can verify each on the AWS pricing pages.
3. Find double-counting: savings claimed twice (for example rightsizing an
   instance AND covering its old size with a Savings Plan).
4. Flag any recommendation that could cause downtime or data loss and
   isn't labelled that way.
5. Flag every claim that rests on an assumption rather than data I gave you.
6. What would an experienced AWS engineer at the client push back on first?

Then give corrected totals.
```

**Then check these yourself:**

- [ ] Every dollar figure in the report traces back to an export or the AWS pricing page
- [ ] Savings ranges are conservative; under-promise
- [ ] No resource ID in the report that you haven't seen in the client's own data
- [ ] Every delete or downsize recommendation says how to roll back
- [ ] No client-identifying data left in shared AI conversations beyond what your agreement allows

---

## Tips for Better Results

- **One audit, one conversation.** Context carries forward, so the report prompts can draw on every earlier finding.
- **Paste data, not descriptions.** "EC2 is expensive" gets generic advice. A CSV gets findings.
- **CSV and table output both work.** For very large exports, filter to the top 50 rows by cost first.
- **Push back.** "Show the arithmetic", "What are you assuming?" and "What's the risk?" all improve the answer.
- **Keep your own prompts.** When a tweak works well for a client type, save it here.

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
