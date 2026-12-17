# Terraform Module: s3-lifecycle
> **Cloud Cost Toolkit** | aws/terraform/s3-lifecycle
> Stop paying Standard prices for data nobody reads, and for data you can't even see.

---

## The Problem
S3 never cleans up after itself. Three things quietly inflate the bill:

1. **Failed multipart uploads.** The uploaded parts stay in the bucket, invisible in the console, billed at full price, forever.
2. **Old object versions.** On a versioned bucket every overwrite and delete keeps the old copy. Buckets routinely hold 5-10x more old versions than live data.
3. **Cold data in the Standard class.** Logs and backups from last year cost the same as files read every minute.

## What This Does
- **Always:** deletes abandoned multipart upload parts after 7 days
- **Optional:** expires old object versions on versioned buckets
- **Optional:** moves objects to cheaper storage classes as they age
- **Optional:** deletes objects after a set age (great for logs)

Prefer the console or CLI? Ready-to-use JSON versions are in [`templates/`](templates/).

---

## Requirements
- Terraform >= 1.3
- AWS Provider >= 5.0
- An existing S3 bucket

> ⚠️ **A bucket has exactly one lifecycle configuration.** Applying this module **replaces** any lifecycle rules already on the bucket. Check first:
> `aws s3api get-bucket-lifecycle-configuration --bucket my-bucket`

---

## Quick Start: the zero-risk win

Cleans up failed multipart uploads. Deletes nothing anyone can see or use.

```hcl
module "s3_housekeeping" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/s3-lifecycle"

  bucket_name = "my-app-uploads"
}
```

## Recipes

### Log bucket: cheaper after 30 days, gone after a year
```hcl
module "logs_lifecycle" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/s3-lifecycle"

  bucket_name      = "my-app-logs"
  standard_ia_days = 30
  glacier_ir_days  = 90
  expiration_days  = 365
}
```

### Unknown access pattern: let S3 decide
```hcl
module "data_lifecycle" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/s3-lifecycle"

  bucket_name              = "my-app-data"
  intelligent_tiering_days = 0
}
```

### Versioned bucket: stop keeping every old version forever
```hcl
module "versioned_lifecycle" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/s3-lifecycle"

  bucket_name                        = "my-app-assets"
  noncurrent_version_expiration_days = 30
}
```

### Backups: archive deep, keep forever
```hcl
module "backup_lifecycle" {
  source = "github.com/issacguerrero67-web/cloud-cost-toolkit//aws/terraform/s3-lifecycle"

  bucket_name       = "my-db-backups"
  glacier_ir_days   = 30
  deep_archive_days = 180
}
```

---

## Which Storage Class?

Approximate us-east-1 storage prices. Always confirm on the [S3 pricing page](https://aws.amazon.com/s3/pricing/).

| Class | ~$/GB-month | Good for | Watch out for |
|-------|-------------|----------|---------------|
| Standard | $0.023 | Data read often | Nothing: this is the baseline |
| Intelligent-Tiering | $0.023 down to $0.004 | Unknown or changing access | Small monthly monitoring fee per object; objects under 128 KB are never tiered |
| Standard-IA | $0.0125 | Rarely read, needed instantly | Retrieval fee per GB; 30-day minimum charge; 128 KB minimum billable size |
| Glacier Instant Retrieval | $0.004 | Read about once a quarter | Higher retrieval fee; 90-day minimum charge |
| Glacier Deep Archive | $0.00099 | Compliance archives, last-resort backups | Restores take ~12 hours; 180-day minimum charge |

> 💡 **Rules of thumb**
> - Don't know the access pattern? Use **Intelligent-Tiering**. It can't cost you a retrieval fee.
> - Millions of tiny objects (under 128 KB)? Tiering usually **costs more** than it saves. Expire them or leave them in Standard.
> - Each transition is billed per object (about $0.01 per 1,000). Moving many small objects through several tiers can cost more than it saves.

---

## Using the JSON Templates (no Terraform)

```bash
aws s3api put-bucket-lifecycle-configuration \
  --bucket my-bucket \
  --lifecycle-configuration file://templates/multipart-cleanup.json
```

| Template | What it does |
|----------|--------------|
| `multipart-cleanup.json` | Only cleans up failed multipart uploads. Safe on any bucket |
| `logs.json` | Standard-IA at 30 days, Glacier IR at 90, deleted at 365 |
| `backups.json` | Glacier IR at 30 days, Deep Archive at 180, old versions gone after 90 |
| `intelligent-tiering.json` | Everything into Intelligent-Tiering immediately |
| `versioned-bucket-cleanup.json` | Old versions deleted after 30 days, orphaned delete markers removed |

This command also **replaces** the bucket's existing lifecycle configuration.

---

## Inputs

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `bucket_name` | string | — | Existing bucket to manage (required) |
| `prefix` | string | `""` | Limit tiering/expiry to this key prefix |
| `abort_incomplete_multipart_days` | number | `7` | Clean up failed multipart uploads after N days |
| `noncurrent_version_expiration_days` | number | `null` | Delete old versions after N days |
| `intelligent_tiering_days` | number | `null` | Move to Intelligent-Tiering after N days |
| `standard_ia_days` | number | `null` | Move to Standard-IA after N days (min 30) |
| `glacier_ir_days` | number | `null` | Move to Glacier Instant Retrieval after N days |
| `deep_archive_days` | number | `null` | Move to Glacier Deep Archive after N days |
| `expiration_days` | number | `null` | **Permanently delete** objects after N days |

`null` means "off". Transition days must increase from one tier to the next.

## Outputs

| Output | Description |
|--------|-------------|
| `bucket_name` | Bucket the rules are applied to |
| `rule_ids` | IDs of the lifecycle rules created |

---

## Find Your Biggest Wins First

- **S3 Storage Lens** (free tier, S3 console → Storage Lens): shows incomplete multipart upload bytes and noncurrent version bytes per bucket.
- **Storage Class Analysis** (per bucket → Metrics): tells you how old data is when it stops being read.

---

*Cloud Cost Toolkit — github.com/issacguerrero67-web/cloud-cost-toolkit*
