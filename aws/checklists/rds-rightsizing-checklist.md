# RDS Rightsizing Checklist

> **Cloud Cost Toolkit** | aws/checklists/
> Applies to: Any account running RDS or Aurora (often the #2 line item after EC2)
> Review cadence: Quarterly, plus after any major traffic or schema change

---

## 🔍 Phase 1: Inventory & Baseline (Do This First)

- [ ] List every DB instance and cluster: identifier, engine + version, class, Multi-AZ, storage type/size, environment
- [ ] Pull **30 days** of CloudWatch metrics per instance: `CPUUtilization`, `FreeableMemory`, `DatabaseConnections`, `ReadIOPS`/`WriteIOPS`, `FreeStorageSpace`
- [ ] In Cost Explorer, filter to RDS and group by **Usage Type** to split instance hours, storage, I/O, backups and data transfer
- [ ] Turn on **AWS Compute Optimizer** for RDS (free): it gives instance class and storage recommendations for MySQL and PostgreSQL, including Aurora

**CLI shortcut:**
```bash
aws rds describe-db-instances --query 'DBInstances[*].[DBInstanceIdentifier,Engine,EngineVersion,DBInstanceClass,MultiAZ,StorageType,AllocatedStorage]' --output table
```

> 💡 **Quick filter:** Average CPU under 20% **and** plenty of freeable memory over 30 days = rightsizing candidate. Check both: databases are usually sized for memory, not CPU.

---

## ⚡ Phase 2: Quick Wins (Low Effort, Immediate Savings)

### Idle & Forgotten Databases

- [ ] `DatabaseConnections` = 0 for 30 days → take a final snapshot and delete
- [ ] Stopped instances: still billed for storage, and **AWS restarts them automatically after 7 days**. Snapshot + delete instead
- [ ] Old read replicas nobody queries (check `DatabaseConnections` and `ReadIOPS` on the replica itself)
- [ ] Leftover instances from migrations, load tests and "temporary" restores

### Dev/Test Running 24/7

- [ ] Non-prod databases needed only in office hours → schedule stop/start (saves ~65-70% of instance cost)
- [ ] **Multi-AZ on non-prod** → turn it off. Multi-AZ doubles the instance cost
- [ ] Spiky or intermittent dev workloads → Aurora Serverless v2 (can scale to zero when idle on recent engine versions)

### Storage

- [ ] **gp2 → gp3**: about 20% cheaper per GB, with 3,000 IOPS included regardless of size. Online change, no downtime
- [ ] **io1/io2 Provisioned IOPS**: compare provisioned IOPS with actual peak `ReadIOPS + WriteIOPS`. Many can move to gp3
- [ ] Over-allocated storage: check `FreeStorageSpace`. ⚠️ RDS storage **cannot be shrunk** in place; plan a dump/restore or blue/green move for big gaps
- [ ] Storage autoscaling max set far above need? Runaway growth (or a bug) will silently raise the bill

### Backups & Snapshots

- [ ] **Manual snapshots** never expire. Sort by creation date and delete the ones nobody needs
- [ ] Snapshots of **deleted** databases: easy to forget, billed forever
- [ ] Automated backup retention longer than you need (35 days on a dev database?)
- [ ] Backup storage is free up to 100% of provisioned storage per region; anything above is billed per GB

```bash
aws rds describe-db-snapshots --snapshot-type manual --query 'DBSnapshots[*].[DBSnapshotIdentifier,DBInstanceIdentifier,SnapshotCreateTime,AllocatedStorage]' --output table
```

---

## 🚨 Phase 3: Hidden Charges (Check These Every Time)

### Extended Support

- [ ] Any instance on an engine version past **end of standard support** (for example MySQL 5.7, PostgreSQL 11 or 12)? AWS automatically bills **RDS Extended Support per vCPU-hour**, and the rate rises in later years. This can add 50-100%+ to an instance's cost
- [ ] In Cost Explorer look for usage types containing `ExtendedSupport`
- [ ] Fix: upgrade the major version (test with a blue/green deployment first)

### Aurora I/O

- [ ] On Aurora Standard, is **I/O more than ~25% of the cluster's total Aurora cost**? Switch the cluster to **Aurora I/O-Optimized** (no per-request I/O charge, higher instance and storage rate)
- [ ] Already on I/O-Optimized with low I/O? Switch back to Standard. (You can move *to* I/O-Optimized once every 30 days, and back to Standard at any time)

### Monitoring Add-ons

- [ ] Long-retention Performance Insights, or CloudWatch Database Insights in Advanced mode, is billed per vCPU (per ACU on serverless). Is it needed on every instance, including dev?
- [ ] Enhanced Monitoring at 1-second granularity generates CloudWatch Logs cost. 60 seconds is usually fine outside prod

### Data Transfer

- [ ] Cross-AZ traffic between app servers and the database is billed per GB each way. Keep chatty apps in the same AZ as the writer where your HA design allows
- [ ] Cross-region read replicas and snapshot copies: still needed?

---

## 📉 Phase 4: Rightsize the Instance Class

- [ ] Avg CPU < 20% and peak CPU < 50%, with `FreeableMemory` consistently above ~30% of RAM → **downsize one size** (for example `db.r6g.xlarge` → `db.r6g.large`, about half the cost)
- [ ] Low CPU but memory tight → right family, right size. Don't downsize; look at purchase model instead
- [ ] On Intel/AMD classes (`db.m5`, `db.r5`, `db.t3`)? → move to **Graviton** (`db.m7g`, `db.r7g`, `db.t4g`): typically ~10-20% cheaper for equal or better performance on MySQL, PostgreSQL, MariaDB and Aurora
- [ ] On an old generation (`db.m4`, `db.r4`, `db.t2`)? Newer generations are cheaper *and* faster
- [ ] `db.t*` burstable in prod running in Unlimited mode with sustained CPU → you pay CPU credit surcharges. Move to `db.m*`/`db.r*`
- [ ] Read replicas sized the same as the writer "by default" → size them for their own load

> ⚠️ Resizing means a restart (a failover if Multi-AZ). Do it in a maintenance window, and test on staging first. Watch `FreeableMemory` and swap for a week afterward.

---

## 📊 Phase 5: Purchase Model

- [ ] Production databases running 24/7 for the next year → cover them with **Reserved Instances** or **Database Savings Plans**. Compare both in Cost Explorer → Savings Plans / Reservations → Recommendations
- [ ] **Rightsize first, commit second.** Never buy a commitment for an instance you're about to shrink
- [ ] RDS RIs are size-flexible within a family for most engines (a `db.r6g.large` RI covers half a `db.r6g.xlarge`)
- [ ] Check existing RI **utilization** and **expiration dates**: an expired RI silently returns you to On-Demand
- [ ] Start with 1-year, No Upfront until the workload is proven stable

---

## 📋 Findings Tracker

| DB Identifier | Engine / Version | Class | Avg CPU % | Free Memory | Monthly Cost | Issue | Recommended Action | Est. Savings |
| ------------- | ---------------- | ----- | --------- | ----------- | ------------ | ----- | ------------------ | ------------ |
| app-staging   | postgres 15      | db.r5.xlarge | 6% | 70% | $ | Oversized, Multi-AZ on staging, Intel | Single-AZ db.r7g.large | $ |
| orders-prod   | mysql 5.7        | db.m5.large  | 35% | 40% | $ | Extended Support charges | Upgrade to 8.0 via blue/green | $ |

---

## 💰 Savings Summary

| Category | Databases Found | Estimated Monthly Savings |
| -------- | --------------- | ------------------------- |
| Idle / forgotten | | |
| Dev/test scheduling & Multi-AZ | | |
| Storage (gp3, IOPS, snapshots) | | |
| Extended Support | | |
| Instance rightsizing / Graviton | | |
| Reserved Instances / Savings Plans | | |
| **Total** | | **$** |

---

## ✅ Before You Change Anything

- [ ] Take a manual snapshot before any resize, storage change or delete
- [ ] Confirm the owner and what depends on the database (connection strings, replicas, DMS tasks)
- [ ] Test the change on staging, then schedule prod for a maintenance window
- [ ] For deletes: keep the final snapshot for an agreed period, then delete that too
- [ ] Log the change with date and approver

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
