"""Forward AWS Budgets SNS notifications to a Slack incoming webhook.

SNS can't post to Slack directly (Slack never confirms the SNS subscription and
rejects the SNS JSON envelope), so this function reformats each message as the
{"text": ...} payload Slack expects. Standard library only: no dependencies.
"""

import json
import os
import urllib.request

WEBHOOK_URL = os.environ["SLACK_WEBHOOK_URL"]


def handler(event, context):
    for record in event.get("Records", []):
        sns = record.get("Sns", {})
        subject = sns.get("Subject") or "AWS Budget Alert"
        message = sns.get("Message", "")

        payload = {"text": f":money_with_wings: *{subject}*\n```{message}```"}
        req = urllib.request.Request(
            WEBHOOK_URL,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            if resp.status != 200:
                raise RuntimeError(f"Slack returned HTTP {resp.status}")

    return {"forwarded": len(event.get("Records", []))}
