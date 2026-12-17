"""Set a retention policy on CloudWatch log groups that don't have one.

Log groups default to "Never expire", so storage cost grows forever. This runs
on a schedule and applies RETENTION_DAYS to every log group with no retention
(or, with OVERRIDE_EXISTING=true, to every group whose retention differs).
Standard library + boto3 (bundled in the Lambda runtime) only.
"""

import os

import boto3

RETENTION_DAYS = int(os.environ["RETENTION_DAYS"])
OVERRIDE_EXISTING = os.environ.get("OVERRIDE_EXISTING", "false").lower() == "true"
DRY_RUN = os.environ.get("DRY_RUN", "false").lower() == "true"
EXCLUDE_PREFIXES = tuple(
    p for p in os.environ.get("EXCLUDE_PREFIXES", "").split(",") if p
)

logs = boto3.client("logs")


def handler(event, context):
    updated, skipped = [], 0

    for page in logs.get_paginator("describe_log_groups").paginate():
        for group in page["logGroups"]:
            name = group["logGroupName"]
            current = group.get("retentionInDays")

            if EXCLUDE_PREFIXES and name.startswith(EXCLUDE_PREFIXES):
                skipped += 1
                continue
            if current == RETENTION_DAYS:
                continue
            if current is not None and not OVERRIDE_EXISTING:
                continue

            if not DRY_RUN:
                logs.put_retention_policy(
                    logGroupName=name, retentionInDays=RETENTION_DAYS
                )
            updated.append(name)
            print(
                f"{'[dry-run] would set' if DRY_RUN else 'set'} "
                f"{name}: {current or 'never expire'} -> {RETENTION_DAYS} days"
            )

    print(f"done: {len(updated)} updated, {skipped} excluded, dry_run={DRY_RUN}")
    return {"updated": len(updated), "excluded": skipped, "dry_run": DRY_RUN}
