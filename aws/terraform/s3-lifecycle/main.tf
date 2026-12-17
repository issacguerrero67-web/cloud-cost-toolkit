terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }
}

# NOTE: an S3 bucket has exactly ONE lifecycle configuration. This resource
# replaces whatever is on the bucket, so manage all of a bucket's rules here.
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = var.bucket_name

  # Rule 1: always clean up failed multipart uploads (invisible in the console,
  # billed at full price) and, if the bucket is versioned, old object versions.
  rule {
    id     = "cost-toolkit-housekeeping"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_incomplete_multipart_days
    }

    dynamic "noncurrent_version_expiration" {
      for_each = var.noncurrent_version_expiration_days == null ? [] : [1]
      content {
        noncurrent_days = var.noncurrent_version_expiration_days
      }
    }

    dynamic "expiration" {
      for_each = var.noncurrent_version_expiration_days == null ? [] : [1]
      content {
        expired_object_delete_marker = true
      }
    }
  }

  # Rule 2 (optional): tier and/or expire current objects under var.prefix.
  dynamic "rule" {
    for_each = local.has_tiering_rule ? [1] : []
    content {
      id     = "cost-toolkit-tiering"
      status = "Enabled"

      # An empty filter means "whole bucket"; only set a prefix when one is given.
      dynamic "filter" {
        for_each = var.prefix == "" ? [1] : []
        content {}
      }

      dynamic "filter" {
        for_each = var.prefix == "" ? [] : [1]
        content {
          prefix = var.prefix
        }
      }

      dynamic "transition" {
        for_each = var.intelligent_tiering_days == null ? [] : [1]
        content {
          days          = var.intelligent_tiering_days
          storage_class = "INTELLIGENT_TIERING"
        }
      }

      dynamic "transition" {
        for_each = var.standard_ia_days == null ? [] : [1]
        content {
          days          = var.standard_ia_days
          storage_class = "STANDARD_IA"
        }
      }

      dynamic "transition" {
        for_each = var.glacier_ir_days == null ? [] : [1]
        content {
          days          = var.glacier_ir_days
          storage_class = "GLACIER_IR"
        }
      }

      dynamic "transition" {
        for_each = var.deep_archive_days == null ? [] : [1]
        content {
          days          = var.deep_archive_days
          storage_class = "DEEP_ARCHIVE"
        }
      }

      dynamic "expiration" {
        for_each = var.expiration_days == null ? [] : [1]
        content {
          days = var.expiration_days
        }
      }
    }
  }

  lifecycle {
    precondition {
      condition     = !(var.intelligent_tiering_days != null && var.standard_ia_days != null)
      error_message = "Set intelligent_tiering_days OR standard_ia_days, not both: Intelligent-Tiering already moves cold objects to an infrequent-access tier for you."
    }
  }
}

locals {
  has_tiering_rule = anytrue([
    var.intelligent_tiering_days != null,
    var.standard_ia_days != null,
    var.glacier_ir_days != null,
    var.deep_archive_days != null,
    var.expiration_days != null,
  ])
}
