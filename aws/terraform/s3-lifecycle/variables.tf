variable "bucket_name" {
  description = "Name of the existing S3 bucket to manage lifecycle rules for"
  type        = string
}

variable "prefix" {
  description = "Only tier/expire objects under this key prefix (e.g. \"logs/\"). Empty = whole bucket. Housekeeping (multipart + old versions) always applies to the whole bucket."
  type        = string
  default     = ""
}

variable "abort_incomplete_multipart_days" {
  description = "Delete the parts of failed/abandoned multipart uploads after this many days"
  type        = number
  default     = 7

  validation {
    condition     = var.abort_incomplete_multipart_days >= 1
    error_message = "abort_incomplete_multipart_days must be at least 1."
  }
}

variable "noncurrent_version_expiration_days" {
  description = "For versioned buckets: permanently delete old (noncurrent) object versions after this many days, and remove orphaned delete markers. null = keep old versions forever."
  type        = number
  default     = null

  validation {
    condition     = var.noncurrent_version_expiration_days == null ? true : var.noncurrent_version_expiration_days >= 1
    error_message = "noncurrent_version_expiration_days must be at least 1, or null."
  }
}

variable "intelligent_tiering_days" {
  description = "Move objects to S3 Intelligent-Tiering after this many days (0 = immediately). Best default for data with unknown or changing access patterns. null = off. Don't combine with standard_ia_days."
  type        = number
  default     = null

  validation {
    condition     = var.intelligent_tiering_days == null ? true : var.intelligent_tiering_days >= 0
    error_message = "intelligent_tiering_days must be 0 or more, or null."
  }
}

variable "standard_ia_days" {
  description = "Move objects to Standard-IA after this many days (minimum 30). For data you know is rarely read. null = off."
  type        = number
  default     = null

  validation {
    condition     = var.standard_ia_days == null ? true : var.standard_ia_days >= 30
    error_message = "standard_ia_days must be at least 30 (an S3 requirement), or null."
  }
}

variable "glacier_ir_days" {
  description = "Move objects to Glacier Instant Retrieval after this many days. Millisecond access, roughly 80% cheaper storage than Standard, but retrieval fees and a 90-day minimum charge. null = off."
  type        = number
  default     = null

  validation {
    condition     = var.glacier_ir_days == null ? true : var.glacier_ir_days >= 0
    error_message = "glacier_ir_days must be 0 or more, or null."
  }
}

variable "deep_archive_days" {
  description = "Move objects to Glacier Deep Archive after this many days. Cheapest storage, but restores take ~12 hours and there is a 180-day minimum charge. null = off."
  type        = number
  default     = null

  validation {
    condition     = var.deep_archive_days == null ? true : var.deep_archive_days >= 0
    error_message = "deep_archive_days must be 0 or more, or null."
  }
}

variable "expiration_days" {
  description = "PERMANENTLY DELETE objects under var.prefix after this many days. null = never delete."
  type        = number
  default     = null

  validation {
    condition     = var.expiration_days == null ? true : var.expiration_days >= 1
    error_message = "expiration_days must be at least 1, or null."
  }
}
